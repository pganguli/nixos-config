# soju IRC bouncer (replaces ZNC). Keeps you on Libera while lenowo and the
# phone are off; clients with IRCv3 chathistory (Halloy, Goguma, gamja) fetch
# exactly what they missed. Its TLS certificate comes from acme.nix.
#
# soju keeps users, networks and channels in its database; soju-setup below
# writes them from this file on every start, so this file stays the source.
#
# Secrets (secrets/kitsune.yaml):
#   soju-password   my password for logging in to soju (Halloy reads it too)
#   libera-sasl     my Libera (NickServ) account password
{ config, lib, pkgs, ... }:
let
  domain = config.kitsune.domain;
  certDir = config.security.acme.certs.${domain}.directory;
  sojuctl = "${lib.getExe' pkgs.soju "sojuctl"} -config ${config.services.soju.configFile}";

  user = "pgan";
  libera = {
    name = "libera";
    addr = "ircs://irc.libera.chat:6697";
    nick = "pgan";
    saslUser = "pgan";        # Libera account name
    channels = [ "#octave" ];
  };
  port = 6697;
in {
  services.soju = {
    enable = true;
    hostName = domain;
    listen = [ "ircs://:${toString port}" ];
    tlsCertificate = "${certDir}/fullchain.pem";
    tlsCertificateKey = "${certDir}/key.pem";
    # Plain-text logs, one file per channel and day, in ZNC's log format (so
    # the old ZNC logs are copied straight in). Chat history works from these.
    messageStoreDriver = "fs";
    adminSocket.enable = true;   # for sojuctl
  };

  systemd.services.soju = {
    wants = [ "acme-${domain}.service" ];
    after = [ "acme-${domain}.service" ];
    serviceConfig = {
      # Read the certificate (group "acme"). soju re-reads it on SIGHUP, which
      # is what a renewal sends, so IRC connections stay up.
      SupplementaryGroups = [ "acme" ];
      # On 1 GB, if the kernel must kill something, prefer anything but soju
      OOMScoreAdjust = -500;
    };
  };

  # Declare the user, the Libera network, SASL and channels. Each step creates
  # the thing if missing, otherwise updates it (all idempotent).
  systemd.services.soju-setup = {
    description = "Declare soju users, networks and channels";
    wantedBy = [ "soju.service" ];
    after = [ "soju.service" ];
    bindsTo = [ "soju.service" ];
    onFailure = [ "notify-failure@%n.service" ];   # alert on ntfy (ntfy.nix)
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      LoadCredential = [
        "soju-password:${config.sops.secrets.soju-password.path}"
        "libera-sasl:${config.sops.secrets.libera-sasl.path}"
      ];
    };
    script = ''
      set -eu
      ctl() { ${sojuctl} "$@"; }
      as() { ctl user run ${user} "$@"; }
      pass=$(< "$CREDENTIALS_DIRECTORY/soju-password")
      sasl=$(< "$CREDENTIALS_DIRECTORY/libera-sasl")

      # Wait for the admin socket
      for _ in $(seq 30); do [ -S /run/soju/admin ] && break; sleep 1; done

      # (sojuctl exits 1 on any error. Output formats checked against soju 0.11.)
      if ctl user status ${user} >/dev/null 2>&1; then
        ctl user update ${user} -password "$pass"
      else
        ctl user create -username ${user} -password "$pass" -admin
      fi

      # Only created when missing: "network update" would reconnect to Libera.
      # To change addr or nick later: sojuctl user run ${user} network update ${libera.name} ...
      # ("network status" lines start with the network name)
      if ! as network status | grep -q '^${libera.name} '; then
        as network create -addr ${libera.addr} -name ${libera.name} -nick ${libera.nick}
      fi
      as sasl set-plain -network ${libera.name} ${libera.saslUser} "$sasl"

      # Channels joined from a client are saved by soju too; these are the ones
      # that must always be there. "channel status" lines start with the name.
      ${lib.concatMapStrings (c: ''
        as channel status -network ${libera.name} | grep -qF -- ${lib.escapeShellArg "${c} "} \
          || as channel create ${lib.escapeShellArg "${c}/${libera.name}"}
      '') libera.channels}
    '';
  };

  sops.secrets = {
    soju-password.restartUnits = [ "soju-setup.service" ];
    libera-sasl.restartUnits = [ "soju-setup.service" ];
  };

  # Rate limit like the old "ufw limit": refuse a source IP's 6th new connection
  # within 30 seconds. extraCommands runs before the final refuse rule.
  networking.firewall.extraCommands = ''
    ip46tables -A nixos-fw -p tcp --dport ${toString port} -m conntrack --ctstate NEW \
      -m recent --name irc --set
    ip46tables -A nixos-fw -p tcp --dport ${toString port} -m conntrack --ctstate NEW \
      -m recent --name irc --update --seconds 30 --hitcount 6 -j nixos-fw-refuse
    ip46tables -A nixos-fw -p tcp --dport ${toString port} -j nixos-fw-accept
  '';
}
