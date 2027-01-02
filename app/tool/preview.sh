#!/usr/bin/env bash
# Builds a release preview of the app for the system it runs on, against the cloud dev deployment,
# and packs it with its build facts and SHA-256 sums. It needs no secret, contacts no deployment
# and publishes nothing.
#
#   devenv shell -- app/tool/preview.sh      # on Linux, from outside the devenv shell
#   app/tool/preview.sh                      # inside it (DEVENV_ROOT is set), or with Flutter on PATH
#
# Never nest the first form in a devenv shell: that one passes on SECRETSPEC_PROVIDER, and the
# inner shell then asks for the project's secrets.
#
# The version is the one in app/pubspec.yaml. Output: app/build/preview/<name>.{tar.gz,zip},
# <name>.txt and <name>.sha256.
set -euo pipefail

# The public origins of the dev deployment in backend/README.md, "Dev deployment". Fixed on
# purpose: a preview never points at another deployment.
deployment=moonlit-swan-742.eu-west-1
cloud="https://$deployment.convex.cloud"
site="https://$deployment.convex.site"

die() {
  echo "preview: $*" >&2
  exit 1
}

cd "$(dirname "${BASH_SOURCE[0]}")/../.."
root=$PWD

version=$(sed -nE 's/^version: ([0-9]+\.[0-9]+\.[0-9]+)([[:space:]].*)?$/\1/p' app/pubspec.yaml)
[ -n "$version" ] || die "app/pubspec.yaml needs a version like 1.2.3"
# A whole number that grows with the version, as the systems want beside it: 1.2.3 is 10203.
IFS=. read -r major minor patch <<<"$version"
build_number=$((major * 10000 + minor * 100 + patch))

commit=$(git rev-parse HEAD)
commit_time=$(git log -1 --format=%ct)
tree=clean
[ -z "$(git status --porcelain)" ] || tree="uncommitted changes"

case "$(uname -m)" in
  x86_64 | amd64) arch=x64 ;;
  aarch64 | arm64) arch=arm64 ;;
  *) die "unsupported processor $(uname -m)" ;;
esac

case "$(uname -s)" in
  Linux) target=linux ;;
  Darwin)
    target=macos
    arch=universal
    ;;
  MINGW* | MSYS*) target=windows ;;
  *) die "unsupported system $(uname -s)" ;;
esac

flutter pub get --enforce-lockfile
(
  cd app
  flutter build "$target" --release --no-pub --build-number="$build_number" \
    --dart-define="CONVEX_URL=$cloud" --dart-define="CONVEX_SITE_URL=$site"
)

runs_on="any $target $arch"
case "$target" in
  linux)
    bundle=app/build/linux/$arch/release/bundle
    code=$bundle/lib/libapp.so
    # A Nix build loads its libraries from /nix/store, so it starts only where those paths exist.
    if grep -aq '/nix/store/[^/]*/lib/ld-linux' "$bundle/learner"; then
      arch=$arch-nix
      runs_on="the machine that built it (libraries from /nix/store)"
    else
      runs_on="Linux with GTK 3, libsecret and an unlocked keyring; glibc $(getconf GNU_LIBC_VERSION | cut -d' ' -f2) or newer"
    fi
    ;;
  macos)
    bundle=app/build/macos/Build/Products/Release/Flawlezz.app
    code=$bundle/Contents/Frameworks/App.framework/Versions/A/App
    signing="signed ad hoc"
    if codesign -dv "$bundle" 2>&1 | grep -qE '^TeamIdentifier=[A-Z0-9]{10}$'; then
      signing="locally team-signed"
      codesign --verify --deep --strict "$bundle" || die "macOS development signature is invalid"
    fi
    runs_on="macOS 14 or newer; $signing, not notarized"
    ;;
  windows)
    bundle=app/build/windows/$arch/runner/Release
    code=$bundle/data/app.so
    runs_on="Windows $arch; not signed"
    # The Visual C++ runtime, which a machine without Visual Studio may lack.
    for dll in msvcp140.dll vcruntime140.dll vcruntime140_1.dll; do
      cp "$(cygpath "$SYSTEMROOT")/System32/$dll" "$bundle/"
    done
    ;;
esac

# The app shows only a notice when an origin is missing, so check that both were compiled in.
for origin in "$cloud" "$site"; do
  grep -aqF "$origin" "$code" || die "$origin is not in $code"
done

name=flawlezz-$version-$target-$arch
out=$root/app/build/preview
mkdir -p "$out"

case "$target" in
  linux)
    archive=$name.tar.gz
    # Same files, same archive: fixed order, owner and times.
    tar --sort=name --owner=0 --group=0 --numeric-owner --mtime="@$commit_time" \
      --transform="s,^\.,$name," -C "$bundle" -cf - . | gzip -n >"$out/$archive"
    ;;
  macos)
    archive=$name.zip
    ditto -c -k --keepParent "$bundle" "$out/$archive"
    ;;
  windows)
    archive=$name.zip
    # Windows tar can write ZIPs but cannot rename entries with -s. Stage the
    # versioned directory beside the build so the Flutter output stays intact.
    stage=$(mktemp -d "$root/$bundle/../preview.XXXXXXXX")
    trap 'rm -rf -- "$stage"' EXIT
    cp -R "$bundle" "$stage/$name"
    tar_exe="$(cygpath "$SYSTEMROOT")/System32/tar.exe"
    (cd "$stage" && "$tar_exe" -a -cf "$archive" "$name" &&
      "$tar_exe" -tf "$archive" | tr -d '\r' | grep -Fx "$name/learner.exe" >/dev/null)
    mv "$stage/$archive" "$out/$archive"
    ;;
esac

cat >"$out/$name.txt" <<EOF
version: $version
target: $target $arch
runs on: $runs_on
commit: $commit
tree: $tree
flutter: $(flutter --version | sed -nE 's/^Flutter ([^ ]+).*/\1/p')
CONVEX_URL: $cloud
CONVEX_SITE_URL: $site
EOF

cd "$out"
if command -v sha256sum >/dev/null; then sum=(sha256sum); else sum=(shasum -a 256); fi
"${sum[@]}" "$archive" "$name.txt" >"$name.sha256"
"${sum[@]}" -c "$name.sha256"

echo "bundle:  $root/$bundle"
echo "archive: $out/$archive"
