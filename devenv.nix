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
    # Generates the Xcode project for the iPhone build.
    pkgs.xcodegen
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
    # Runs every automated check: types, engine and screen tests, shell tests.
    check.exec = ''
      set -e
      bun install --frozen-lockfile
      bun run typecheck
      bun test
      cargo test --manifest-path shell/Cargo.toml
      sandbox-build
      (cd sandbox && FLAWLEZZ_SANDBOX_GUEST="$PWD/target/release/flawlezz-sandbox-guest" cargo test)
    '';
    # Builds the sandbox program and its guest side by side in sandbox/target/release, signed
    # for the Mac's hypervisor.
    sandbox-build.exec = ''
      set -e
      cd "$DEVENV_ROOT/sandbox"
      arch=$(uname -m)
      [ "$arch" = arm64 ] && arch=aarch64
      cargo build --release --target "$arch-unknown-linux-musl" --bin flawlezz-sandbox-guest
      cargo build --release --bin flawlezz-sandbox
      cp "target/$arch-unknown-linux-musl/release/flawlezz-sandbox-guest" target/release/
      if [ "$(uname)" = Darwin ]; then
        codesign --sign - --force --entitlements entitlements.plist target/release/flawlezz-sandbox
      fi
    '';
    # Starts the Mac app with live reload of the screen.
    dev.exec = "cd shell && cargo tauri dev";
  };
}
