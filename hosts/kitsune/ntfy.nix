# ntfy push notifications at https://kitsune.prateekganguli.com:8443 (443 is
# Miniflux's). Subscribe in the ntfy Android app: add this server, log in as
# pgan, and subscribe to kitsune-alerts and kitsune-rss.
#
# Topics:
#   kitsune-alerts   a systemd unit on kitsune failed (backup, certificate, ...)
#   kitsune-rss      Miniflux; set in Miniflux: Settings > Integrations > ntfy,
#                    URL http://127.0.0.1:2586, topic kitsune-rss, user kitsune
#
# Users are declared in an environment file that ntfy-env (below) makes at boot
# from two secrets (secrets/kitsune.yaml):
#   ntfy-pgan-password      me (phone, laptop): admin
#   ntfy-kitsune-password   kitsune's services (alerts, Miniflux): publish to kitsune-* only
{ config, lib, pkgs, ... }:
let
  domain = config.kitsune.domain;
  certDir = config.security.acme.certs.${domain}.directory;
  creds = "/run/credentials/ntfy-sh.service";
  port = 8443;
  local = "http://127.0.0.1:2586";   # for kitsune's own services
  envFile = "/run/ntfy-env/ntfy.env";
in {
  services.ntfy-sh = {
    enable = true;
    environmentFile = envFile;
    settings = {
      base-url = "https://${domain}:${toString port}";
      listen-http = "127.0.0.1:2586";
      listen-https = ":${toString port}";
      cert-file = "${creds}/fullchain.pem";
      key-file = "${creds}/key.pem";
      # Nobody gets anything without a login (see ntfy.env)
      auth-default-access = "deny-all";
      enable-login = true;     # web app at the base URL, for the laptop
      enable-signup = false;
      # Phone gets what it missed while offline, up to a day back
      cache-duration = "24h";
      # Attachments: small, and capped on this small disk
      attachment-file-size-limit = "5M";
      attachment-total-size-limit = "200M";
    };
  };

  sops.secrets = {
    ntfy-pgan-password.restartUnits = [ "ntfy-env.service" ];
    ntfy-kitsune-password.restartUnits = [ "ntfy-env.service" ];
  };

  # ntfy wants bcrypt hashes, which a sops template cannot make. This makes
  # them from the passwords at boot. ntfy-sh requires it, so restarting this
  # (when a password changes) restarts ntfy-sh too.
  systemd.services.ntfy-env = {
    description = "Make ntfy's user file from the ntfy passwords";
    before = [ "ntfy-sh.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    path = [ pkgs.ntfy-sh pkgs.gnugrep ];
    script = ''
      set -euo pipefail
      umask 077
      # bcrypt hash out of ntfy's prompt output (the $ are literal in the env file)
      hash() {
        local p; p=$(< "$1")
        printf '%s\n%s\n' "$p" "$p" | ntfy user hash 2>&1 | grep -oE '\$2[aby]\$[^ ]+'
      }
      pgan=$(hash ${config.sops.secrets.ntfy-pgan-password.path})
      kitsune=$(hash ${config.sops.secrets.ntfy-kitsune-password.path})
      mkdir -p "$(dirname ${envFile})"
      printf 'NTFY_AUTH_USERS=pgan:%s:admin,kitsune:%s:user\nNTFY_AUTH_ACCESS=kitsune:kitsune-*:wo\n' \
        "$pgan" "$kitsune" > ${envFile}.new
      mv ${envFile}.new ${envFile}
    '';
  };

  systemd.services.ntfy-sh = {
    requires = [ "ntfy-env.service" ];
    wants = [ "acme-${domain}.service" ];
    after = [ "acme-${domain}.service" "ntfy-env.service" ];
    # systemd (as root) copies the certificate in for the dynamic user
    serviceConfig.LoadCredential = [
      "fullchain.pem:${certDir}/fullchain.pem"
      "key.pem:${certDir}/key.pem"
    ];
  };

  # Failure alerts: any unit with OnFailure = [ "notify-failure@%n.service" ]
  # sends its last log lines to kitsune-alerts.
  systemd.services."notify-failure@" = {
    description = "Send a failure alert for %i to ntfy";
    after = [ "ntfy-sh.service" ];
    scriptArgs = "%i";
    serviceConfig = {
      Type = "oneshot";
      LoadCredential = [ "password:${config.sops.secrets.ntfy-kitsune-password.path}" ];
    };
    path = [ pkgs.curl config.systemd.package ];
    script = ''
      unit=$1
      # Credentials through a curl config on stdin, not the command line
      printf 'user = "kitsune:%s"\n' "$(< "$CREDENTIALS_DIRECTORY/password")" |
        curl -fsS --retry 5 --retry-connrefused -K - \
          -H "Title: kitsune: $unit failed" -H "Priority: high" -H "Tags: warning" \
          --data-binary "$(journalctl -u "$unit" -n 15 -o cat --no-pager)" \
          ${local}/kitsune-alerts
    '';
  };

  networking.firewall.allowedTCPPorts = [ port ];
}
