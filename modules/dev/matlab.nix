# MATLAB through nix-matlab (https://gitlab.com/doronbehar/nix-matlab).
# Nix gives the environment; you install MATLAB itself with the MathWorks installer.
# The install folder is set in ~/.config/matlab/nix.sh (see home/pganguli.nix).
{ inputs, pkgs, ... }:
let
  nm = inputs.nix-matlab;

  # nix-matlab's own list of libraries, plus freetype. The MathWorks service
  # host (~/.MathWorks/ServiceHost, outside the MATLAB install) needs
  # libfreetype.so.6 for its web window service. Without it MATLAB shows
  # "Unable to communicate with required MathWorks services (error 5201)".
  targetPkgs = p: (nm.targetPkgs p) ++ [ p.freetype ];

  # The commands below are nix-matlab's, but built here from this system's pkgs
  # instead of taken from its overlay. nix-matlab builds its packages from its
  # own nixpkgs.legacyPackages, which ignores this system's nixpkgs.config, so
  # the gtk2 setting further down would not reach them.

  # Sets INSTALL_DIR from ~/.config/matlab/nix.sh. With check = false, a
  # missing file is fine (matlab-shell runs before MATLAB is installed).
  prefix = { check ? true }: ''
    # Needed for simulink even on wayland systems
    export QT_QPA_PLATFORM=xcb
    # Where the MathWorks installer put MATLAB (set in ~/.config/matlab/nix.sh)
    if [[ -f ~/.config/matlab/nix.sh ]]; then
      source ~/.config/matlab/nix.sh
  '' + pkgs.lib.optionalString check ''
    else
      echo "matlab: did not find ~/.config/matlab/nix.sh" >&2
      exit 1
    fi
    if [[ ! -d "$INSTALL_DIR" ]]; then
      echo "matlab: INSTALL_DIR $INSTALL_DIR isn't a directory" >&2
      exit 2
  '' + ''
    fi
  '';

  fhs = { name, description, script, extra ? { } }: pkgs.buildFHSEnv ({
    inherit name targetPkgs;
    runScript = pkgs.writeScript "${name}-runner" script;
    meta.description = description;
  } // extra);

  matlab = fhs {
    name = "matlab";
    description = "MATLAB itself: the GUI launcher";
    script = prefix { } + ''
      # Use the system libstdc++ instead of the older one that MATLAB bundles
      exec env \
        LD_PRELOAD=/lib/libstdc++.so \
        LD_LIBRARY_PATH=/usr/lib/xorg/modules/dri/ \
        $INSTALL_DIR/bin/matlab "$@"
    '';
    extra.extraInstallCommands = ''
      install -Dm644 ${desktopItem}/share/applications/matlab.desktop $out/share/applications/matlab.desktop
      substituteInPlace $out/share/applications/matlab.desktop \
        --replace-fail "@out@" ${placeholder "out"}
      for s in 64x64 256x256 512x512; do
        install -Dm644 ${nm}/icons/hicolor/$s/matlab.png $out/share/icons/hicolor/$s/apps/matlab.png
      done
    '';
  };

  matlab-shell = fhs {
    name = "matlab-shell";
    description = "A bash shell in which the MathWorks installer runs";
    script = prefix { check = false; } + ''
      cat <<'EOF'
      ============================
      nix-matlab shell. To install MATLAB:
      ${builtins.readFile "${nm}/install.adoc"}
      4. Finish the installation, and leave this shell (exit).
      ============================
      EOF
      exec bash
    '';
  };

  matlab-mlint = fhs {
    name = "mlint";
    description = "Check MATLAB code files for possible problems";
    script = prefix { } + ''
      exec $INSTALL_DIR/bin/glnxa64/mlint "$@"
    '';
  };

  matlab-mex = fhs {
    name = "mex";
    description = "Build MEX function or engine application";
    script = prefix { } + ''
      exec $INSTALL_DIR/bin/glnxa64/mex "$@"
    '';
  };

  desktopItem = pkgs.makeDesktopItem {
    desktopName = "Matlab";
    name = "matlab";
    exec = "@out@/bin/matlab -desktop %F";
    icon = "matlab";
    categories = [ "Utility" "TextEditor" "Development" "IDE" ];
    mimeTypes = [ "text/x-octave" "text/x-matlab" ];
    keywords = [ "science" "math" "matrix" "numerical computation" "plotting" ];
  };
in {
  # nix-matlab's library list includes gtk2, which nixpkgs 26.11 marks broken
  # (to be removed before 27.05). MATLAB R2026b's web-window library
  # (bin/glnxa64/libmwwebwindow_extprocess.so) dlopens libgtk-x11-2.0 and names
  # no GTK 3, so gtk2 stays in. "warn" builds it anyway, with a warning.
  # Check again before 27.05, when gtk2 is gone from nixpkgs.
  nixpkgs.config.problems.handlers."gtk+".broken = "warn";

  environment.systemPackages = [
    matlab        # starts MATLAB (after you install it)
    matlab-shell  # a shell in which the MathWorks installer runs
    matlab-mlint  # code checker
    matlab-mex    # builds MEX files
  ];
}
