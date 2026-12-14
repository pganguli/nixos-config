{ me, ... }: {
  # dialout: serial ports (/dev/ttyUSB*, /dev/ttyACM*) for microcontroller boards
  users.users.${me.username}.extraGroups = [ "networkmanager" "wireshark" "libvirtd" "dialout" ];
}
