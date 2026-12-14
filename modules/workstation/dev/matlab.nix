# MATLAB through nix-matlab: the launchers are built in pkgs/matlab.nix.
# Nix gives the environment; you install MATLAB itself with the MathWorks installer
# (run matlab-shell). The install folder is set in ~/.config/matlab/nix.sh
# (see home/pganguli.nix).
{ pkgs, ... }: {
  # gtk2, which nixpkgs marks broken, is allowed in pkgs/config.nix (MATLAB needs it)

  environment.systemPackages = with pkgs.matlabPackages; [
    matlab        # starts MATLAB (after you install it)
    matlab-shell  # a shell in which the MathWorks installer runs
    matlab-mlint  # code checker
    matlab-mex    # builds MEX files
  ];
}
