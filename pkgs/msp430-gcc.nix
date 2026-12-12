# TI's prebuilt msp430-elf GCC toolchain (nixpkgs' pkgsCross.msp430 does not evaluate).
# Both downloads are public; no click-through is needed.
# Use:  msp430-elf-gcc -mmcu=msp430g2553 -Os -o main.elf main.c
# The wrapper adds -I and -L for TI's device headers and linker scripts.
{ lib, stdenv, fetchurl, autoPatchelfHook, unzip, makeWrapper,
  zlib, ncurses5, expat, gmp, mpfr, libmpc }:
let
  base = "http://software-dl.ti.com/msp430/msp430_public_sw/mcu/msp430/MSPGCC/9_3_1_2/export";
in
stdenv.mkDerivation {
  pname = "msp430-gcc";
  version = "9.3.1.11";

  srcs = [
    (fetchurl {
      url = "${base}/msp430-gcc-9.3.1.11_linux64.tar.bz2";
      hash = "sha256-tghRthVl493SGTKYo/rFEgwkAllxdBBsxfhIK56ZhuY=";
    })
    (fetchurl {
      url = "${base}/msp430-gcc-support-files-1.212.zip";
      hash = "sha256-Oxo58Qo0Tf77dn5grDW+zvTAZQE76GmTGVsTil+wuNY=";
    })
  ];
  sourceRoot = ".";

  nativeBuildInputs = [ autoPatchelfHook unzip makeWrapper ];
  buildInputs = [ stdenv.cc.cc.lib zlib ncurses5 expat gmp mpfr libmpc ];
  # gdb-py wants a specific Python, which TI does not ship
  autoPatchelfIgnoreMissingDeps = [ "libpython*" ];
  dontStrip = true;

  installPhase = ''
    mkdir -p $out
    cp -r msp430-gcc-9.3.1.11_linux64/. $out/
    cp -r msp430-gcc-support-files/include $out/include
    for t in gcc g++ c++; do
      wrapProgram $out/bin/msp430-elf-$t --add-flags "-I$out/include -L$out/include"
    done
  '';

  meta = {
    description = "TI MSP430 GCC toolchain (msp430-elf)";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
  };
}
