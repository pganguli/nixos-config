# Records EnergyTrace (current, voltage, energy) from a LaunchPad's eZ-FET via libmsp430.
# Use:  energytrace <seconds> > trace.log   (columns: t[s] I[A] V[V] E[J]; "#" lines are debug)
{ lib, stdenv, fetchFromGitHub, makeWrapper, mspds-bin, libusb1, hidapi }:
stdenv.mkDerivation {
  pname = "energytrace-util";
  version = "0-unstable-2018-08-31";
  src = fetchFromGitHub {
    owner = "carrotIndustries";
    repo = "energytrace-util";
    rev = "d22c86b45e70f9bbc905e7b1fc52a4576e3f61a5";
    hash = "sha256-507YJxSkJwuTGc8IjgtOH2hPNB+/b5xiezisfTSAZRc=";
  };
  buildInputs = [ mspds-bin ];
  nativeBuildInputs = [ makeWrapper ];
  buildPhase = ''
    runHook preBuild
    $CC -O2 -o energytrace energytrace.c -lmsp430
    runHook postBuild
  '';
  # libmsp430.so dlopens libusb/hidapi at run time (as in mspdebug-tilib.nix)
  installPhase = ''
    runHook preInstall
    install -Dm755 energytrace $out/bin/energytrace
    wrapProgram $out/bin/energytrace \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ libusb1 hidapi ]}
    runHook postInstall
  '';
  meta = {
    description = "Read MSP430 LaunchPad EnergyTrace measurements without CCS";
    homepage = "https://github.com/carrotIndustries/energytrace-util";
    license = lib.licenses.gpl3Only;
    mainProgram = "energytrace";
    platforms = [ "x86_64-linux" ];
  };
}
