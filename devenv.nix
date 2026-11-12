{ pkgs, config, ... }:

let
  libkrun = pkgs.callPackage ./nix/libkrun { };
in
{
  # Secrets come from 1Password through SecretSpec (see secretspec.toml).
  env.SECRETSPEC_PROVIDER = "onepassword://Seamlezz";

  packages = [
    pkgs.secretspec
    pkgs.cargo-tauri
    # The iPhone build: xcodegen generates the Xcode project, libimobiledevice (idevicesyslog)
    # reads a real device's log, and CocoaPods installs the Podfile's pods. `tauri ios init`
    # checks for these on PATH and installs any missing one with Homebrew.
    pkgs.xcodegen
    pkgs.libimobiledevice
    pkgs.cocoapods
    # libkrun runs workspace code in a small Linux VM. A Rust build script finds it with
    # pkg-config: `pkg-config libkrun` gives the link flags, and its libdir also holds
    # libkrunfw.5.dylib, which libkrun dlopens by file name at run time. Bundling copies both
    # dylibs from that libdir; the program needs the com.apple.security.hypervisor entitlement.
    pkgs.pkg-config
    libkrun
  ];

  # Builds with the installed Xcode: the Nix SDK has no iPhone parts.
  apple.sdk = null;

  languages.javascript = {
    enable = true;
    bun.enable = true;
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

  scripts = {
    # Runs every automated check: types, engine and screen tests, shell tests, and the sandbox with real VM runs.
    check.exec = ''
      set -e
      bun install --frozen-lockfile
      bun run typecheck
      bun test
      # The shell bundles the engine binary, and the engine embeds the runner's manifest, so a
      # fresh checkout builds the runner, then the engine, before the shell compiles.
      sandbox-build
      bun run --cwd engine build
      cargo test --manifest-path shell/Cargo.toml
      (cd sandbox && FLAWLEZZ_SANDBOX_GUEST="$PWD/target/release/flawlezz-sandbox-guest" cargo test)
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
