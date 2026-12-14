{ ... }: {
  networking.networkmanager = {
    enable = true;
    wifi.backend = "iwd";   # instead of wpa_supplicant
    # Wi-Fi power save stays on globally; only eduroam turns it off (dispatcher
    # script in eduroam.nix).
  };

  # Fixed regulatory domain: otherwise cfg80211 flips between WORLD and the
  # AP's country IE, and 6 GHz association (blocked under WORLD) fails with
  # "Association request to the driver failed" + rtw89 "failed to wait RF IQK".
  hardware.wirelessRegulatoryDatabase = true;
  boot.extraModprobeConfig = "options cfg80211 ieee80211_regdom=US";

  # 6 GHz is allowed. If iwd starts flapping between a 5 GHz BSS and the same
  # AP's 6 GHz one again (seen 2026-11-23: rx at 6 Mbit/s, ~7 s without
  # replies, over and over), turn the band off with
  #   networking.wireless.iwd.settings.Rank.BandModifier6GHz = 0.0;
  # (history in the git log of this file and hosts/lenowo/default.nix)
}
