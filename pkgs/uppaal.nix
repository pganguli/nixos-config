# UPPAAL: modeling and verification of real-time systems (timed automata).
# 5.1.0-beta6: nixpkgs only has 5.0.0 (2023). Drop this file (and its line in
# default.nix) once nixpkgs catches up.
# Beta6 needs Java 21 (the package's "jdk17" argument is just the JDK it wraps).
{ prev, jdk21, fetchzip }:
(prev.uppaal.override { jdk17 = jdk21; }).overrideAttrs (old: {
  version = "5.1.0-beta6";
  src = fetchzip {
    url = "https://download.uppaal.org/uppaal-5.1/uppaal-5.1.0/uppaal-5.1.0-beta6-linux64.zip";
    hash = "sha256-v+ENLv6WniH2rY09y27XzneThjMYJ9gck2Kwa+M0j9A=";
  };
  # The package only wraps the GUI; expose the command-line verifier too.
  postInstall = (old.postInstall or "") + ''
    ln -s $out/lib/uppaal/bin/verifyta $out/bin/verifyta
  '';
})
