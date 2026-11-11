{ pkgs, ... }:

{
  # Secrets come from 1Password through SecretSpec (see secretspec.toml).
  env.SECRETSPEC_PROVIDER = "onepassword://Seamlezz";

  packages = [ pkgs.secretspec ];

  scripts.flawlezz.exec = ''
    secretspec run --reason "run the learning tool hub" -- bun run src/main.ts
  '';

  languages.javascript = {
    enable = true;
    bun.enable = true;
  };
}
