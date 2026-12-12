{ lib, ... }:
let
  # Wi-Fi passwords for the declared profiles, outside the store and outside
  # git: one VAR=value per line, owned by root, mode 600. The profiles below
  # (and the phone's in tetherfusenet.nix) refer to them as $VAR.
  #   HOME_PSK=...
  #   HOTSPOT_PSK=...
  #   TETHER_WIFI_PSK=...
  # A profile whose variable is missing gets an empty password and fails to
  # load; the other profiles are not affected.
  secretsFile = "/etc/nixos/secrets/networkmanager.env";

  wpaPsk = { id, uuid, ssid, pskVar }: {
    connection = { inherit id uuid; type = "wifi"; };
    wifi = { inherit ssid; mode = "infrastructure"; };
    wifi-security = {
      key-mgmt = "wpa-psk";
      auth-alg = "open";
      psk = "$" + pskVar;
    };
    ipv4.method = "auto";
    ipv6.method = "auto";
  };
in {
  # Not declared: eduroam (made by the SecureW2 enrollment, then eduroam-iwd;
  # see eduroam.nix), and networks joined once from the applet.
  networking.networkmanager.ensureProfiles.profiles = {
    Home = wpaPsk {
      id = "Home";
      uuid = "8844a254-7dca-43eb-811d-8bd89503cb80";   # same as the old /etc profile
      ssid = "Home";
      pskVar = "HOME_PSK";
    };
    hotspot_nomap = wpaPsk {
      id = "hotspot_nomap";
      uuid = "060cd9bc-2cbe-4174-901c-cd7bed35c7cb";   # same as the old /etc profile
      ssid = "hotspot_nomap";
      pskVar = "HOTSPOT_PSK";
    };
  };

  # The module passes environmentFiles to systemd as-is, so a missing file
  # fails the whole unit, and with it every declared profile (Ethernet, Tether,
  # ...). The "-" prefix makes the file optional.
  systemd.services.NetworkManager-ensure-profiles.serviceConfig.EnvironmentFile =
    lib.mkForce "-${secretsFile}";
}
