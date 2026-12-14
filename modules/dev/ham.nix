# Ham radio: Baofeng UV-5RM Plus via an AIOC (All-In-One Cable, K1 plug).
# The AIOC is a USB sound card (RX/TX audio), a CDC-ACM serial port
# (/dev/ttyACM*, for CHIRP and DTR/RTS PTT) and a CM108-style HID (PTT).
# CHIRP model: Baofeng "UV-5RM Plus" (uv17Pro driver); fall back to "5RM".
{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    chirp       # radio programming
    direwolf    # APRS / packet soundmodem
    sox         # record / play / convert audio
    pulseaudio  # pactl, parecord, paplay (clients for PipeWire's pulse server)
  ];
  # A 70-*.rules file in a package, not services.udev.extraRules (see msp430.nix).
  services.udev.packages = [ (pkgs.writeTextDir "lib/udev/rules.d/70-aioc.rules" ''
    # AIOC (pid.codes 1209:7388)
    # hidraw for CM108-style PTT (Direwolf PTT CM108) without root
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="1209", ATTRS{idProduct}=="7388", TAG+="uaccess"
    # ModemManager probes serial ports; opening the port and toggling DTR/RTS
    # would key the transmitter. Keep it away.
    ATTRS{idVendor}=="1209", ATTRS{idProduct}=="7388", ENV{ID_MM_DEVICE_IGNORE}="1"
  '') ];
}
