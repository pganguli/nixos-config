# Dolphin, file dialogs, KIO and other KDE apps: the settings made by hand in
# the old Plasma setup, now written by plasma-manager.
# (The "show in separate viewer" file types are in mime.nix, with the default apps.)
{ lib, pkgs, ... }: {
  programs.plasma.configFile = {
    dolphinrc = {
      MainWindow.MenuBar = "Disabled";
      General.ShowFullPath = true;   # full path in the location bar, not breadcrumbs only
      "KFileDialog Settings" = {
        "Places Icons Auto-resize" = false;
        "Places Icons Static Size" = 22;
      };
      PreviewSettings.Plugins = lib.concatStringsSep "," [
        "appimagethumbnail" "com.github.xournalpp.xournalpp" "audiothumbnail"
        "blenderthumbnail" "comicbookthumbnail" "cursorthumbnail" "org.gnome.Dia"
        "djvuthumbnail" "ebookthumbnail" "exrthumbnail" "directorythumbnail"
        "fontthumbnail" "imagethumbnail" "jpegthumbnail" "kraorathumbnail"
        "windowsexethumbnail" "windowsimagethumbnail" "mobithumbnail"
        "opendocumentthumbnail" "gsthumbnail" "rawthumbnail" "svgthumbnail"
        "ffmpegthumbs"
      ];
    };

    kiorc = {
      Confirmations = {
        ConfirmDelete = true;
        ConfirmEmptyTrash = true;
        ConfirmTrash = false;
      };
      "Executable scripts".behaviourOnLaunch = "alwaysAsk";
    };

    arkrc = {
      General = { LockSidebar = true; ShowSidebar = true; };
      MainWindow.StatusBar = "Disabled";
    };

    kaccessrc.Bell = { SystemBell = false; VisibleBell = true; };

    kwalletrc.Wallet."First Use" = false;

    # No Baloo file indexing. Baloo itself cannot be removed: nixpkgs' plasma6
    # module lists it as required, and Dolphin, KRunner and plasma-workspace
    # link against it. With this off, baloo_file does not start at login.
    baloofilerc."Basic Settings"."Indexing-Enabled" = false;

    discoverrc.Software.UseOfflineUpdates = true;

    # "Right-click > Compress / Extract / ..." entries
    kservicemenurc.Show = {
      compressfileitemaction = true;
      extractfileitemaction = true;
      forgetfileitemaction = true;
      hidefileitemaction = false;
      installFont = true;
      kactivitymanagerd_fileitem_linking_plugin = true;
      kio-admin = true;
      makefileactions = true;
      mountisoaction = true;
      movetonewfolderitemaction = true;
      setfoldericonitemaction = true;
      tagsfileitemaction = true;
      wallpaperfileitemaction = true;
    };
  };

  # The trash settings live in a group named after a path, which plasma-manager
  # cannot write (it reads "/" as a nested group). Days = 14, at most 10 % of the disk.
  home.activation.plasmaTrash = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    k() { run ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file ktrashrc \
      --group "$HOME/.local/share/Trash" "$@"; }
    k --key Days 14
    k --key LimitReachedAction 1
    k --key Percent 10
    k --key UseSizeLimit true
    k --key UseTimeLimit true
  '';
}
