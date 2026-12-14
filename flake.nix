{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";   # use the same nixpkgs as the system
    };
    # Declarative KDE Plasma settings (shortcuts, KWin, input, power) for Home Manager
    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    # MATLAB: an FHS environment for the MathWorks installer and MATLAB
    nix-matlab = {
      url = "gitlab:doronbehar/nix-matlab";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Secrets: encrypted in secrets/*.yaml, decrypted at boot with each host's SSH host key
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Claude Code CLI: tracks upstream releases faster than nixpkgs
    claude-code-nix.url = "github:sadjow/claude-code-nix";
    # ESP-IDF (nixpkgs has none): dev shells, used with "nix develop esp-dev#esp32s3-idf".
    # No "follows": it is built against its own nixpkgs (25.11), and the shells are
    # not part of the system, so they do not need to match this one.
    nixpkgs-esp-dev.url = "github:mirrexagon/nixpkgs-esp-dev";
    # Sources for the bare-metal nRF54 build (Projects/nrf54-pwrbench): Nordic's MDK and CMSIS
    # headers. Not flakes; modules/workstation/dev/languages.nix exports them as $NRFX and $CMSIS.
    nrfx = { url = "github:NordicSemiconductor/nrfx"; flake = false; };
    cmsis = { url = "github:ARM-software/CMSIS_6"; flake = false; };
  };

  outputs = { self, nixpkgs, home-manager, claude-code-nix, sops-nix, ... }@inputs:
    let
      me = import ./me.nix;   # name, email, SSH key, domain
      # Overlays: fixes to nixpkgs packages, then this repo's own packages
      repoOverlays = [ (import ./pkgs/fixes.nix) (import ./pkgs { inherit inputs; }) ];

      # A laptop with my full desktop setup. hosts/<name>/ holds only its
      # hardware; hosts/README.md tells how to add one.
      workstation = name: nixpkgs.lib.nixosSystem {
        specialArgs = { inherit inputs me; };
        modules = [
          ./hosts/${name}
          ./modules/common
          ./modules/workstation
          sops-nix.nixosModules.sops
          home-manager.nixosModules.home-manager
          { nixpkgs.overlays = [ claude-code-nix.overlays.default ] ++ repoOverlays; }
        ];
      };
    in {
      nixosConfigurations.lenowo = workstation "lenowo";

      # Oracle Cloud micro VM (soju, Miniflux, ntfy). Built on lenowo, never on the VM:
      #   nix run .#kitsune-deploy
      # Recreating it from scratch: hosts/kitsune/README.md
      nixosConfigurations.kitsune = nixpkgs.lib.nixosSystem {
        specialArgs = { inherit inputs me; };
        modules = [ ./hosts/kitsune sops-nix.nixosModules.sops ];
      };

      # "nix run .#<name>"
      apps.x86_64-linux =
        let
          pkgs = nixpkgs.legacyPackages.x86_64-linux;
          inherit (nixpkgs) lib;
        in
        # keys: the private keys in secrets/bootstrap.yaml (secrets/README.md)
        import ./apps/keys.nix { inherit pkgs lib me; }
        # kitsune-provision, kitsune-deploy
        // import ./hosts/kitsune/apps.nix { inherit pkgs lib self me; };

      # This repo's packages, e.g. "nix build .#msp430-gcc". Same nixpkgs config
      # as lenowo (pkgs/config.nix), without evaluating all of lenowo.
      packages.x86_64-linux =
        let pkgs = import nixpkgs {
          system = "x86_64-linux";
          config = import ./pkgs/config.nix;
          overlays = repoOverlays;
        };
        in {
          inherit (pkgs)
            msp430-gcc mspdebug-tilib energytrace-util nrfutil uppaal eduroam-iwd;
          inherit (pkgs.matlabPackages) matlab matlab-shell matlab-mlint matlab-mex;
        };
    };
}
