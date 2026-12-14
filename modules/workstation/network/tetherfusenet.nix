{ pkgs, lib, ... }:
let
  # ---------- Phone tethering through TetherFuseNet ----------
  # TetherFuseNet on the phone offers a SOCKS5 proxy (port 8228) but does not
  # route raw IP. So when the laptop joins the phone, all traffic goes
  #   tun2proxy (tun0) -> phone SOCKS5 -> cellular
  #
  #   Wi-Fi Direct  NM profile "DIRECT-TF-NET_nomap"  phone = 192.168.49.1
  #   USB tether    NM profile "Tether"               phone = DHCP gateway (changes)
  #
  # A NetworkManager dispatcher script starts tun2proxy@<phone-ip>.service when
  # one of those profiles comes up and stops it when it goes down. Every other
  # network (eduroam, home Wi-Fi, ...) is left alone.
  #
  # "Tether" is defined below and only matches the phone's USB tethering drivers
  # (cdc_ncm, older Androids rndis_host), so other USB network devices, like a
  # Raspberry Pi gadget, don't start the tunnel (see wired.nix). Both profiles
  # are declared at the bottom; the Wi-Fi Direct password is in
  # secrets/workstation.yaml (see wifi.nix).
  #
  # Check it with:
  #   systemctl list-units 'tun2proxy@*'
  #   journalctl -b -t tun2proxy-dispatch    # what the dispatcher did
  #   journalctl -f -u 'tun2proxy@*'         # the tunnel itself
  # (not both flags in one journalctl: -t and -u together match nothing)
  socksPort = 8228;

  # NetworkManager profile names (nmcli -t -f NAME con show)
  wifiConn = "DIRECT-TF-NET_nomap";
  usbConn = "Tether";
  wifiPhoneFallback = "192.168.49.1";   # Android's Wi-Fi Direct group-owner address

  # Once tun2proxy has made tun0: no IPv6 on it (stops IPv6-ICMP log noise), and
  # IPv4 forwarding on, so replies to NATed devices behind NM "shared" profiles
  # (the Pi on usbpi, see wired.nix) get forwarded back to them. NM turns
  # forwarding on only for interfaces it manages, and tun0 isn't one.
  tun0NoIpv6 = pkgs.writeShellScript "tun0-setup" ''
    for _ in $(seq 20); do
      if [ -e /proc/sys/net/ipv6/conf/tun0 ]; then
        ${pkgs.procps}/bin/sysctl -qw net.ipv6.conf.tun0.disable_ipv6=1
        ${pkgs.procps}/bin/sysctl -qw net.ipv4.conf.tun0.forwarding=1
        exit 0
      fi
      sleep 0.5
    done
  '';

  # --setup always mounts its own resolv.conf naming the tunnel gateway
  # (10.0.0.1) over the file /etc/resolv.conf points to. Undo that so apps
  # that read resolv.conf use resolved's stub (127.0.0.53) like everything
  # else. tun2proxy mounts it shortly after starting, so wait for it.
  resolvConfRestore = pkgs.writeShellScript "tun2proxy-resolv-restore" ''
    target="$(${pkgs.coreutils}/bin/readlink -f /etc/resolv.conf)"
    for _ in $(seq 20); do
      if ${pkgs.util-linux}/bin/findmnt -rn --mountpoint "$target" >/dev/null; then
        ${pkgs.util-linux}/bin/umount "$target"
        exit 0
      fi
      sleep 0.5
    done
  '';

  # On exit tun2proxy unmounts its resolv.conf and fails (EINVAL) if the mount
  # is gone, which marks the unit failed. Give it a mount to remove: the file
  # bound onto itself, so removing it changes nothing.
  resolvConfRemount = pkgs.writeShellScript "tun2proxy-resolv-remount" ''
    target="$(${pkgs.coreutils}/bin/readlink -f /etc/resolv.conf)"
    ${pkgs.util-linux}/bin/findmnt -rn --mountpoint "$target" >/dev/null \
      || ${pkgs.util-linux}/bin/mount --bind "$target" "$target"
  '';

  dispatch = pkgs.writeShellScript "tun2proxy-dispatch" ''
    export PATH=${lib.makeBinPath (with pkgs; [ coreutils iproute2 iw procps systemd util-linux ])}

    IFACE="$1"
    ACTION="$2"
    STATE_DIR=/run/tun2proxy-dispatch

    log() { logger -t tun2proxy-dispatch "$*"; }

    case "$CONNECTION_ID" in
      "${wifiConn}") KIND=wifi; FALLBACK="${wifiPhoneFallback}" ;;
      "${usbConn}")  KIND=usb;  FALLBACK="" ;;
      *) exit 0 ;;   # not a phone connection
    esac

    STATE_FILE="$STATE_DIR/$CONNECTION_UUID"

    # Phone address: DHCP gateway (first one), else NM's gateway, else the fallback
    PHONE="''${DHCP4_ROUTERS%% *}"
    [ -n "$PHONE" ] || PHONE="$IP4_GATEWAY"
    [ -n "$PHONE" ] || PHONE="$FALLBACK"

    # On top of the profile settings: no default route or IPv6 via the phone link
    harden() {
      for _ in 1 2 3 4 5; do
        ip -4 route del default dev "$IFACE" 2>/dev/null || break
      done
      sysctl -qw "net.ipv6.conf.$IFACE.disable_ipv6=1" 2>/dev/null || true
      if [ "$KIND" = wifi ]; then
        iw dev "$IFACE" set power_save off 2>/dev/null || true
      fi
    }

    case "$ACTION" in
      up|dhcp4-change)
        harden
        # NetworkManager runs this twice when the USB tether comes up, and the
        # first run has no phone address yet; the second one has it and starts
        # the tunnel. So no address is normal here: skip without logging.
        [ -n "$PHONE" ] || exit 0
        # NM reports 0.0.0.0 when a profile has no real gateway; that isn't a
        # phone, so leave whatever tunnel is running alone
        [ "$PHONE" != 0.0.0.0 ] || exit 0
        UNIT="tun2proxy@$PHONE.service"
        if ! systemctl is-active --quiet "$UNIT"; then
          # One tunnel at a time (both would want tun0): the newest connection wins
          systemctl stop 'tun2proxy@*.service'
          systemctl start --no-block "$UNIT"
          log "$CONNECTION_ID up on $IFACE: started $UNIT"
        fi
        mkdir -p "$STATE_DIR"
        echo "$UNIT" > "$STATE_FILE"
        ;;
      down)
        if [ -f "$STATE_FILE" ]; then
          UNIT="$(cat "$STATE_FILE")"
          systemctl stop --no-block "$UNIT"
          rm -f "$STATE_FILE"
          log "$CONNECTION_ID down on $IFACE: stopped $UNIT"
        fi
        ;;
    esac
  '';
in
{
  # Template unit, tun2proxy@<phone-ip>.service. Nothing wants it, so it never
  # starts at boot; only the dispatcher starts it. By hand:
  #   sudo systemctl start tun2proxy@<phone-ip>
  systemd.services."tun2proxy@" = {
    description = "tun2proxy via TetherFuseNet SOCKS5 at %i";
    unitConfig = {
      StartLimitIntervalSec = 60;
      StartLimitBurst = 10;
    };
    serviceConfig = {
      # DNS stays with systemd-resolved (DNS over TLS, see dns.nix), whose
      # encrypted lookups go through the tunnel like any other TCP. "direct"
      # passes DNS packets through untouched (no fake 198.18.x.x addresses).
      # resolvConfRestore undoes --setup's resolv.conf (see above).
      # --dns-addr is where DNS sent to the tunnel gateway is forwarded;
      # 127.0.0.53 there means the phone's own loopback, so any stray plain
      # DNS sent to 10.0.0.1 fails instead of leaving unencrypted.
      ExecStart = "${pkgs.tun2proxy}/bin/tun2proxy-bin --setup"
        + " --proxy socks5://%i:${toString socksPort}"
        + " --dns direct"
        + " --dns-addr 127.0.0.53"
        + " --bypass %i/32";
      ExecStartPost = [ "-${tun0NoIpv6}" "-${resolvConfRestore}" ];
      # Runs before KillSignal is sent
      ExecStop = "-${resolvConfRemount}";
      KillSignal = "SIGINT";     # like Ctrl-C: tun2proxy removes its routes
      TimeoutStopSec = 10;
      Restart = "on-failure";    # the phone's proxy may not be up yet at link-up
      RestartSec = 3;
    };
  };

  networking.networkmanager.dispatcherScripts = [
    { type = "basic"; source = dispatch; }
  ];

  # Phone USB tether: DHCP from the phone, but no default route, IPv6 or DNS
  # server from it (traffic and DNS-over-TLS go via tun0 instead), like the
  # Wi-Fi Direct profile
  networking.networkmanager.ensureProfiles.profiles.${usbConn} = {
    connection = {
      id = usbConn;
      uuid = "6392cd04-cab8-3161-ba49-5875cf1db3b4";   # same as the old /etc profile
      type = "ethernet";
    };
    match.driver = "cdc_ncm;rndis_host;";   # keyfile lists are ;-separated
    ethernet = { };
    ipv4 = {
      method = "auto";
      never-default = true;
      ignore-auto-dns = true;
    };
    ipv6.method = "disabled";
  };

  # Phone over Wi-Fi Direct: same idea, no default route or IPv6 through the
  # phone. Power save off ("2"); the dispatcher's harden() also turns it off,
  # since NM ignores this setting with the iwd backend.
  networking.networkmanager.ensureProfiles.profiles.${wifiConn} = {
    connection = {
      id = wifiConn;
      uuid = "1f8122df-9624-45b3-be5f-35dd7f9657bd";   # same as the old /etc profile
      type = "wifi";
    };
    wifi = {
      ssid = wifiConn;
      mode = "infrastructure";
      powersave = 2;
    };
    wifi-security = {
      key-mgmt = "wpa-psk";
      psk = "$DIRECT_TF_NET_PSK";   # from secrets/workstation.yaml (wifi.nix)
    };
    ipv4 = {
      method = "auto";
      never-default = true;
    };
    ipv6.method = "disabled";
  };
}
