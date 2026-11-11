{ pkgs, ... }:

{
  # Secrets come from 1Password through SecretSpec (see secretspec.toml).
  env.SECRETSPEC_PROVIDER = "onepassword://Seamlezz";

  packages = [
    pkgs.secretspec
    pkgs.cargo-tauri
  ];

  languages.javascript = {
    enable = true;
    bun.enable = true;
  };

  languages.rust.enable = true;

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
