# Miniflux RSS reader at https://kitsune.prateekganguli.com, serving TLS itself
# (no nginx: one less process on a 1 GB VM).
#
# Secret (secrets/kitsune.yaml): miniflux-admin-password, for the admin user
# pgan (at least 6 characters, no ' or \). Used to create the user on first
# start; later starts leave it alone.
{ config, lib, ... }:
let
  domain = config.kitsune.domain;
  certDir = config.security.acme.certs.${domain}.directory;
  creds = "/run/credentials/miniflux.service";
in {
  services.miniflux = {
    enable = true;
    createDatabaseLocally = true;   # PostgreSQL on this VM, over its Unix socket
    adminCredentialsFile = config.sops.templates.miniflux-admin.path;
    config = {
      LISTEN_ADDR = ":443";
      BASE_URL = "https://${domain}/";
      CERT_FILE = "${creds}/fullchain.pem";
      KEY_FILE = "${creds}/key.pem";
      HTTPS = 1;                 # secure cookies, HSTS
      # Sized for 1 vCPU (a fraction of one, really) and 1 GB
      WORKER_POOL_SIZE = 2;      # feeds fetched at once (default 16)
      DATABASE_MAX_CONNS = 4;    # default 20
      DATABASE_MIN_CONNS = 1;
    };
  };

  systemd.services.miniflux = {
    wants = [ "acme-${domain}.service" ];
    after = [ "acme-${domain}.service" ];
    serviceConfig = {
      # systemd (as root) copies the certificate in for the dynamic user
      LoadCredential = [
        "fullchain.pem:${certDir}/fullchain.pem"
        "key.pem:${certDir}/key.pem"
      ];
      # Bind 443 as an unprivileged user. PrivateUsers must be off for that:
      # a capability inside a private user namespace does not count for the
      # host's network namespace.
      AmbientCapabilities = [ "CAP_NET_BIND_SERVICE" ];
      CapabilityBoundingSet = lib.mkForce [ "CAP_NET_BIND_SERVICE" ];
      PrivateUsers = lib.mkForce false;
    };
  };

  # PostgreSQL sized for one small database (defaults assume a bigger machine)
  services.postgresql.settings = {
    shared_buffers = "32MB";         # default 128MB
    max_connections = 20;            # default 100; Miniflux uses at most 4
    work_mem = "2MB";
    maintenance_work_mem = "16MB";
    effective_cache_size = "256MB";
  };

  networking.firewall.allowedTCPPorts = [ 443 ];

  sops.secrets.miniflux-admin-password = { };
  sops.templates.miniflux-admin = {
    content = ''
      ADMIN_USERNAME=pgan
      ADMIN_PASSWORD='${config.sops.placeholder.miniflux-admin-password}'
    '';
    restartUnits = [ "miniflux.service" ];
  };
}
