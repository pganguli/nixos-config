{ pkgs, ... }: {
  imports = [
    ./hardware-configuration.nix
    ./disk.nix
    ./laptop.nix
    ../../modules
  ];

  # Boot
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 10;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.kernelPackages = pkgs.linuxPackages;   # LTS kernel; the NVIDIA driver supports it
  # Magic SysRq bitmask 176 = 16 (sync) + 32 (remount read-only) + 128 (reboot/power off)
  boot.kernel.sysctl."kernel.sysrq" = 176;

  # Network
  networking.hostName = "lenowo";
  networking.networkmanager = {
    enable = true;
    wifi.backend = "iwd";   # instead of wpa_supplicant
    # Wi-Fi power save stays on globally; only eduroam turns it off (dispatcher
    # script in modules/system/eduroam.nix).
    # VPN: Cisco AnyConnect and compatible servers (Plasma's network applet gets
    # an "OpenConnect" option when adding a VPN connection)
    plugins = [ pkgs.networkmanager-openconnect ];
  };

  # The Thunderbolt dock's Ethernet port (Realtek USB LAN, r8152) shares this
  # laptop's connection with the Odroid XU4: NetworkManager profile "xu4-share",
  # ipv4.method shared (10.42.0.1/24, DHCP and DNS from NM's dnsmasq, NAT).
  # Trusted so the firewall lets the XU4's DHCP and DNS requests in. The name
  # encodes the USB port path: plugging the dock into another port renames it
  # (check with `nmcli dev`).
  networking.firewall.trustedInterfaces = [ "enp6s0u1u4u3" ];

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

  # Fixed regulatory domain: otherwise cfg80211 flips between WORLD and the
  # AP's country IE, and 6 GHz association (blocked under WORLD) fails with
  # "Association request to the driver failed" + rtw89 "failed to wait RF IQK".
  hardware.wirelessRegulatoryDatabase = true;
  boot.extraModprobeConfig = "options cfg80211 ieee80211_regdom=US";

  # 6 GHz is allowed again (2026-11-30). On 2026-11-23 it was disabled with
  #   networking.wireless.iwd.settings.Rank.BandModifier6GHz = 0.0;
  # because iwd kept roaming from the 5 GHz BSS to the same AP's 6 GHz one (it
  # ranks higher), where rx fell to 6 Mbit/s and pings got no replies for ~7 s
  # (5 s on 6 GHz, then ~3 s disconnected), then back to 5 GHz, over and over.
  # But on 2026-11-30, with 6 GHz off, eduroam's only 5 GHz BSS in range
  # (68:28:cf:c0:64:d2, ch 161, -84 dBm) answered ARP/DHCP but routed nothing
  # past the gateway, while a phone on that AP's 6 GHz BSS (68:28:cf:c0:64:f0,
  # 6455 MHz) had working internet. Allowing 6 GHz did not fix that (iwd then
  # chose a 2.4 GHz BSS with the same symptom; the block was per-device on
  # UNC's side), but there's no longer a reason to keep the band off. If the
  # 6 GHz flapping comes back, restore the line above.

  # Do not change
  system.stateVersion = "26.05";
}
