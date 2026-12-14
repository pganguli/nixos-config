# This repo's own packages, as an overlay (added in flake.nix). Each can be
# built on its own: nix build .#<name>
{ inputs }:
final: prev: {
  # TI's MSP430 toolchain and probe tools (used in modules/workstation/dev/msp430.nix)
  msp430-gcc = final.callPackage ./msp430-gcc.nix { };
  mspdebug-tilib = final.callPackage ./mspdebug-tilib.nix { };
  energytrace-util = final.callPackage ./energytrace-util.nix { };

  # nrfutil with a newer nrfutil-device than nixpkgs (see nrfutil/)
  nrfutil = final.callPackage ./nrfutil/package.nix { };

  # UPPAAL 5.1.0-beta6 instead of nixpkgs' 5.0.0
  uppaal = final.callPackage ./uppaal.nix { inherit prev; };

  # Converts SecureW2's eduroam profile for iwd (modules/workstation/network/eduroam.nix)
  eduroam-iwd = final.callPackage ./eduroam-iwd { };

  # MATLAB launchers from nix-matlab, built against this nixpkgs
  # (modules/workstation/dev/matlab.nix)
  matlabPackages = final.lib.recurseIntoAttrs
    (final.callPackage ./matlab.nix { nix-matlab = inputs.nix-matlab; });
}
