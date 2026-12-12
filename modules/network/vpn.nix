{ pkgs, ... }: {
  # VPN: Cisco AnyConnect and compatible servers (Plasma's network applet gets
  # an "OpenConnect" option when adding a VPN connection)
  networking.networkmanager.plugins = [ pkgs.networkmanager-openconnect ];

  # The VPN profile's "CSD trojan binary" field defaults to
  # /usr/libexec/openconnect/csd-post.sh, which NixOS doesn't have. The scripts
  # live in the store at a path that changes with every openconnect update, so
  # this symlink gives a stable one.
  # csd-post.sh pulls the hostscan token out of the server's XML with
  # xmlstarlet. Without it the token is empty, the login that follows has no
  # "auth" node in the reply, and it only works on a retry.
  environment.systemPackages = [ pkgs.xmlstarlet ];

  systemd.tmpfiles.rules = [
    "d /usr/libexec 0755 root root -"
    "L+ /usr/libexec/openconnect - - - - ${pkgs.openconnect}/libexec/openconnect"
  ];

  # UNC's AnyConnect VPN. The login (username, password, Duo) is asked for on
  # every connect, so the profile holds no secrets. No DNS over TLS on it:
  # campus names are only known to the VPN's own DNS (see dns.nix).
  networking.networkmanager.ensureProfiles.profiles."UNC VPN" = {
    connection = {
      id = "UNC VPN";
      uuid = "733692e7-3e95-45a1-b8df-fc0cc552eaa6";   # same as the old /etc profile
      type = "vpn";
      autoconnect = false;
      dns-over-tls = 0;
    };
    vpn = {
      service-type = "org.freedesktop.NetworkManager.openconnect";
      protocol = "anyconnect";
      gateway = "vpn.unc.edu";
      useragent = "AnyConnect Linux_64 5.19.113";
      enable_csd_trojan = "yes";
      csd_wrapper = "/usr/libexec/openconnect/csd-post.sh";
      prevent_invalid_cert = "no";
      pem_passphrase_fsid = "no";
      stoken_source = "disabled";
      # 2 = "not saved": NetworkManager asks for these at connect time
      cookie-flags = 2;
      gateway-flags = 2;
      gwcert-flags = 2;
      stoken_string-flags = 0;
    };
    ipv4.method = "auto";
    ipv6.method = "auto";
  };
}
