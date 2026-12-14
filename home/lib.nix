# Helpers shared by the Home Manager modules here:
#   let hl = import ./lib.nix { inherit lib pkgs; }; in ...
{ lib, pkgs }: {
  # An activation script that merges the keys in `settings` into the JSON file
  # at `file` (a path under $HOME) on every switch, keeping every other key.
  # For apps that rewrite their own settings file, where a read-only link
  # from Home Manager would break them.
  mergeJsonActivation = file: settings:
    let
      declared = pkgs.writeText "${baseNameOf file}-declared.json" (builtins.toJSON settings);
    in
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      f="$HOME/${file}"
      run mkdir -p "$(dirname "$f")"
      # An old Home Manager generation may have left a read-only link: make it a real file
      if [ -L "$f" ]; then
        tmp="$(mktemp)"; cp "$(readlink -f "$f")" "$tmp"; run rm "$f"; run install -m 644 "$tmp" "$f"; rm -f "$tmp"
      fi
      if [ -f "$f" ]; then
        tmp="$(mktemp)"
        ${pkgs.jq}/bin/jq -s '.[0] * .[1]' "$f" ${declared} > "$tmp" \
          && run install -m 644 "$tmp" "$f"
        rm -f "$tmp"
      else
        run install -m 644 ${declared} "$f"
      fi
    '';

  # An activation script that makes a Mozilla-style app (Thunderbird, Zotero)
  # use the profile folder `profile` in `dir` (paths under $HOME): it writes
  # profiles.ini when there is none, so a new machine starts in that folder
  # and gets its user.js. An existing profiles.ini is never changed; if it
  # does not list the folder, the switch prints a warning.
  profilesIni = dir: profile:
    let
      ini = pkgs.writeText "profiles.ini" ''
        [General]
        StartWithLastProfile=1
        Version=2

        [Profile0]
        Name=default
        IsRelative=1
        Path=${profile}
        Default=1
      '';
    in
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      f="$HOME/${dir}/profiles.ini"
      if [ ! -e "$f" ]; then
        run install -D -m 644 ${ini} "$f"
      elif ! grep -qx "Path=${profile}" "$f"; then
        warnEcho "$f does not list ${profile}: the settings in it are not used."
      fi
    '';

  # Mozilla-style user.js text (Thunderbird, Zotero) from an attrset of prefs
  userJs = prefs: lib.concatStringsSep "\n"
    (lib.mapAttrsToList (k: v: "user_pref(${builtins.toJSON k}, ${builtins.toJSON v});") prefs) + "\n";
}
