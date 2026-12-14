{ pkgs, ... }:
let
  # The eduroam-iwd command (pkgs/eduroam-iwd) converts the profile that UNC's
  # SecureW2 enrollment leaves in NetworkManager into one iwd can use. Run it
  # after each enrollment and renewal:
  #   sh SecureW2_JoinNow.run    # as your user
  #   sudo eduroam-iwd
  # The enrollment script needs services.envfs (modules/workstation/system/compat.nix).
  # Check with: journalctl -u iwd -b  (look for "eapSuccess"; "Error loading
  # client private key" means a bad key file or password).

  # No Wi-Fi power save while on eduroam. With it on (2026-11-30), rtw89
  # received on one chain at a time (station dump showed the other at -110 dBm,
  # and which chain swapped between bands), and the link stalled or roamed away
  # until a reconnect. Only on eduroam, to spare battery elsewhere.
  # The profile setting (802-11-wireless.powersave 2) does nothing here: NM
  # applies it only with the wpa_supplicant backend, not with iwd. So this
  # dispatcher script sets it on the interface. It matches the SSID, not the
  # profile name, which changes with each enrollment.
  # Check with: iw dev wlp130s0 get power_save
  # It runs when NM brings the connection up, not on iwd's roams between APs.
  powersaveOff = pkgs.writeShellScript "eduroam-powersave-off" ''
    case "$2" in up|dhcp4-change) ;; *) exit 0 ;; esac
    ${pkgs.iw}/bin/iw dev "$1" link 2>/dev/null | ${pkgs.gnugrep}/bin/grep -qx $'\tSSID: eduroam' || exit 0
    ${pkgs.iw}/bin/iw dev "$1" set power_save off \
      && ${pkgs.util-linux}/bin/logger -t eduroam-powersave "power save off on $1"
  '';
in {
  environment.systemPackages = [ pkgs.eduroam-iwd ];

  networking.networkmanager.dispatcherScripts = [
    { type = "basic"; source = powersaveOff; }
  ];

  # iwd loads the client key through the kernel keyring, which needs the PKCS#8
  # parser. This kernel builds it as a module that nothing loads by itself;
  # without it iwd logs "Error loading client private key" for a valid key.
  boot.kernelModules = [ "pkcs8_key_parser" ];
}
