# Declared Wi-Fi networks. The passwords are in secrets/workstation.yaml (sops,
# shared by every workstation), not here.
# sops-nix writes them into an env file (template below); the profiles use them as
# $VAR. Change a password: "sops secrets/workstation.yaml", then switch.
#
# Not nm-file-secret-agent (agent-owned passwords): NetworkManager asks the
# logged-in user's agent first, which is Plasma's applet. It finds nothing in
# KWallet, cancels, and NetworkManager does not ask the next agent.
{ config, lib, ... }:
let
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

  # secrets/workstation.yaml -> env file. The phone's Wi-Fi Direct profile
  # (tetherfusenet.nix) uses DIRECT_TF_NET_PSK.
  sops.secrets = lib.genAttrs [ "wifi/home" "wifi/hotspot_nomap" "wifi/direct-tf-net_nomap" ]
    (_: { sopsFile = ../../../secrets/workstation.yaml; });
  sops.templates."networkmanager.env" = {
    content = ''
      HOME_PSK=${config.sops.placeholder."wifi/home"}
      HOTSPOT_PSK=${config.sops.placeholder."wifi/hotspot_nomap"}
      DIRECT_TF_NET_PSK=${config.sops.placeholder."wifi/direct-tf-net_nomap"}
    '';
    restartUnits = [ "NetworkManager-ensure-profiles.service" ];
  };

  # The module passes environmentFiles to systemd as-is, so a missing file
  # fails the whole unit, and with it every declared profile (Ethernet, Tether,
  # ...). The "-" prefix makes the file optional: if sops cannot decrypt
  # (wrong host key), only the Wi-Fi profiles fail.
  systemd.services.NetworkManager-ensure-profiles.serviceConfig.EnvironmentFile =
    lib.mkForce "-${config.sops.templates."networkmanager.env".path}";
}
