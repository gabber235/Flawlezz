# libkrun and libkrunfw joined into one prefix: lib holds libkrun and libkrunfw side by
# side (libkrun dlopens libkrunfw by file name), include holds libkrun.h, and
# lib/pkgconfig/libkrun.pc points at both.
#
# macOS builds both from pinned sources here; nixpkgs packages them for Linux only.
{ lib, stdenv, callPackage, symlinkJoin, libkrun, libkrunfw }:

let
  darwin = stdenv.hostPlatform.isDarwin;
  krun = if darwin then callPackage ./libkrun.nix { } else libkrun;
  krunfw = if darwin then callPackage ./libkrunfw.nix { } else libkrunfw;
in
symlinkJoin {
  name = "libkrun-${krun.version}-with-libkrunfw-${krunfw.version}";
  paths = [ (lib.getLib krun) (lib.getDev krun) (lib.getLib krunfw) ];
  postBuild = ''
    rm -f $out/lib/pkgconfig/libkrun.pc $out/share/pkgconfig/libkrun.pc
    mkdir -p $out/lib/pkgconfig
    cat > $out/lib/pkgconfig/libkrun.pc <<PC
    prefix=$out
    libdir=$out/lib
    includedir=$out/include

    Name: libkrun
    Version: ${krun.version}
    Description: Library providing Virtualization-based process isolation
    Libs: -L\''${libdir} -lkrun
    Cflags: -I\''${includedir}
    PC
  '';
  passthru = { inherit krun krunfw; };
}
