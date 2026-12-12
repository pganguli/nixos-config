# Default applications (~/.config/mimeapps.list, which Plasma's File
# Associations settings write) and, from the same list, the file types that
# open in their own application and not inside Dolphin (File Associations >
# Embedding: "Show in separate viewer").
{ lib, ... }:
let
  # Local files: each type opens in its app, never embedded in Dolphin
  files = {
    "nvim.desktop" = [
      "application/json"
      "application/x-docbook+xml"
      "application/x-yaml"
      "text/markdown"
      "text/plain"
      "text/x-cmake"
    ];
    "org.pwmt.zathura-pdf-mupdf.desktop" = [ "application/pdf" ];
    "feh.desktop" = [
      "image/avif"
      "image/bmp"
      "image/heif"
      "image/jpeg"
      "image/png"
      "image/webp"
      "image/x-icns"
    ];
    "umpv.desktop" = [
      "application/x-matroska"
      "audio/aac"
      "audio/mp4"
      "audio/mpeg"
      "audio/mpegurl"
      "audio/ogg"
      "audio/vnd.rn-realaudio"
      "audio/vorbis"
      "audio/x-flac"
      "audio/x-mp3"
      "audio/x-mpegurl"
      "audio/x-ms-wma"
      "audio/x-musepack"
      "audio/x-oggflac"
      "audio/x-pn-realaudio"
      "audio/x-scpls"
      "audio/x-speex"
      "audio/x-vorbis"
      "audio/x-vorbis+ogg"
      "audio/x-wav"
      "video/3gp"
      "video/3gpp"
      "video/3gpp2"
      "video/avi"
      "video/divx"
      "video/dv"
      "video/fli"
      "video/flv"
      "video/mp2t"
      "video/mp4"
      "video/mp4v-es"
      "video/mpeg"
      "video/msvideo"
      "video/ogg"
      "video/quicktime"
      "video/vnd.divx"
      "video/vnd.mpegurl"
      "video/vnd.rn-realvideo"
      "video/webm"
      "video/x-avi"
      "video/x-flv"
      "video/x-m4v"
      "video/x-matroska"
      "video/x-mpeg2"
      "video/x-ms-asf"
      "video/x-ms-wmv"
      "video/x-ms-wmx"
      "video/x-msvideo"
      "video/x-ogm"
      "video/x-ogm+ogg"
      "video/x-theora"
      "video/x-theora+ogg"
    ];
  };

  # Links and web pages (embedding does not apply)
  links = {
    # Web: Firefox is the default browser (links from other programs open there)
    "firefox.desktop" = [
      "x-scheme-handler/http"
      "x-scheme-handler/https"
      "x-scheme-handler/about"
      "x-scheme-handler/unknown"
      "text/html"
      "application/xhtml+xml"
    ];
    # MATLAB's links (its .desktop files are in ~/.local/share/applications)
    "mw-matlab.desktop" = [ "x-scheme-handler/mw-matlab" ];
    "mw-matlabconnector.desktop" = [ "x-scheme-handler/mw-matlabconnector" ];
    "mw-simulink.desktop" = [ "x-scheme-handler/mw-simulink" ];
    # Claude Code's link handler (its .desktop file is in ~/.local/share/applications)
    "claude-code-url-handler.desktop" = [ "x-scheme-handler/claude-cli" ];
  };

  # { app = [ types ]; } -> { type = [ app ]; }
  byType = apps: lib.concatMapAttrs
    (app: types: lib.genAttrs types (_: [ app ])) apps;
in {
  # MATLAB rewrites ~/.local/share/applications/mimeapps.list (the old
  # location) on its own, which replaces the link. Overwrite it on every
  # switch and do not back it up, or Home Manager fails on the old .bak.
  xdg.dataFile."applications/mimeapps.list".force = true;
  # Claude Code does the same to ~/.config/mimeapps.list when it registers its
  # claude-cli:// handler (declared above so it survives the overwrite).
  xdg.configFile."mimeapps.list".force = true;

  xdg.mimeApps = {
    enable = true;
    defaultApplications = byType files // byType links;
  };

  # Map links (geo:) have no default app, but are not embedded either
  programs.plasma.configFile.filetypesrc.EmbedSettings = lib.genAttrs
    (map (t: "embed-${t}") (lib.concatLists (lib.attrValues files) ++ [ "x-scheme-handler/geo" ]))
    (_: false);
}
