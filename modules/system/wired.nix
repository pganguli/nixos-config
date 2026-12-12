{ ... }:
let
  # USB network gadgets presented by Raspberry Pis (and other Linux boards):
  #   2e8a:0013  "Raspberry Pi USB Gadget" (rpi-usb-gadget's g_ether options)
  #   0525:a4a2  stock g_ether
  # udev renames them to a fixed name so the "rpi-usb" profile can match them;
  # the default name encodes the USB port and the MAC changes on every boot.
  gadgetIface = "usbpi";
in
{
  # ---------- Wired NetworkManager profiles ----------
  # Which profile a wired interface gets is decided by its driver/name:
  #   phone USB tether (cdc_ncm, rndis_host)  -> "Tether"   (tetherfusenet.nix)
  #   Raspberry Pi USB gadget (usbpi)         -> "rpi-usb"  (below)
  #   anything else                           -> "Ethernet" (below)
  # (The dock port enp6s0u1u4u3 still goes to "xu4-share" by interface name and
  # its higher priority, see hosts/lenowo/default.nix.)
  #
  # These profiles are written to /run/NetworkManager/system-connections on
  # every boot and switch; edits made in Plasma/nmcli don't survive.

  services.udev.extraRules = ''
    SUBSYSTEM=="net", ACTION=="add", ATTRS{idVendor}=="2e8a", ATTRS{idProduct}=="0013", NAME="${gadgetIface}"
    SUBSYSTEM=="net", ACTION=="add", ATTRS{idVendor}=="0525", ATTRS{idProduct}=="a4a2", NAME="${gadgetIface}"
  '';

  networking.networkmanager.ensureProfiles.profiles = {
    # Plain Ethernet: DHCP, default route. Not for phones or Pi gadgets.
    Ethernet = {
      connection = {
        id = "Ethernet";
        uuid = "467c424f-a883-3c9c-95a7-c831ff70d189";   # same as the old /etc profile
        type = "ethernet";
        autoconnect-priority = -100;
      };
      match = {
        # keyfile lists are ;-separated; "!x" = must not be x
        driver = "!cdc_ncm;!rndis_host;";
        interface-name = "!${gadgetIface};";
      };
      ethernet = { };
      ipv4.method = "auto";
      ipv6.method = "auto";
    };

    # Raspberry Pi on USB. The Pi side has a static 10.55.0.2/24 (gateway
    # 10.55.0.1, DNS 1.1.1.1); "shared" also runs DHCP for a Pi that wants it,
    # and NATs the Pi out through whatever this laptop is using. Never the
    # laptop's default route. ssh rpi@10.55.0.2
    # Through the phone tunnel, TCP and plain UDP DNS get out, but not ping
    # (SOCKS5 has no ICMP). 10.55.0.1 (dnsmasq -> resolved -> DNS over TLS)
    # also works as the Pi's DNS server.
    rpi-usb = {
      connection = {
        id = "rpi-usb";
        uuid = "0b6f7a3e-5c1d-4e8f-9a2b-7d3c1e5f9a01";
        type = "ethernet";
        interface-name = gadgetIface;
      };
      ethernet = { };
      ipv4 = {
        method = "shared";
        address1 = "10.55.0.1/24";
      };
      ipv6.method = "link-local";
    };
  };

  # Lets the Pi's DHCP and DNS requests through to NM's dnsmasq
  networking.firewall.trustedInterfaces = [ gadgetIface ];
}
