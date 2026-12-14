# Halloy IRC client, connected to the soju bouncer on kitsune.
# Halloy supports soju's bouncer-networks extension, so one login lists every
# network soju is on (now just Libera), and IRCv3 chathistory fetches what was
# missed while this laptop was off.
#
# The soju password is soju-password in secrets/kitsune.yaml (the same one
# kitsune uses); sops decrypts it with my GPG key.
{ config, pkgs, me, ... }:
let
  sojuPassword = pkgs.writeShellScript "soju-password" ''
    exec ${pkgs.sops}/bin/sops decrypt --extract '["soju-password"]' \
      ${config.home.homeDirectory}/.config/nixos/secrets/kitsune.yaml
  '';
in {
  programs.halloy = {
    enable = true;
    settings.servers.kitsune = {
      server = "kitsune.${me.domain}";
      port = 6697;
      use_tls = true;
      nickname = "pgan";       # soju uses each network's own nick; this is for soju itself
      username = "pgan";       # soju user
      password_command = "${sojuPassword}";
    };
  };
}
