#!/usr/bin/env bash
# Packs the app that app/tool/preview.sh built for people without a package manager: an installer
# and the files with which that app updates itself. It publishes nothing.
#
#   app/tool/preview.sh && app/tool/installer.sh
#   app/tool/installer.sh 0.0.2 some/folder     # another version or output, for a test
#
# Velopack does the packing. Its library and the address in velopack_feed are what make an app
# update itself (lib/velopack.dart), and only these downloads have them. The archives of preview.sh
# stay as they are, so a package manager keeps charge of what it installed.
#
# The preview and release workflows run this. Elsewhere it needs .NET 10 and Python, which the
# devenv shell does not have, and on Linux a C compiler and mksquashfs.
#
# Output in app/build/installer/, all of which a release needs:
#   Flawlezz.dmg, Flawlezz-win-Setup.exe or Flawlezz.AppImage    what a person downloads
#   releases.<system>.json, Flawlezz-<version>-*full.nupkg       what the app looks for
#
# On a Mac, SIGNING_IDENTITY names the certificate to sign with. Every release needs the same one:
# macOS then sees an update as the same app, which keeps its access to the microphone.
# VPK is Velopack's command when it is installed already. UPDATE_FEED is where the app looks for
# updates, for a test the address of a folder with releases.
set -euo pipefail

velopack=1.2.161
library_sum=31de8f2cf05a47bd5328a9f98b0c41aec1582156f6075f1058b26941f7f17c20

die() {
  echo "installer: $*" >&2
  exit 1
}

cd "$(dirname "${BASH_SOURCE[0]}")/../.."
version=${1:-$(sed -nE 's/^version: ([0-9]+\.[0-9]+\.[0-9]+)\+[0-9]+[[:space:]]*$/\1/p' app/pubspec.yaml)}
[ -n "$version" ] || die "app/pubspec.yaml needs a version like 1.2.3+4"
out=${2:-app/build/installer}

case "$(uname -m)" in
  x86_64 | amd64) arch=x64 ;;
  aarch64 | arm64) arch=arm64 ;;
  *) die "unsupported processor $(uname -m)" ;;
esac

work=$(mktemp -d)
# A path that both bash and the programs of Windows understand.
if command -v cygpath >/dev/null; then work=$(cygpath -m "$work"); fi
trap 'rm -rf -- "$work"' EXIT

curl -sSfL --retry 3 -o "$work/library.zip" \
  "https://github.com/velopack/velopack/releases/download/$velopack/velopack_libc_$velopack.zip"
if command -v sha256sum >/dev/null; then sum=(sha256sum); else sum=(shasum -a 256); fi
echo "$library_sum  $work/library.zip" | "${sum[@]}" -c - >/dev/null ||
  die "the Velopack library is not the one expected"
# Windows has no unzip.
"$(command -v python || command -v python3)" -m zipfile -e "$work/library.zip" "$work"

if [ -z "${VPK:-}" ]; then
  dotnet tool install vpk --version "$velopack" --tool-path "$work/vpk" >/dev/null
  VPK=$work/vpk/vpk
fi
# VPK may be a command with arguments.
# shellcheck disable=SC2206
pack=($VPK pack --packId Flawlezz --packTitle Flawlezz --packAuthors Flawlezz
  --packVersion "$version" --outputDir "$work/packed" --delta None)

app=$work/app
# Tells the app where to look for updates, in the folder given.
feed() { echo "${UPDATE_FEED:-https://github.com/gabber235/Flawlezz}" >"$1/velopack_feed"; }
case "$(uname -s)" in
  Linux)
    cp -R "app/build/linux/$arch/release/bundle" "$app"
    # Velopack's own shared library starts only with glibc 2.39 or newer. Linked here, it needs
    # no newer one than the app itself does.
    cc -shared -o "$app/lib/velopack_libc.so" -Wl,--gc-sections -Wl,--whole-archive \
      "$work/lib-static/velopack_libc_linux_${arch}_gnu.a" -Wl,--no-whole-archive \
      -lgcc_s -lm -lpthread -ldl
    feed "$app/lib"
    "${pack[@]}" --packDir "$app" --mainExe learner --icon app/assets/flawlezz.png \
      --categories Education
    download=Flawlezz.AppImage
    ;;
  Darwin)
    app=$work/Flawlezz.app
    ditto app/build/macos/Build/Products/Release/Flawlezz.app "$app"
    cp "$work/lib/velopack_libc_osx.dylib" "$app/Contents/Frameworks/velopack_libc.dylib"
    feed "$app/Contents/Resources"
    # Velopack signs with the hardened runtime. That refuses frameworks without the same Apple
    # team, and there is none, so Release.entitlements turns library validation off. Turn it on
    # again when releases are signed with a Developer ID.
    "${pack[@]}" --packDir "$app" --mainExe Flawlezz --noInst \
      --signAppIdentity "${SIGNING_IDENTITY:--}" \
      --signEntitlements app/macos/Runner/Release.entitlements
    # Dragged from a disk image the app belongs to the learner, so an update never needs the
    # administrator. Velopack's own installer would make it the system's.
    download=Flawlezz.dmg
    mkdir "$work/disk"
    ditto -xk "$work"/packed/*-Portable.zip "$work/disk"
    ln -s /Applications "$work/disk/Applications"
    hdiutil create -volname Flawlezz -srcfolder "$work/disk" -format UDZO \
      "$work/packed/$download"
    ;;
  MINGW* | MSYS*)
    cp -R "app/build/windows/$arch/runner/Release" "$app"
    cp "$work/lib/velopack_libc_win_${arch}_msvc.dll" "$app/velopack_libc.dll"
    feed "$app"
    "${pack[@]}" --packDir "$app" --mainExe learner.exe --noPortable \
      --icon app/windows/runner/resources/app_icon.ico
    download=Flawlezz-win-Setup.exe
    ;;
  *) die "unsupported system $(uname -s)" ;;
esac

mkdir -p "$out"
cp "$work/packed/$download" "$work"/packed/releases.*.json "$work"/packed/*-full.nupkg "$out/"
echo "installer: $out/$download"
