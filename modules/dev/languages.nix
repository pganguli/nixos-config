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

    # Embedded: Nordic nrfutil (pkgs/nrfutil, newer nrfutil-device) and Zephyr's west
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
    # the license is accepted in modules/system/nix.nix, the fetch fix is above)
    openocd segger-jlink

    # Serial console (/dev/ttyUSB*, /dev/ttyACM*; you are in the "dialout" group)
    picocom

    # Android: SDK, adb, emulator, Gradle and Kotlin are in ./android.nix

    # Arduino
    arduino-cli arduino-language-server

    # Go
    go

    # Julia (Nix manages the version)
    julia-bin

    # UPPAAL (timed automata): 5.1.0-beta6, from pkgs/uppaal.nix; adds verifyta
    uppaal

    # Static site generator
    hugo

    # Neovim: tree-sitter CLI (builds the parsers)
    tree-sitter

    # Language servers (the list in home/files/nvim/plugin/40_lsp.lua; rust-analyzer is above)
    clang-tools                    # clangd
    texlab                         # LaTeX (texliveFull is in modules/desktop/gui.nix)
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
