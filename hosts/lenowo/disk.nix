# Hibernation: position of /swap/swapfile on the disk.
# Get it again if you make the swap file again:
#   sudo btrfs inspect-internal map-swapfile -r /swap/swapfile
{ ... }: {
  boot.kernelParams = [ "resume_offset=1067369" ];
}
