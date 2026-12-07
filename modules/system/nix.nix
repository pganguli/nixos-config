{ inputs, pkgs, ... }: {
  # "nix develop esp-dev#esp32s3-idf" uses the version locked in flake.lock
  nix.registry.esp-dev.flake = inputs.nixpkgs-esp-dev;

  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    trusted-users = [ "root" "@wheel" ];
    auto-optimise-store = true;
  };

  # nh: "nh os switch" rebuilds this flake (no flags needed), with a build tree and a diff.
  # It also does the weekly garbage collection (it replaces nix.gc).
  programs.nh = {
    enable = true;
    flake = "/home/pganguli/.config/nixos";
    clean = {
      enable = true;
      dates = "weekly";
      extraArgs = "--keep-since 14d";
    };
  };

  nixpkgs.config.allowUnfree = true;
  nixpkgs.config.segger-jlink.acceptLicense = true;   # needed by nrfutil (accepts SEGGER's license terms)
  # SEGGER's J-Link tools bundle Qt 4 (end of life), which nixpkgs marks as insecure. Only the
  # GUI tools use it (JLinkConfig, J-Flash...), not JLinkExe or the GDB server. The name has
  # the version in it: when segger-jlink updates, the build fails with the new name; change it here.
  # All insecure permits must be in this one list: nixpkgs.config does not
  # combine lists from several modules (one definition replaces the other).
  nixpkgs.config.permittedInsecurePackages = [
    "segger-jlink-qt4-970"
    # Zotero 10.0.9 runs on Firefox ESR 140, which reached end of life on
    # 2026-10-13 (no more security fixes), so nixpkgs 26.11 marks it insecure.
    # Allowed until nixpkgs ships a Zotero on a supported Firefox; then remove
    # this line (modules/desktop/gui.nix installs Zotero).
    "firefox-esr-140-bin-unwrapped-140.17.0esr"
  ];

  # SEGGER's J-Link tarball is downloaded with a POST (curl --data, to accept the
  # license), and nixpkgs' fetchurl always adds --continue-at. curl 8.23 (nixpkgs
  # 26.11) refuses that combination: "curl: (43) HTTP upload cannot be resumed".
  # This fetches it the same way minus the resume flag. Same file name and hash,
  # so it's the same store path. nrfutil uses the separate -headless build.
  # Remove when nixpkgs fixes it (build without this; the download should work).
  # Bug: https://github.com/NixOS/nixpkgs/issues/580434
  # Fix (adds a "resumable" flag to fetchurl, open as of 2026-12-07; it also has
  # to reach nixos-26.11): https://github.com/NixOS/nixpkgs/pull/589505
  nixpkgs.overlays = [
    (final: prev:
      let
        fetchNoResume = { url, hash, curlOpts ? "", ... }:
          final.runCommand (baseNameOf url) {
            nativeBuildInputs = [ final.curl ];
            outputHash = hash;
            outputHashMode = "flat";
            SSL_CERT_FILE = "${final.cacert}/etc/ssl/certs/ca-bundle.crt";
            inherit url curlOpts;
          } ''curl -L --fail $curlOpts -o "$out" "$url"'';
      in {
        segger-jlink = prev.segger-jlink.override { fetchurl = fetchNoResume; };
        segger-jlink-headless = prev.segger-jlink-headless.override { fetchurl = fetchNoResume; };
      })
  ];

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
  # After enrollment, run "sudo eduroam-iwd" (modules/system/eduroam.nix): iwd,
  # the Wi-Fi backend (hosts/lenowo), can't read the .p12 that the script leaves in
  # the NetworkManager profile, and the command converts it. Do the same after
  # each renewal. Check with: journalctl -u iwd -b  (look for "eapSuccess";
  # "Error loading client private key" means a bad key file or password).
  services.envfs.enable = true;
}
