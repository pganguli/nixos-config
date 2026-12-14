# What every host shares. Imported by hosts/lenowo and hosts/kitsune.
{ config, me, ... }: {
  # My login. Each host adds its own groups and keys.
  users.users.${me.username} = {
    isNormalUser = true;
    description = me.fullName;
    extraGroups = [ "wheel" ];
  };

  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # Secrets: secrets/<hostname>.yaml, decrypted at activation with this host's
  # SSH host key into /run/secrets (RAM). See secrets/README.md.
  sops = {
    defaultSopsFile = ../../secrets + "/${config.networking.hostName}.yaml";
    age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
    gnupg.sshKeyPaths = [ ];   # no RSA host keys as GPG keys
  };
}
