{ pkgs, ... }:

{
  # Secrets come from 1Password through SecretSpec (see secretspec.toml).
  env.SECRETSPEC_PROVIDER = "onepassword://Seamlezz";

  packages = [ pkgs.secretspec ];

  languages.javascript = {
    enable = true;
    bun.enable = true;
  };
}
