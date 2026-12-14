# "nix run .#keys -- <command>": the private keys a new machine needs, in
# secrets/bootstrap.yaml (sops, encrypted to my GPG key only). Run inside this repo.
#   add <name> [file]      store a key file (default: stdin) under <name>
#   get <name>             print it
#   new-host <host> [--workstation]
#                          make an SSH host key for <host>, store it as <host>_host_key, and
#                          let the host decrypt secrets/<host>.yaml (and secrets/workstation.yaml)
#   age <host>             print <host>'s age recipient (for .sops.yaml)
#   install <host> <root>  write <host>'s host key to <root>/etc/ssh (e.g. /mnt before nixos-install)
# Names in use: ssh_ed25519 (my SSH key), <host>_host_key. secrets/README.md has the procedures.
{ pkgs, lib }:
{
  keys = {
    type = "app";
    meta.description = "Manage the private keys in secrets/bootstrap.yaml";
    program = lib.getExe (pkgs.writeShellApplication {
      name = "keys";
      runtimeInputs = with pkgs; [ sops gnupg openssh ssh-to-age jq git gnused coreutils ];
      text = ''
        usage() { sed -n '1,10s/^# \{0,1\}//p' ${./keys.nix} >&2; exit 1; }
        repo=$(git rev-parse --show-toplevel 2>/dev/null) && [ -f "$repo/.sops.yaml" ] \
          || { echo "Run this inside the nixos config repo." >&2; exit 1; }
        cd "$repo"
        file=secrets/bootstrap.yaml
        # Private keys only in RAM
        tmp=$(mktemp -d -p "''${XDG_RUNTIME_DIR:-/dev/shm}"); trap 'rm -rf "$tmp"' EXIT

        get() { sops decrypt --extract "[\"$1\"]" "$file"; }
        has() { [ -f "$file" ] && get "$1" >/dev/null 2>&1; }
        add() {
          local value; value=$(jq -Rs . < "$2")   # file content as a JSON string
          if [ -f "$file" ]; then
            sops set "$file" "[\"$1\"]" "$value"
          else
            printf '%s: %s\n' "$1" "$value" \
              | sops encrypt --filename-override "$file" --input-type yaml --output-type yaml /dev/stdin > "$tmp/new"
            mv "$tmp/new" "$file"
          fi
          echo "Stored $1 in $file. Commit it."
        }
        recipient() { get "$1_host_key" > "$tmp/k"; chmod 600 "$tmp/k"; ssh-keygen -y -f "$tmp/k" | ssh-to-age; }

        cmd=''${1:-}; [ $# -gt 0 ] && shift
        case $cmd in
          add)
            [ $# -ge 1 ] || usage
            add "$1" "''${2:-/dev/stdin}" ;;
          get)
            [ $# -eq 1 ] || usage
            get "$1" ;;
          age)
            [ $# -eq 1 ] || usage
            recipient "$1" ;;
          new-host)
            [ $# -ge 1 ] || usage
            host=$1; ws=''${2:-}
            [ -z "$ws" ] || [ "$ws" = --workstation ] || usage
            if has "''${host}_host_key"; then
              echo "''${host}_host_key exists already. To replace it, remove it first:" >&2
              echo "  sops unset $file '[\"''${host}_host_key\"]'" >&2
              exit 1
            fi
            ssh-keygen -q -t ed25519 -N "" -C "root@$host" -f "$tmp/hostkey"
            add "''${host}_host_key" "$tmp/hostkey"
            r=$(ssh-to-age < "$tmp/hostkey.pub")

            # .sops.yaml: the host's recipient line ("- &<host> age1..."), new or replaced
            if grep -qE "^\s*(# )?- &$host( |$)" .sops.yaml; then
              sed -i -E "s|^(\s*)(# )?- &$host( .*)?$|\1- \&$host $r|" .sops.yaml
            else
              sed -i "/^creation_rules:/i\\  - \&$host $r" .sops.yaml
            fi
            files=()
            if [ "$ws" = --workstation ]; then
              # Add the host to the line marked "# workstations"
              grep -q "# workstations" .sops.yaml || { echo "No '# workstations' line in .sops.yaml." >&2; exit 1; }
              grep -qE "\*''${host}[],]" .sops.yaml || sed -i -E "/# workstations/s|\]|, *$host]|" .sops.yaml
              files+=(secrets/workstation.yaml)
            fi
            # A rule of its own for secrets/<host>.yaml: the commented line "# age: [*<host>]"
            sed -i -E "s|^(\s*)# age: \[\*$host\]|\1age: [*$host]|" .sops.yaml
            [ -f "secrets/$host.yaml" ] && files+=("secrets/$host.yaml")
            for f in "''${files[@]}"; do sops updatekeys -y "$f"; done
            echo "$host can decrypt: ''${files[*]:-nothing yet}. Check .sops.yaml, then commit it and secrets/." ;;
          install)
            [ $# -eq 2 ] || usage
            host=$1; dir="$2/etc/ssh"
            mkdir -p "$dir"
            ( umask 077; get "''${host}_host_key" > "$dir/ssh_host_ed25519_key" )
            ssh-keygen -y -f "$dir/ssh_host_ed25519_key" > "$dir/ssh_host_ed25519_key.pub"
            echo "Wrote $dir/ssh_host_ed25519_key{,.pub}" ;;
          *) usage ;;
        esac
      '';
    });
  };
}
