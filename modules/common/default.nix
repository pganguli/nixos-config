# What every host shares. Imported by hosts/lenowo and hosts/kitsune.
{ config, lib, me, ... }:
let
  hostSecrets = ../../secrets + "/${config.networking.hostName}.yaml";
in {
  # My login. Each host adds its own groups and keys.
  users.users.${me.username} = {
    isNormalUser = true;
    description = me.fullName;
    extraGroups = [ "wheel" ];
  };

  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # Secrets, decrypted at activation with this host's SSH host key into
  # /run/secrets (RAM). The default file is secrets/<hostname>.yaml, if the
  # host has one; workstations also share secrets/workstation.yaml.
  # See secrets/README.md.
  sops = {
    defaultSopsFile = lib.mkIf (builtins.pathExists hostSecrets) hostSecrets;
    age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
    gnupg.sshKeyPaths = [ ];   # no RSA host keys as GPG keys
  };
}
