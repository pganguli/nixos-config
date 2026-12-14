# kitsune: Oracle Cloud VM.Standard.E2.1.Micro (1/8 OCPU, 1 GB RAM), converted from
# Ubuntu with nixos-infect. Runs what must stay online while lenowo and the phone
# are off: soju (IRC bouncer), Miniflux (RSS) and ntfy (push notifications),
# backed up nightly to OCI Object Storage.
# Never build here (1 GB runs out of memory); build on lenowo and push:
#   nix run .#kitsune-deploy        (README.md has the rest)
{ modulesPath, pkgs, me, ... }: {
  imports = [
    ./hardware-configuration.nix   # from nixos-infect: disks and bootloader
    ./networking.nix               # from nixos-infect: OCI's static network setup
    # No docs, default packages, command-not-found, udisks2, xdg data
    (modulesPath + "/profiles/minimal.nix")
    ../../modules/common            # my user, flakes
    ./acme.nix
    ./soju.nix
    ./miniflux.nix
    ./ntfy.nix
    ./backup.nix
  ];

  # Bootloader: set by nixos-infect in hardware-configuration.nix.
  # Kernel messages and a login prompt on the OCI serial console
  boot.kernelParams = [ "console=ttyS0" ];
  boot.tmp.cleanOnBoot = true;
  # Old generations in the boot menu (and their kernels on the boot partition)
  boot.loader.grub.configurationLimit = 5;

  networking.hostName = "kitsune";
  networking.domain = me.domain;

  # ---------- Memory ----------
  # zswap: pages headed for swap are compressed into a RAM pool (at most 25% of
  # RAM) first; only the coldest go on to the swap file. One swap tier, and
  # fewer writes to the network-attached boot volume.
  # lzo, not zstd: benchmarked on this VM shape with the daemons' real memory,
  # zstd packed 3.46x vs 2.78x (~7 MB more per 100 MB swapped) but took 2.3x
  # the CPU and swapped pages back in 2.3x slower; with 1/8 OCPU, CPU is scarcer.
  # (lz4 was no faster than lzo within noise, and packed 8% worse.)
  # vm.swappiness stays at 60: 10-200 made no measurable difference.
  boot.zswap = {
    enable = true;
    compressor = "lzo";
  };
  swapDevices = [ { device = "/swapfile"; size = 2048; } ];   # MiB

  # ---------- Fewer and lighter daemons ----------
  # sshd starts per connection (socket activation) instead of idling
  services.openssh.startWhenNeeded = true;
  # dbus-broker: the leaner D-Bus implementation
  services.dbus.implementation = "broker";
  # systemd-oomd: nothing here is configured for it; the kernel OOM killer
  # (with soju protected, see soju.nix) is enough
  systemd.oomd.enable = false;
  # No VGA console on OCI: no getty on tty1 (the serial console keeps its own)
  systemd.services."getty@tty1".enable = false;
  systemd.services."autovt@".enable = false;
  # The minimal profile turns logrotate off; keep it for wtmp/btmp
  services.logrotate.enable = true;
  # Cap the journal (it had grown to 271 MB on Ubuntu)
  services.journald.settings.Journal.SystemMaxUse = "100M";
  # No fail2ban: with keys only, SSH guessing cannot succeed, and fail2ban
  # cost 44 MB of RAM on the Ubuntu VM (3x ZNC there) to ban bots that come back
  # from new IPs anyway.

  # ---------- Nix ----------
  nix.settings.trusted-users = [ "root" ];   # nixos-rebuild --target-host root@ copies closures in
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };
  nix.optimise.automatic = true;
  # GC and store optimisation only get CPU and disk time nobody else wants
  nix.daemonCPUSchedPolicy = "idle";
  nix.daemonIOSchedClass = "idle";

  # ---------- Users ----------
  # root: key login only; nixos-rebuild --target-host deploys as root.
  # For the serial console, give root a password once on the VM with "passwd"
  # (users stay mutable, so it is kept across rebuilds).
  users.users.root.openssh.authorizedKeys.keys = [ me.sshKey ];
  # Everyday login (replaces Ubuntu's "ubuntu" user; the user is in
  # modules/common). No password: sudo without one.
  users.users.${me.username}.openssh.authorizedKeys.keys = [ me.sshKey ];
  security.sudo.wheelNeedsPassword = false;

  # ---------- SSH ----------
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;   # keys only
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "prohibit-password";
    };
  };

  # ---------- Firewall ----------
  # Other ports are opened next to their services: 80 (acme.nix), 443
  # (miniflux.nix), 6697 rate-limited (soju.nix), 8443 (ntfy.nix).
  # The OCI security list must also allow 22, 80, 443, 6697 and 8443.
  networking.firewall = {
    enable = true;
    allowedTCPPorts = [ 22 ];
    # A public IP gets scanned all day; don't log every refused packet
    logRefusedConnections = false;
  };

  # ---------- Tools ----------
  environment.systemPackages = with pkgs; [ vim htop tree file ];
  programs.tmux = {
    enable = true;
    extraConfig = builtins.readFile ../../home/files/tmux.conf;   # same as lenowo's
  };

  time.timeZone = "UTC";

  # Do not change. Must match the release nixos-infect installed (NIX_CHANNEL).
  system.stateVersion = "26.11";
}
