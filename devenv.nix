{ pkgs, lib, inputs, ... }:

let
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
  # Secrets come from 1Password through SecretSpec (see secretspec.toml).
  env.SECRETSPEC_PROVIDER = "onepassword://Seamlezz";

  packages = [
    pkgs.secretspec
    pkgs._1password-cli
    # Fearlezz proves each change with the checks in fearlezz.toml; gitleaks is its secret scan.
    inputs.fearlezz.packages.${pkgs.stdenv.system}.default
    pkgs.gitleaks
    # The visual eval's library lookup (packages/visual_script/eval/lookup_server.py) runs
    # EmbeddingGemma with these; `lookup-model` fetches the model into the user cache.
    (pkgs.python3.withPackages (ps: [ ps.numpy ps.onnxruntime ps.tokenizers ]))
  ]
  # Flutter for the app, Widgetbook and the visual kit. Linux only for now: the Mac keeps the
  # Flutter it builds the iPhone app with. The app's secure storage links against libsecret.
  ++ lib.optionals pkgs.stdenv.isLinux [
    (unstable.flutter.override { extraPkgConfigPackages = [ unstable.libsecret ]; })
  ]
  # CocoaPods installs the pods of the iPhone and Mac apps.
  ++ lib.optionals pkgs.stdenv.isDarwin [ pkgs.cocoapods ];

  # Builds with the installed Xcode: the Nix SDK has no iPhone parts.
  apple.sdk = lib.mkIf pkgs.stdenv.isDarwin null;

  languages.javascript = {
    enable = true;
    bun.enable = true;
    # A fresh checkout (a CI runner, a new worktree) gets its packages on entering the shell.
    bun.install.enable = true;
  };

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
  };
}
