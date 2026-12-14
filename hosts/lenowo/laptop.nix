# Hand-written facts about this laptop (Legion 7 16IAX10).
{ pkgs, ... }: {
  # NVIDIA RTX 50-series with PRIME offload (modules/workstation/system/nvidia.nix).
  # The two USB-C ports are wired to different GPUs:
  #   - Thunderbolt 4 port -> Intel iGPU (card1). Plug external monitors/docks here.
  #   - Plain USB-C port   -> NVIDIA dGPU (card0). Monitors here keep the dGPU awake.
  # If monitors move off the NVIDIA port, KWin may leave its outputs enabled,
  # which keeps the dGPU awake until the next login.
  workstation.nvidia = {
    enable = true;
    intelBusId = "PCI:0:2:0";    # 0000:00:02.0
    nvidiaBusId = "PCI:2:0:0";   # 0000:02:00.0
  };

  hardware.graphics.enable = true;
  # VA-API hardware video decode on the Intel iGPU (Firefox, mpv)
  hardware.graphics.extraPackages = [ pkgs.intel-media-driver ];
  environment.sessionVariables.LIBVA_DRIVER_NAME = "iHD";

  # Thunderbolt/USB4: approve new devices (docks, drives) from Plasma
  services.hardware.bolt.enable = true;

  # Firmware updates from LVFS (fwupdmgr, or Discover's "Firmware" page).
  # Plasma turns it on by default; stated here so it doesn't depend on that.
  services.fwupd.enable = true;

  # Lenovo conservation mode: stop charging at about 80%
  systemd.tmpfiles.rules = [
    "w /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode - - - - 1"
  ];
}
