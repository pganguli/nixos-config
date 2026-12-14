# Workstation modules: desktop, development and laptop networking. Every
# workstation (lenowo, ...) gets these and ../common from the workstation
# function in flake.nix; hosts/<name>/ adds only its own hardware facts.
{ ... }: {
  imports = [
    # Base system
    ./system/nix.nix
    ./system/boot.nix      # systemd-boot, kernel, SysRq
    ./system/nvidia.nix    # NVIDIA + CUDA: off unless the host turns it on
    ./system/ssh-hosts.nix # my SSH host lists, from secrets (linked by home/ssh.nix)
    ./system/compat.nix    # nix-ld and envfs: running non-NixOS binaries and scripts
    ./system/users.nix     # groups (the user itself is in ../common)
    ./system/locale.nix
    ./system/security.nix
    ./system/storage.nix
    ./system/swap.nix
    ./system/power.nix
    ./system/home.nix      # Home Manager (the user config is in ../../home)

    # Network
    ./network/networkmanager.nix   # NetworkManager + iwd, Wi-Fi regulatory domain
    ./network/dns.nix              # DNS over TLS (systemd-resolved)
    ./network/wifi.nix             # Wi-Fi profiles (passwords in a root-only file)
    ./network/wired.nix            # Ethernet, Raspberry Pi USB and dock (XU4) profiles
    ./network/eduroam.nix          # iwd + eduroam: the eduroam-iwd command
    ./network/tetherfusenet.nix    # phone tethering: tun2proxy to TetherFuseNet's SOCKS5
    ./network/vpn.nix              # UNC AnyConnect VPN (OpenConnect)
    ./network/tailscale.nix

    # Desktop
    ./desktop/desktop.nix
    ./desktop/gui.nix

    # Terminal
    ./terminal/cli.nix

    # Development
    ./dev/languages.nix    # compilers, language servers, Arduino, Nordic
    ./dev/android.nix      # Android SDK, NDK, emulator, Gradle, Kotlin
    ./dev/matlab.nix
    ./dev/msp430.nix
    ./dev/lab-instruments.nix
    ./dev/ham.nix          # CHIRP, Direwolf, AIOC udev rules
  ];
}
