{ inputs, me, ... }: {
  # "nix develop esp-dev#esp32s3-idf" uses the version locked in flake.lock
  nix.registry.esp-dev.flake = inputs.nixpkgs-esp-dev;

  nix.settings = {
    trusted-users = [ "root" "@wheel" ];
    auto-optimise-store = true;
  };

  # nh: "nh os switch" rebuilds this flake (no flags needed), with a build tree and a diff.
  # It also does the weekly garbage collection (it replaces nix.gc).
  programs.nh = {
    enable = true;
    flake = "/home/${me.username}/.config/nixos";
    clean = {
      enable = true;
      dates = "weekly";
      extraArgs = "--keep-since 14d";
    };
  };

  # Shared with the packages output in flake.nix
  nixpkgs.config = import ../../../pkgs/config.nix;
}
