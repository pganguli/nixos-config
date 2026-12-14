# NVIDIA GPU with PRIME offload: the Intel iGPU draws the desktop, and the
# NVIDIA GPU turns off when no program uses it. Off by default; a host turns it
# on in hosts/<name>/ with its bus IDs (lspci: 00:02.0 -> "PCI:0:2:0").
# Also installs the CUDA tools (nvcc, cudart, headers).
{ config, lib, pkgs, ... }:
let
  cfg = config.workstation.nvidia;
  cudaRoot = pkgs.symlinkJoin {
    name = "cuda-nvcc-cudart";
    paths = with pkgs.cudaPackages; [
      cuda_nvcc
      (lib.getDev cuda_cudart)
      (lib.getLib cuda_cudart)
      (lib.getStatic cuda_cudart)
    ];
  };
in {
  options.workstation.nvidia = {
    enable = lib.mkEnableOption "an NVIDIA GPU with PRIME offload, and CUDA";
    intelBusId = lib.mkOption { type = lib.types.str; example = "PCI:0:2:0"; };
    nvidiaBusId = lib.mkOption { type = lib.types.str; example = "PCI:2:0:0"; };
  };

  config = lib.mkIf cfg.enable {
    # Hide the NVIDIA Vulkan ICD so Vulkan apps never wake the dGPU (CUDA is unaffected)
    environment.sessionVariables.VK_LOADER_DRIVERS_DISABLE = "nvidia_icd*";
    services.xserver.videoDrivers = [ "nvidia" ];
    hardware.nvidia = {
      open = true;                        # required for RTX 50-series; fine from RTX 20-series on
      modesetting.enable = true;
      powerManagement.enable = true;      # saves GPU memory on sleep/hibernate
      powerManagement.finegrained = true; # turns the GPU off when idle
      videoAcceleration = false;          # no NVDEC VA-API driver: video decode stays on Intel
      prime = {
        offload.enable = true;
        offload.enableOffloadCmd = true;  # adds the "nvidia-offload" command
        inherit (cfg) intelBusId nvidiaBusId;
      };
    };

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

    # CUDA: nvcc, cudart and headers only (the full cudatoolkit is several GB).
    # Prebuilt PyTorch wheels bring their own CUDA libraries. For a build that
    # needs more (cublas, cudnn...), add just that cudaPackages.* package.
    # The driver (libcuda) comes from hardware.nvidia above.
    environment.systemPackages = [ cudaRoot ];
    # Build systems (CMake, PyTorch, etc.) look for the toolkit here
    environment.variables.CUDA_PATH = "${cudaRoot}";
  };
}
