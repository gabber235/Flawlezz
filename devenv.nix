{ pkgs, lib, config, inputs, ... }:

let
  libkrun = pkgs.callPackage ./nix/libkrun { };
in
{
  # Secrets come from 1Password through SecretSpec (see secretspec.toml).
  env.SECRETSPEC_PROVIDER = "onepassword://Seamlezz";

  packages = [
    pkgs.secretspec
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
  ]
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

  scripts = {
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
  };
}
