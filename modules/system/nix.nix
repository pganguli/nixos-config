{ inputs, username, ... }: {
  # "nix develop esp-dev#esp32s3-idf" uses the version locked in flake.lock
  nix.registry.esp-dev.flake = inputs.nixpkgs-esp-dev;

  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    trusted-users = [ "root" "@wheel" ];
    auto-optimise-store = true;
  };

  # nh: "nh os switch" rebuilds this flake (no flags needed), with a build tree and a diff.
  # It also does the weekly garbage collection (it replaces nix.gc).
  programs.nh = {
    enable = true;
    flake = "/home/${username}/.config/nixos";
    clean = {
      enable = true;
      dates = "weekly";
      extraArgs = "--keep-since 14d";
    };
  };

  nixpkgs.config.allowUnfree = true;
  nixpkgs.config.segger-jlink.acceptLicense = true;   # needed by nrfutil (accepts SEGGER's license terms)
  # SEGGER's J-Link tools bundle Qt 4 (end of life), which nixpkgs marks as insecure. Only the
  # GUI tools use it (JLinkConfig, J-Flash...), not JLinkExe or the GDB server. The name has
  # the version in it: when segger-jlink updates, the build fails with the new name; change it here.
  # All insecure permits must be in this one list: nixpkgs.config does not
  # combine lists from several modules (one definition replaces the other).
  nixpkgs.config.permittedInsecurePackages = [
    "segger-jlink-qt4-970"
    # Zotero 10.0.9 runs on Firefox ESR 140, which reached end of life on
    # 2026-10-13 (no more security fixes), so nixpkgs 26.11 marks it insecure.
    # Allowed until nixpkgs ships a Zotero on a supported Firefox; then remove
    # this line (modules/desktop/gui.nix installs Zotero).
    "firefox-esr-140-bin-unwrapped-140.17.0esr"
  ];
}
