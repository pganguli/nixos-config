{ pkgs, lib, inputs, ... }:
let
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
  # nrfutil with a newer nrfutil-device than nixpkgs (see modules/dev/nrfutil/)
  nixpkgs.overlays = [ (final: _prev: { nrfutil = final.callPackage ./nrfutil/package.nix { }; }) ];

  programs.java.enable = true;   # also sets JAVA_HOME

  # Debug probes (ST-Link, CMSIS-DAP, J-Link...) for the logged-in user, without root
  services.udev.packages = [ pkgs.openocd pkgs.segger-jlink ];

  # rust-analyzer needs the source of the Rust standard library
  environment.variables.RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";

  # Build systems (CMake, PyTorch, etc.) look for the toolkit here
  environment.variables.CUDA_PATH = "${cudaRoot}";

  # nrf54-pwrbench's Makefile reads these (default: ../nrfx and ../cmsis)
  environment.variables.NRFX = "${inputs.nrfx}";
  environment.variables.CMSIS = "${inputs.cmsis}";

  # Zephyr builds with the Arm GNU toolchain above instead of the Zephyr SDK
  # (the SDK's prebuilt binaries are not packaged for NixOS)
  environment.variables.ZEPHYR_TOOLCHAIN_VARIANT = "gnuarmemb";
  environment.variables.GNUARMEMB_TOOLCHAIN_PATH = "${pkgs.gcc-arm-embedded}";

  environment.systemPackages = with pkgs; [
    # C and C++
    (lib.hiPrio gcc) clang   # gcc owns the "cc" command
    lld llvm                 # lld, llvm-objcopy, llvm-size (bare-metal clang builds)
    gcc-arm-embedded         # arm-none-eabi-gcc (make TOOLCHAIN=gcc)
    gnumake cmake gdb valgrind cppcheck

    # CUDA: nvcc, cudart and headers only (the full cudatoolkit is several GB).
    # Prebuilt PyTorch wheels bring their own CUDA libraries. For a build that
    # needs more (cublas, cudnn...), add just that cudaPackages.* package.
    # The driver (libcuda) comes from hardware.nvidia in hosts/lenowo/laptop.nix.
    cudaRoot

    # Python
    (python3.withPackages (ps: with ps; [
      dbus-python   # "import dbus"
      pygobject3    # "from gi.repository import GLib" (main loop for D-Bus signals)

      # Zephyr: west and the build's Python deps (zephyr/scripts/requirements-base.txt).
      # west must live in this env, not as python3Packages.west: Zephyr's CMake runs
      # its scripts with west's interpreter (WEST_PYTHON), which needs these modules.
      west
      pyelftools pyyaml pykwalify jsonschema packaging anytree tabulate intelhex
      canopen patool psutil pylink-square pyserial requests semver tqdm
      colorama ply
    ]))
    uv ruff ty pipx

    # Rust stable (Nix manages the version)
    rustc cargo rustfmt clippy rust-analyzer

    # Embedded: Nordic nrfutil and Zephyr's west
    # (nrfutil 8 downloads its subcommands at runtime; withExtensions pins them in Nix)
    (nrfutil.withExtensions [
      "nrfutil-device"
      "nrfutil-sdk-manager"
      "nrfutil-toolchain-manager"
      "nrfutil-mcu-manager"
      "nrfutil-nrf5sdk-tools"
      "nrfutil-trace"
    ])
    # Zephyr host tools (west itself is in the Python env above)
    ninja dtc gperf

    # Debug probes: OpenOCD, and SEGGER J-Link (JLinkExe, JLinkGDBServer, ...;
    # the license is accepted in modules/system/nix.nix)
    openocd segger-jlink

    # Serial console (/dev/ttyUSB*, /dev/ttyACM*; you are in the "dialout" group)
    picocom

    # Android: adb and fastboot (the package ships the udev rules for device access)
    android-tools
    scrcpy   # mirror and control an Android phone over adb

    # Arduino
    arduino-cli arduino-language-server

    # Go
    go

    # Julia (Nix manages the version). 1.13 from nixos-unstable: nixos-26.05 stops at 1.12.
    # Go back to plain julia-bin once the release has 1.13.
    inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system}.julia_113-bin

    # UPPAAL: modeling and verification of real-time systems (timed automata).
    # 5.1.0-beta6: nixpkgs only has 5.0.0 (2023). Drop the override once nixpkgs catches up.
    # Beta6 needs Java 21 (the package's "jdk17" argument is just the JDK it wraps).
    ((uppaal.override { jdk17 = jdk21; }).overrideAttrs (old: {
      version = "5.1.0-beta6";
      src = fetchzip {
        url = "https://download.uppaal.org/uppaal-5.1/uppaal-5.1.0/uppaal-5.1.0-beta6-linux64.zip";
        hash = "sha256-v+ENLv6WniH2rY09y27XzneThjMYJ9gck2Kwa+M0j9A=";
      };
      # The package only wraps the GUI; expose the command-line verifier too.
      postInstall = (old.postInstall or "") + ''
        ln -s $out/lib/uppaal/bin/verifyta $out/bin/verifyta
      '';
    }))

    # Static site generator
    hugo

    # Neovim: tree-sitter CLI (builds the parsers)
    tree-sitter

    # Language servers (the list in home/files/nvim/plugin/40_lsp.lua; rust-analyzer is above)
    clang-tools                    # clangd
    gopls
    basedpyright
    typescript-language-server
    lua-language-server
    bash-language-server
    vscode-langservers-extracted   # jsonls, html, cssls
    yaml-language-server
    taplo
    marksman
    nil                            # Nix (Zed's Nix extension uses it)
    nixd                           # Nix (also supported by Zed's Nix extension)
  ];
}
