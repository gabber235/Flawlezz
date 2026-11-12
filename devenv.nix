{ pkgs, ... }:

{
  # Secrets come from 1Password through SecretSpec (see secretspec.toml).
  env.SECRETSPEC_PROVIDER = "onepassword://Seamlezz";

  packages = [
    pkgs.secretspec
    pkgs.cargo-tauri
    # Generates the Xcode project for the iPhone build.
    pkgs.xcodegen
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

  scripts = {
    # Runs every automated check: types, engine and screen tests, shell tests.
    check.exec = ''
      set -e
      bun install --frozen-lockfile
      bun run typecheck
      bun test
      cargo test --manifest-path shell/Cargo.toml
    '';
    # Starts the Mac app with live reload of the screen.
    dev.exec = "cd shell && cargo tauri dev";
  };
}
