# Vesktop (Discord client). Vesktop rewrites settings.json itself (window
# state, splash colors), so a read-only link would break it. Instead, merge
# the keys listed here into the existing file on every switch and leave the
# rest alone. The Vencord settings (settings/settings.json) and quickCss.css
# are still the defaults, so they are not declared.
{ lib, pkgs, ... }:
let
  hl = import ./lib.nix { inherit lib pkgs; };
in {
  home.activation.vesktopSettings = hl.mergeJsonActivation ".config/vesktop/settings.json" {
    arRPC = true;                       # Discord rich presence for local games/apps
    hardwareVideoAcceleration = true;
    tray = false;
    minimizeToTray = false;
    enableMenu = false;
    enableSplashScreen = false;
    splashTheming = false;
    enableTaskbarFlashing = true;
  };
}
