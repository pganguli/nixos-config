# SSH client config and ssh-agent for the Plasma session
{ config, osConfig, lib, pkgs, ... }:
let
  # Host lists from secrets (modules/workstation/system/ssh-hosts.nix)
  secretHostLists = lib.filterAttrs (n: _: lib.hasPrefix "ssh-config/" n) osConfig.sops.secrets;
in {
  # Client config from the old dotfiles: ~/.ssh/config includes ~/.ssh/config.d/*
  home.file = {
    ".ssh/config".source = ./files/ssh/config;
    # Public parts (only "git" now)
    ".ssh/config.d" = {
      source = ./files/ssh/config.d;
      recursive = true;
    };
  } // lib.mapAttrs' (n: s:
    lib.nameValuePair ".ssh/config.d/${lib.removePrefix "ssh-config/" n}" {
      source = config.lib.file.mkOutOfStoreSymlink s.path;
    }) secretHostLists;

  # Tell every program in the Plasma session where the agent is. NixOS sets
  # SSH_AUTH_SOCK only when XDG_RUNTIME_DIR already exists while it builds the
  # login environment, which is not the case for the SDDM Wayland session, so
  # terminals, ssh and git did not see the agent and asked for the passphrase.
  xdg.configFile."plasma-workspace/env/ssh-agent.sh".text = ''
    export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/ssh-agent"
  '';

  # Load the SSH key into ssh-agent after login. ksshaskpass reads the
  # passphrase from KWallet; the first time, it asks and offers to remember it.
  systemd.user.services.ssh-add-keys = {
    Unit = {
      Description = "Add SSH keys to ssh-agent";
      After = [ "graphical-session.target" "ssh-agent.service" ];
      Requires = [ "ssh-agent.service" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Type = "oneshot";
      Environment = [
        "SSH_AUTH_SOCK=%t/ssh-agent"
        "SSH_ASKPASS=${pkgs.kdePackages.ksshaskpass}/bin/ksshaskpass"
        "SSH_ASKPASS_REQUIRE=force"
      ];
      ExecStart = "${pkgs.openssh}/bin/ssh-add %h/.ssh/ssh_ed25519";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
