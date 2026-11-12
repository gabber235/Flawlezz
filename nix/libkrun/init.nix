# The small init program libkrun runs first inside every guest: a static aarch64 Linux
# binary, embedded into libkrun at build time.
#
# Upstream cross compiles it on macOS with clang and lld against a sysroot made of
# Debian packages. This does the same with the packages pinned. Snapshot URLs keep
# working after Debian replaces a package in a point release.
{ lib, stdenvNoCC, fetchurl, llvmPackages, src }:

let
  debian = name: path: hash: fetchurl {
    inherit name hash;
    urls = [
      "https://deb.debian.org/debian/${path}"
      "https://snapshot.debian.org/archive/debian/20261112T000000Z/${path}"
    ];
  };
  debs = [
    (debian "libc6.deb" "pool/main/g/glibc/libc6_2.36-9+deb12u14_arm64.deb"
      "sha256:01f4330719fd4f65580e16ea5a0527f372fca750e8f588d26deaf09f2d3b1cf4")
    (debian "libc6-dev.deb" "pool/main/g/glibc/libc6-dev_2.36-9+deb12u14_arm64.deb"
      "sha256:8bc395bf2ee9939f1a6ae395f974cffdcf541d98f99adfe89ce7e4bef36d159e")
    (debian "libgcc-12-dev.deb" "pool/main/g/gcc-12/libgcc-12-dev_12.2.0-14+deb12u1_arm64.deb"
      "sha256:c83d28b7c3397c25f15ae17783fce78716a3d7cd415940940cc2af8dc4db8d6d")
    (debian "linux-libc-dev.deb" "pool/main/l/linux/linux-libc-dev_6.1.176-1_arm64.deb"
      "sha256:eeca5ec13bed7206f8171fab9a48e84119dcc20cc79557f104628447a524ad10")
  ];
  clang = llvmPackages.clang-unwrapped;
in
stdenvNoCC.mkDerivation {
  pname = "libkrun-init";
  version = "1.19.8";
  inherit src;

  nativeBuildInputs = [ llvmPackages.bintools-unwrapped ];

  dontConfigure = true;

  buildPhase = ''
    runHook preBuild
    mkdir sysroot
    for deb in ${lib.concatStringsSep " " debs}; do
      ( cd sysroot && llvm-ar x "$deb" && tar xf data.tar.* && rm -f data.tar.* control.tar.* debian-binary )
    done
    gcc_lib=$PWD/sysroot/usr/lib/gcc/aarch64-linux-gnu/12
    ${clang}/bin/clang -target aarch64-linux-gnu \
      -resource-dir ${llvmPackages.clang}/resource-root \
      --ld-path=${llvmPackages.lld}/bin/ld.lld \
      --sysroot "$PWD/sysroot" -B"$gcc_lib" -L"$gcc_lib" \
      -Wl,-strip-debug -Wno-c23-extensions \
      -O2 -static -Wall \
      -o krun-init src/init_blob/init/init.c src/init_blob/init/dhcp.c
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 krun-init $out/bin/init
    runHook postInstall
  '';

  dontFixup = true;
}
