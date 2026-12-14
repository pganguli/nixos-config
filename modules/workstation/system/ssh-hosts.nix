# My SSH host lists (~/.ssh/config.d/home, unc, vps) are in
# secrets/workstation.yaml under ssh-config/: they are not secret, but this repo
# is public, and they name the machines I can log in to and as whom.
# sops-nix writes them to /run/secrets/ssh-config/<name>, owned by me;
# home/ssh.nix links them into ~/.ssh/config.d/.
# Change one: "sops secrets/workstation.yaml", then switch.
{ lib, me, ... }: {
  sops.secrets = lib.genAttrs (map (n: "ssh-config/${n}") [ "home" "unc" "vps" ]) (_: {
    sopsFile = ../../../secrets/workstation.yaml;
    owner = me.username;   # mode 0400: ssh refuses config files others can write
  });
}
