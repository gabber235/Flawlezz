# libkrunfw for macOS: the guest Linux kernel, wrapped in a dylib that libkrun loads.
#
# Building the kernel on macOS takes minutes and needs a case sensitive volume, so this
# compiles the release's prebuilt kernel bundle (kernel.c, the kernel image as a C array)
# exactly as the upstream Makefile does.
{ lib, stdenv, fetchurl }:

stdenv.mkDerivation (finalAttrs: {
  pname = "libkrunfw";
  version = "5.6.2";

  src = fetchurl {
    url = "https://github.com/libkrun/libkrunfw/releases/download/v${finalAttrs.version}/libkrunfw-prebuilt-aarch64.tgz";
    hash = "sha256-re9nOcw72iobV/BMCMy/3yBqbIMddrMt4b7dwOeYToY=";
  };

  buildPhase = ''
    runHook preBuild
    $CC -fPIC -DABI_VERSION=5 -shared \
      -Wl,-install_name,@rpath/libkrunfw.5.dylib \
      -o libkrunfw.5.dylib kernel.c
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 libkrunfw.5.dylib $out/lib/libkrunfw.5.dylib
    ln -s libkrunfw.5.dylib $out/lib/libkrunfw.dylib
    runHook postInstall
  '';

  meta = {
    description = "Guest kernel bundle for libkrun, built from the prebuilt kernel image";
    homepage = "https://github.com/libkrun/libkrunfw";
    license = [ lib.licenses.lgpl21Only lib.licenses.gpl2Only ];
    platforms = [ "aarch64-darwin" ];
  };
})
