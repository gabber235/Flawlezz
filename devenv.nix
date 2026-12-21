{ pkgs, lib, config, inputs, ... }:

let
  libkrun = pkgs.callPackage ./nix/libkrun { };
  unstable = inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.system};
  # EmbeddingGemma for the visual eval's library lookup, pinned to one revision and checked.
  # The tokenizer's digest reads to gitleaks as an API key; it is the public file's SHA-256
  # (checked against Hugging Face at this revision), so only that line is allowed.
  lookupModel = {
    repo = "onnx-community/embeddinggemma-300m-ONNX";
    rev = "5090578d9565bb06545b4552f76e6bc2c93e4a66";
    files = {
      "onnx/model_q4.onnx" = "ad1dfee81a70f7944b9b9d1cc6e48075b832881cf33fab2f2b248be78f3f0043";
      "onnx/model_q4.onnx_data" = "599962c3143b040de2dd05e5975be3e9091dd067cacc6a8f7186e3203bab9e02";
      "tokenizer.json" = "4dda02faaf32bc91031dc8c88457ac272b00c1016cc679757d1c441b248b9c47"; # gitleaks:allow
    };
  };
in
{
  # The look tests' browser on Linux (see the module).
  imports = [ ./nix/playwright.nix ];

  # Secrets come from 1Password through SecretSpec (see secretspec.toml).
  env.SECRETSPEC_PROVIDER = "onepassword://Seamlezz";

  packages = [
    pkgs.secretspec
    # The release pipeline reads its signing identity from 1Password through SecretSpec.
    pkgs._1password-cli
    # package-app reads the version and the runner manifest with it.
    pkgs.jq
    # Fearlezz proves each change with the checks in fearlezz.toml; gitleaks is its secret scan
    # and ffmpeg compares the stills a check takes with those of the base commit.
    inputs.fearlezz.packages.${pkgs.stdenv.system}.default
    pkgs.gitleaks
    pkgs.ffmpeg
    # libkrun runs workspace code in a small Linux VM. A Rust build script finds it with
    # pkg-config: `pkg-config libkrun` gives the link flags, and its libdir also holds
    # libkrunfw.5.dylib, which libkrun dlopens by file name at run time. Bundling copies both
    # dylibs from that libdir; the program needs the com.apple.security.hypervisor entitlement.
    pkgs.pkg-config
    libkrun
    # The visual eval's library lookup (packages/visual_script/eval/lookup_server.py) runs
    # EmbeddingGemma with these; `lookup-model` fetches the model into the user cache.
    (pkgs.python3.withPackages (ps: [ ps.numpy ps.onnxruntime ps.tokenizers ]))
  ]
  # Flutter for the visual kit packages and their eval. Linux only for now: the Mac keeps the
  # Flutter it builds the iPhone app with.
  ++ lib.optionals pkgs.stdenv.isLinux [ unstable.flutter ]
  # The Mac app and its iPhone build. CI also builds this shell on Linux, where only the sandbox
  # is proven, so these stay on the Mac: xcodegen generates the Xcode project, libimobiledevice
  # (idevicesyslog) reads a real device's log, and CocoaPods installs the Podfile's pods.
  # `tauri ios init` checks for these on PATH and installs any missing one with Homebrew.
  ++ lib.optionals pkgs.stdenv.isDarwin [
    pkgs.cargo-tauri
    pkgs.xcodegen
    pkgs.libimobiledevice
    pkgs.cocoapods
  ];

  # Builds with the installed Xcode: the Nix SDK has no iPhone parts.
  apple.sdk = lib.mkIf pkgs.stdenv.isDarwin null;

  languages.javascript = {
    enable = true;
    bun.enable = true;
    # A fresh checkout (a CI runner, a new worktree) gets its packages on entering the shell.
    bun.install.enable = true;
  };

  languages.rust = {
    enable = true;
    channel = "stable";
    # The Mac itself, plus the iPhone and its simulators (Tauri asks for the Intel one too), and
    # static Linux for the sandbox's guest program, which runs inside its VM.
    targets = [ "aarch64-apple-ios" "aarch64-apple-ios-sim" "x86_64-apple-ios" "aarch64-unknown-linux-musl" "x86_64-unknown-linux-musl" ];
  };

  # The engine runs Workspace code through the sandbox built by sandbox-build.
  env.FLAWLEZZ_SANDBOX = "${config.devenv.root}/sandbox/target/release/flawlezz-sandbox";
  # The sandbox's VM tests boot this guest; without it they cannot run.
  env.FLAWLEZZ_SANDBOX_GUEST = "${config.devenv.root}/sandbox/target/release/flawlezz-sandbox-guest";

  # Where `lookup-model` puts the model and the visual eval looks for it: a cache outside git,
  # shared by every checkout.
  enterShell = ''
    export EVAL_LOOKUP_MODELS="''${XDG_CACHE_HOME:-$HOME/.cache}/flawlezz/models"
  '';

  scripts = {
    # Downloads EmbeddingGemma (about 200 MB) for the visual eval's library lookup into
    # $EVAL_LOOKUP_MODELS, and checks every file; a file already there and intact is kept.
    lookup-model.exec = ''
      set -euo pipefail
      dir="$EVAL_LOOKUP_MODELS/${baseNameOf lookupModel.repo}"
      ${lib.concatStrings (lib.mapAttrsToList (file: sum: ''
        mkdir -p "$(dirname "$dir/${file}")"
        if ! echo "${sum}  $dir/${file}" | shasum -a 256 --check --status 2>/dev/null; then
          curl -fL --retry 3 -o "$dir/${file}.part" "https://huggingface.co/${lookupModel.repo}/resolve/${lookupModel.rev}/${file}"
          echo "${sum}  $dir/${file}.part" | shasum -a 256 --check --quiet
          mv "$dir/${file}.part" "$dir/${file}"
        fi
      '') lookupModel.files)}
      echo "$dir"
    '';
    # Proves the commit with every check in fearlezz.toml, fresh, the way CI does. While working,
    # `fearlezz run` proves a piece of work and reuses what did not change.
    check.exec = "fearlezz run --ci";
    # What the shell needs before it compiles: it bundles the engine binary and the built screen,
    # and the engine embeds the runner's manifest, so the runner is built first.
    shell-deps.exec = ''
      set -e
      sandbox-build
      bun run --cwd "$DEVENV_ROOT/engine" build
      bun run --cwd "$DEVENV_ROOT/screen" build
    '';
    # Builds the runner in sandbox/target/release: the sandbox program (signed for the Mac's
    # hypervisor), its guest, and the libkrun libraries it finds beside itself. Writes
    # runner-manifest.json there with each file's checksum, which engine/build.ts embeds.
    sandbox-build.exec = ''
      set -e
      cd "$DEVENV_ROOT/sandbox"
      arch=$(uname -m)
      [ "$arch" = arm64 ] && arch=aarch64
      cargo build --release --target "$arch-unknown-linux-musl" --bin flawlezz-sandbox-guest
      cargo build --release --bin flawlezz-sandbox
      cp "target/$arch-unknown-linux-musl/release/flawlezz-sandbox-guest" target/release/
      if [ "$(uname)" = Darwin ]; then
        # The runner ships outside the nix store, so it links the system libiconv, as libkrun does.
        for store_lib in $(otool -L target/release/flawlezz-sandbox | awk '/^\t\/nix\/store\/.*libiconv/ { print $1 }'); do
          install_name_tool -change "$store_lib" "/usr/lib/$(basename "$store_lib")" target/release/flawlezz-sandbox
        done
        codesign --sign - --force --entitlements entitlements.plist target/release/flawlezz-sandbox
        libs="libkrun.1.dylib libkrunfw.5.dylib"
      else
        libs="libkrun.so.1 libkrunfw.so.5"
      fi
      # The devenv profile's lib folder holds libkrunfw beside libkrun.
      libdir=$(pkg-config --variable=libdir libkrun)
      cd target/release
      for lib in $libs; do
        cp -fL "$libdir/$lib" .
        chmod u+w "$lib"
      done
      {
        printf '['
        sep=
        for file in flawlezz-sandbox flawlezz-sandbox-guest $libs; do
          executable=false
          case "$file" in flawlezz-*) executable=true ;; esac
          printf '%s{"name":"%s","sha256":"%s","bytes":%s,"executable":%s}' "$sep" "$file" "$(shasum -a 256 "$file" | cut -d' ' -f1)" "$(wc -c < "$file" | tr -d ' ')" "$executable"
          sep=,
        done
        printf ']\n'
      } > runner-manifest.json
    '';
    # Starts the Mac app with live reload of the screen.
    dev.exec = "cd shell && cargo tauri dev";
    # Builds what a GitHub release carries (fearlezz.toml [release.github]): the signed app zipped
    # as dist/Flawlezz-<version>.zip, and the runner files the app downloads from that release
    # (engine/build.ts points it there). The version is the shell's Cargo.toml, which
    # release-please bumps.
    package-app.exec = ''
      set -euo pipefail
      cd "$DEVENV_ROOT"
      # With the release identity given (CI, from secretspec.toml), sign with it from a keychain
      # of its own; otherwise this machine's Apple Development identity signs.
      if [ -n "''${FLAWLEZZ_SIGNING_P12:-}" ]; then
        keychain="$(mktemp -d)/release.keychain-db"
        password="$(openssl rand -hex 16)"
        security create-keychain -p "$password" "$keychain"
        security set-keychain-settings "$keychain"
        security unlock-keychain -p "$password" "$keychain"
        # security import tells the format from the file's extension.
        p12="$(mktemp -d)/release.p12"
        printf '%s' "$FLAWLEZZ_SIGNING_P12" | base64 --decode > "$p12"
        security import "$p12" -k "$keychain" -P "$FLAWLEZZ_SIGNING_PASSWORD" -T /usr/bin/codesign
        rm -f "$p12"
        # Apple's intermediate that issues Apple Development certificates, so codesign trusts it.
        curl -fsSL https://www.apple.com/certificateauthority/AppleWWDRCAG3.cer -o "$keychain.wwdr.cer"
        security import "$keychain.wwdr.cer" -k "$keychain" || true
        security set-key-partition-list -S apple-tool:,apple: -s -k "$password" "$keychain" > /dev/null
        security list-keychains -d user -s "$keychain" $(security list-keychains -d user | tr -d '"')
        trap 'security delete-keychain "$keychain"' EXIT
      fi
      identity="$(security find-identity -v -p codesigning | sed -n 's/.*"\(Apple Development: [^"]*\)".*/\1/p' | head -1)"
      if [ -z "$identity" ]; then
        # A release must carry the identity: an ad-hoc signature changes with every build, so
        # macOS would ask for the engine's keychain items again after each update.
        if [ -n "''${FLAWLEZZ_SIGNING_P12:-}" ]; then
          echo "The release identity from secretspec.toml is not a valid Apple Development identity." >&2
          exit 1
        fi
        # The release pull request's dry run has no identity; it proves the app packages.
        echo "No Apple Development identity found; signing ad hoc." >&2
        identity=-
      fi
      # The engine signs itself with the identity (engine/build.ts); Tauri copies it into the
      # bundle as is, and the bundle is sealed around it without --deep so it keeps that signature.
      shell-deps
      (cd shell && cargo tauri build --bundles app --no-sign --ci)
      app="shell/target/release/bundle/macos/Flawlezz.app"
      codesign --force --sign "$identity" "$app"
      codesign --verify --strict "$app"
      version="$(cargo metadata --manifest-path shell/Cargo.toml --no-deps --format-version 1 | jq -r '.packages[0].version')"
      rm -rf dist
      mkdir -p dist
      # ditto keeps the bundle's signature and symlinks, which plain zip can break.
      ditto -c -k --keepParent "$app" "dist/Flawlezz-$version.zip"
      # The runner files under the names the engine's manifest gives them.
      jq -r '.[].name' sandbox/target/release/runner-manifest.json | while read -r file; do
        cp "sandbox/target/release/$file" dist/
      done
      echo "dist/Flawlezz-$version.zip"
    '';
  };
}
