# nixpkgs.config for lenowo (modules/workstation/system/nix.nix) and for this
# repo's packages output (flake.nix), so "nix build .#<name>" matches the system.
{
  allowUnfree = true;
  segger-jlink.acceptLicense = true;   # needed by nrfutil (accepts SEGGER's license terms)
  # SEGGER's J-Link tools bundle Qt 4 (end of life), which nixpkgs marks as insecure. Only the
  # GUI tools use it (JLinkConfig, J-Flash...), not JLinkExe or the GDB server. The name has
  # the version in it: when segger-jlink updates, the build fails with the new name; change it here.
  # nix-matlab's library list includes gtk2, which nixpkgs 26.11 marks broken
  # (to be removed before 27.05). MATLAB R2026b's web-window library
  # (bin/glnxa64/libmwwebwindow_extprocess.so) dlopens libgtk-x11-2.0 and names
  # no GTK 3, so gtk2 stays in. "warn" builds it anyway, with a warning.
  # Check again before 27.05, when gtk2 is gone from nixpkgs.
  problems.handlers."gtk+".broken = "warn";
  # All insecure permits must be in this one list.
  permittedInsecurePackages = [
    "segger-jlink-qt4-970"
    # Zotero 10.0.9 runs on Firefox ESR 140, which reached end of life on
    # 2026-10-13 (no more security fixes), so nixpkgs 26.11 marks it insecure.
    # Allowed until nixpkgs ships a Zotero on a supported Firefox; then remove
    # this line (modules/workstation/desktop/gui.nix installs Zotero).
    "firefox-esr-140-bin-unwrapped-140.17.0esr"
  ];
}
