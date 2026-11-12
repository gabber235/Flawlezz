# libkrun for macOS, the classic krun_* C API, as libkrun.1.dylib with its header and
# pkg-config file.
{ lib, fetchFromGitHub, rustPlatform, callPackage, libiconv }:

let
  version = "1.19.8";
  src = fetchFromGitHub {
    owner = "libkrun";
    repo = "libkrun";
    rev = "v${version}";
    hash = "sha256-JcMkgtoNlY2cK32ZjlyGCne2gIWXTSqQSEiOadUSd4E=";
  };
  init = callPackage ./init.nix { inherit src; };
in
rustPlatform.buildRustPackage {
  pname = "libkrun";
  inherit version src;

  cargoHash = "sha256-FrHkBeTO1RL/hRT0H6okuGdbGiGNljwUOepBsQvrEug=";

  # Only the library: the other workspace members need libclang for bindgen.
  cargoBuildFlags = [ "--package" "libkrun" ];
  doCheck = false;

  # Hands the prebuilt guest init to the init-blob crate instead of compiling it there.
  env.KRUN_INIT_BINARY_PATH = "${init}/bin/init";

  postInstall = ''
    install -Dm644 include/libkrun.h $out/include/libkrun.h
    mv $out/lib/libkrun.dylib $out/lib/libkrun.1.dylib
    ln -s libkrun.1.dylib $out/lib/libkrun.dylib
  '';

  # Makes the dylib relocatable so an app bundle can carry it: found through the
  # executable's rpath, and linked to the system libiconv instead of the store's.
  postFixup = ''
    install_name_tool \
      -id @rpath/libkrun.1.dylib \
      -change ${lib.getLib libiconv}/lib/libiconv.2.dylib /usr/lib/libiconv.2.dylib \
      $out/lib/libkrun.1.dylib
  '';

  passthru = { inherit init; };

  meta = {
    description = "Library for running a process in a lightweight virtual machine";
    homepage = "https://github.com/libkrun/libkrun";
    license = lib.licenses.asl20;
    platforms = [ "aarch64-darwin" ];
  };
}
