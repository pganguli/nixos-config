# Fish, fzf, direnv, Alacritty and tmux
{ pkgs, ... }: {
  programs.fish = {
    enable = true;
    plugins = [
      { name = "pure"; src = pkgs.fishPlugins.pure.src; }   # Pure prompt, as in zsh
    ];
    interactiveShellInit = ''
      set -g fish_greeting                      # no greeting message
      fish_vi_key_bindings                      # vi mode
      set -g pure_symbol_prompt '$'
      set -g pure_symbol_reverse_prompt ':'     # symbol in vi normal mode
      set -g pure_threshold_command_duration 1  # show duration of commands over 1 s
    '';
    functions = {
      rmdempty = {
        description = "Delete empty directories";
        body = ''
          if test (count $argv) -ne 1
            echo "Usage: rmdempty <path>" >&2
            return 1
          end
          find $argv[1] -empty -type d -delete
        '';
      };
      rscp = {
        description = "rsync wrapper";
        body = ''
          rsync --archive --compress --human-readable --verbose --partial --progress --modify-window=1 (string trim --right --chars=/ -- $argv)
        '';
      };
      ring_bell = {
        description = "Ring the bell before each prompt";
        onEvent = "fish_prompt";
        body = "printf '\\a'";
      };
    };
    shellAbbrs = {
      wifi-rescan = "nmcli device wifi list --rescan yes";
    };
  };

  # fzf: Ctrl+R history, Ctrl+T files, Alt+C cd
  programs.fzf.enable = true;

  # direnv with nix-direnv: loads a project's Nix devShell when you cd into it
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  # ---------- Alacritty ----------
  programs.alacritty = {
    enable = true;
    settings = {
      env.TERM = "xterm-256color";
      terminal.shell.program = "${pkgs.fish}/bin/fish";
      window = {
        decorations = "full";
        dynamic_title = true;
      };
      scrolling.history = 65536;
      cursor.style = {
        shape = "Block";
        blinking = "Always";
      };
      keyboard.bindings = [
        # Shift+Enter sends ESC + CR (Nix has no \u escape, so fromJSON makes the ESC character)
        { key = "Return"; mods = "Shift"; chars = builtins.fromJSON ''"\u001b\r"''; }
      ];
    };
  };

  programs.tmux = {
    enable = true;
    shell = "${pkgs.fish}/bin/fish";   # tmux starts fish directly
    sensibleOnTop = false;             # tmux.conf already sets what it needs
    extraConfig = builtins.readFile ./files/tmux.conf;
  };
}
