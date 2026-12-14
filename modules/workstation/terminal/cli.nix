{ pkgs, ... }: {
  # Fish is installed, but it is not the login shell
  programs.fish.enable = true;

  programs.mtr.enable = true;

  environment.systemPackages = with pkgs; [
    # Basics
    rsync rclone calc wget htop
    openssl xdg-utils
    wl-clipboard   # Wayland clipboard (Neovim needs it)

    # Archives
    zip unzip _7zz   # _7zz is 7-Zip (7z, rar, and more)
    mount-zip archivemount   # vifm mounts zips and tarballs with these

    # Secrets (secrets/README.md)
    sops ssh-to-age
    paperkey   # paper backup of the GPG key ("nix run .#keys -- paper")

    # Search and files
    ripgrep fd tree fclones   # fzf comes from Home Manager

    # Media and documents
    ffmpeg-full imagemagick oxipng jpegoptim tesseract img2pdf
    poppler-utils   # pdfseparate, pdfunite, pdftotext, ...
    pandoc yt-dlp

    # Hardware, network and binaries
    pciutils nmap upx tun2proxy bind tcpdump
    netcat-openbsd   # nc: nc -zv host port
    tcping-rs   # tcping: ping over TCP (works through the SOCKS5 tunnel; ICMP does not)
    iw   # nl80211 tool: link info, monitor interfaces, power save
    ntfs3g   # NTFS tools: ntfsfix, ntfslabel, mkfs.ntfs, ...
    tbtools  # Thunderbolt/USB4 debugging tools: tblist, tbauth, tbadapters, ...
    e2fsprogs   # chattr, lsattr (file flags such as immutable)
  ];
}
