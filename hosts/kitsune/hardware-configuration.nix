# PLACEHOLDER, written from the Ubuntu disk layout so the flake evaluates.
# Replace it with the one nixos-infect writes:
#   scp root@kitsune.prateekganguli.com:/etc/nixos/hardware-configuration.nix hosts/kitsune/
# Keep the bootloader lines nixos-infect puts there.
{ modulesPath, ... }: {
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];

  boot.loader.grub = {
    efiSupport = true;
    efiInstallAsRemovable = true;
    device = "nodev";
  };
  boot.loader.efi.efiSysMountPoint = "/boot/efi";

  boot.initrd.availableKernelModules = [ "ata_piix" "uhci_hcd" "xen_blkfront" "virtio_pci" "virtio_scsi" "sd_mod" ];
  boot.initrd.kernelModules = [ "nvme" ];

  fileSystems."/" = { device = "/dev/disk/by-label/cloudimg-rootfs"; fsType = "ext4"; };
  fileSystems."/boot/efi" = { device = "/dev/disk/by-label/UEFI"; fsType = "vfat"; };

  nixpkgs.hostPlatform = "x86_64-linux";
}
