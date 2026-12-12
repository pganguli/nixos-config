# mspdebug's "tilib" driver (MSP-FET, LaunchPad eZ-FET) loads TI's libmsp430.so at run time
{ lib, symlinkJoin, makeWrapper, mspdebug, mspds-bin, libusb1, hidapi }:
symlinkJoin {
  name = "mspdebug-tilib";
  paths = [ mspdebug ];
  nativeBuildInputs = [ makeWrapper ];
  postBuild = ''
    wrapProgram $out/bin/mspdebug \
      --prefix LD_LIBRARY_PATH : ${mspds-bin}/lib:${lib.makeLibraryPath [ libusb1 hidapi ]}
  '';
}
