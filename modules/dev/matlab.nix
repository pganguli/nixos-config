# MATLAB through nix-matlab: the launchers are built in pkgs/matlab.nix.
# Nix gives the environment; you install MATLAB itself with the MathWorks installer
# (run matlab-shell). The install folder is set in ~/.config/matlab/nix.sh
# (see home/pganguli.nix).
{ pkgs, ... }: {
  # nix-matlab's library list includes gtk2, which nixpkgs 26.11 marks broken
  # (to be removed before 27.05). MATLAB R2026b's web-window library
  # (bin/glnxa64/libmwwebwindow_extprocess.so) dlopens libgtk-x11-2.0 and names
  # no GTK 3, so gtk2 stays in. "warn" builds it anyway, with a warning.
  # Check again before 27.05, when gtk2 is gone from nixpkgs.
  nixpkgs.config.problems.handlers."gtk+".broken = "warn";

  environment.systemPackages = with pkgs.matlabPackages; [
    matlab        # starts MATLAB (after you install it)
    matlab-shell  # a shell in which the MathWorks installer runs
    matlab-mlint  # code checker
    matlab-mex    # builds MEX files
  ];
}
