{ lib, pkgs, ... }: {
  # Plasma and login screen
  services.xserver.enable = true;
  services.displayManager.sddm.enable = true;
  services.desktopManager.plasma6.enable = true;
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  # Remove default apps that I do not use
  services.xserver.excludePackages = [ pkgs.xterm ];
  environment.plasma6.excludePackages = with pkgs.kdePackages; [
    elisa
    okular
    gwenview
    kate
    ktexteditor
    khelpcenter
    krdp
    qrca
    plasma-keyboard
    konsole
  ];
  # Plasma turns on KDE PIM (KMail, Kontact, Merkuro and Akonadi); Thunderbird
  # is the mail client here.
  programs.kde-pim.enable = false;

  # ksystemstats' GPU plugin runs "nvidia-smi dmon" forever, which keeps the
  # NVIDIA GPU out of runtime suspend (~5-10 W). Remove the plugin; the
  # System Monitor then has no NVIDIA/GPU sensors.
  nixpkgs.overlays = [
    (_final: prev: {
      kdePackages = prev.kdePackages.overrideScope (_kfinal: kprev: {
        ksystemstats = kprev.ksystemstats.overrideAttrs (old: {
          postInstall = (old.postInstall or "") + ''
            rm $out/lib/qt-6/plugins/ksystemstats/ksystemstats_plugin_gpu.so
          '';
        });
      });
    })
  ];

  # Turn off the DrKonqi crash handler and its notifications (the IBus Wayland
  # panel crashes often, and KWin restarts it). DrKonqi is a required Plasma
  # package, so mask its units instead. systemd-coredump still records crashes
  # ("coredumpctl list").
  systemd.units."drkonqi-coredump-processor@.service".enable = lib.mkForce false;
  systemd.user.units = {
    "drkonqi-coredump-launcher.socket".enable = false;
    "drkonqi-coredump-pickup.service".enable = false;
    "drkonqi-sentry-postman.path".enable = false;
    "drkonqi-sentry-postman.timer".enable = false;
    "drkonqi-sentry-postman.service".enable = false;
  };

  # Font rendering (the settings from Plasma's Fonts page, which wrote
  # ~/.config/fontconfig/fonts.conf)
  fonts.fontconfig = {
    antialias = true;
    subpixel.rgba = "vbgr";
    hinting = { enable = true; style = "slight"; };
  };

  # Printing
  services.printing.enable = true;

  # Sound
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };
}
