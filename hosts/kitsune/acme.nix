# One Let's Encrypt certificate for kitsune, used by soju (6697), Miniflux (443)
# and ntfy (8443).
# HTTP-01 with lego's own server on port 80, which only runs during renewals,
# so no web server is needed.
{ config, lib, ... }: {
  # The host's public name (hostName + me.domain), for the other kitsune modules
  options.kitsune.domain = lib.mkOption {
    type = lib.types.str;
    default = config.networking.fqdn;
    readOnly = true;
  };

  config = {
    security.acme = {
      acceptTerms = true;
      certs.${config.kitsune.domain} = {
        listenHTTP = ":80";
        # Files are owned by group "acme" (the default). soju reads them through
        # that group; Miniflux gets them as systemd credentials.
        reloadServices = [
          "soju"      # SIGHUP: re-reads the certificate, connections stay up
          "miniflux"  # no reload: restarted, which also refreshes its credentials
          "ntfy-sh"   # same as Miniflux
        ];
      };
    };

    # A failed renewal goes to ntfy (kitsune-alerts), weeks before expiry
    systemd.services."acme-${config.kitsune.domain}".onFailure = [ "notify-failure@%n.service" ];

    networking.firewall.allowedTCPPorts = [ 80 ];
  };
}
