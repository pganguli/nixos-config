# Running programs that were not built for NixOS: prebuilt binaries (nix-ld)
# and scripts that expect /bin, /usr/bin (envfs).
{ pkgs, ... }: {
  # Lets downloaded binaries run (uv Python, Zed extensions and language servers)
  programs.nix-ld.enable = true;
  # Libraries for prebuilt Qt/PySide6 wheels, such as the Joulescope UI
  # (pipx install --python $(uv python find --managed-python) joulescope_ui;
  # the interpreter must be uv's, since Nix's Python does not go through nix-ld).
  # These add to nix-ld's defaults (zlib, zstd, bzip2, systemd, ...).
  programs.nix-ld.libraries = with pkgs; [
    libGL libxkbcommon fontconfig freetype dbus glib wayland
    libx11 libxcb libxcb-cursor libxcb-image libxcb-keysyms libxcb-render-util libxcb-wm
    expat brotli krb5 nss nspr alsa-lib libpulseaudio pcsclite libdrm libgbm
    libxext libxfixes libxrandr libxtst libxkbfile libxdamage libxcomposite libxcb-util
    libsm libice libxrender libxcursor
  ];

  # Lets scripts find programs at fixed paths such as /usr/bin/openssl or /bin/bash.
  # /usr/bin and /bin show the programs in the PATH of the program that looks.
  #
  # Needed by the UNC eduroam enrollment script (SecureW2 JoinNow .run file):
  # it looks for python (with dbus), openssl, xdg-open and wpa_supplicant only
  # in /bin, /usr/bin and /usr/sbin. Run it as your user: sh SecureW2_JoinNow.run
  #
  # wpa_supplicant is no longer installed (iwd does the Wi-Fi). If the enrollment
  # script then complains that it can't find it, add pkgs.wpa_supplicant back
  # to environment.systemPackages; this was not tested.
  #
  # After enrollment, run "sudo eduroam-iwd" (modules/workstation/network/eduroam.nix).
  services.envfs.enable = true;
}
