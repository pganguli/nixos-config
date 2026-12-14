# Commands for (re)creating and deploying kitsune, run from a workstation inside this repo:
#   nix run .#kitsune-provision -- <ip>     fresh Ubuntu VM -> NixOS with kitsune's host key,
#                                           hardware files into the repo
#   nix run .#kitsune-deploy    -- [host]   build here, switch the VM to this flake
# host defaults to kitsune.<me.domain>. Secrets: secrets/README.md. Procedure: hosts/kitsune/README.md.
{ pkgs, lib, self, me }:
let
  domain = "kitsune.${me.domain}";
  # NixOS release of this flake's nixpkgs, so nixos-infect installs the same one
  release = lib.trivial.release;

  app = name: description: runtimeInputs: text: {
    type = "app";
    meta.description = description;
    program = lib.getExe (pkgs.writeShellApplication { inherit name runtimeInputs text; });
  };

in {
  kitsune-provision = app "kitsune-provision"
    "Convert a fresh Ubuntu VM to NixOS with kitsune's host key; copy its hardware files here" (with pkgs; [ openssh git coreutils sops gnupg ]) ''
    ip=''${1:?usage: kitsune-provision <public IP of a fresh Ubuntu 24.04 VM>}
    repo=$(git rev-parse --show-toplevel)
    [ -f "$repo/hosts/kitsune/default.nix" ] || { echo "Run this inside the nixos config repo." >&2; exit 1; }

    # kitsune's SSH host key, from secrets/bootstrap.yaml (asks for the GPG
    # passphrase). The VM decrypts secrets/kitsune.yaml with it.
    tmp=$(mktemp -d -p "''${XDG_RUNTIME_DIR:-/dev/shm}")
    kh="$tmp/known_hosts"; trap 'rm -rf "$tmp"' EXIT
    sops decrypt --extract '["kitsune_host_key"]' "$repo/secrets/bootstrap.yaml" > "$tmp/hostkey" || {
      echo "No kitsune_host_key in secrets/bootstrap.yaml. Make one: nix run .#keys -- new-host kitsune" >&2
      exit 1
    }

    # Trust-on-first-use host keys, kept apart from ~/.ssh/known_hosts (the
    # VM's key changes when it becomes NixOS, and again on every recreation)
    ssh_() { ssh -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile="$kh" "$@"; }

    echo "== Letting root log in with your key (Oracle's root key only prints 'log in as ubuntu')"
    ssh_ "ubuntu@$ip" 'sudo cp /home/ubuntu/.ssh/authorized_keys /root/.ssh/authorized_keys'

    echo "== Running nixos-infect (nixos-${release}); the VM reboots at the end."
    echo "   Keep the OCI serial console open in case it does not come back."
    ssh_ "ubuntu@$ip" "curl -fsSL https://raw.githubusercontent.com/elitak/nixos-infect/master/nixos-infect \
      | sudo NIX_CHANNEL=nixos-${release} bash -x" || true   # the connection drops at the reboot

    : > "$kh"   # NixOS has new host keys
    echo "== Waiting for NixOS to come up"
    until ssh_ -o ConnectTimeout=5 -o BatchMode=yes "root@$ip" test -e /etc/NIXOS 2>/dev/null; do sleep 15; done

    echo "== Installing kitsune's SSH host key"
    ssh_ "root@$ip" 'umask 077
      cat > /etc/ssh/ssh_host_ed25519_key
      ssh-keygen -y -f /etc/ssh/ssh_host_ed25519_key > /etc/ssh/ssh_host_ed25519_key.pub' < "$tmp/hostkey"
    : > "$kh"   # sshd shows the new key from the next connection

    echo "== Copying its generated hardware files into hosts/kitsune/"
    scp -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile="$kh" "root@$ip:/etc/nixos/hardware-configuration.nix" \
      "root@$ip:/etc/nixos/networking.nix" "$repo/hosts/kitsune/"
    git -C "$repo" diff --stat -- hosts/kitsune/
    echo
    echo "Next: check that hardware-configuration.nix sets a bootloader, commit, then"
    echo "  ssh-keygen -R $ip"
    echo "  nix run .#kitsune-deploy -- $ip"
  '';

  kitsune-deploy = app "kitsune-deploy"
    "Build kitsune here and switch the VM to it" [ pkgs.nixos-rebuild ] ''
    host=''${1:-${domain}}
    # Builds on lenowo; the VM only receives the result, and fetches whatever
    # cache.nixos.org has by itself (less upload from home)
    exec nixos-rebuild switch --flake ${self}#kitsune --target-host "root@$host" --use-substitutes
  '';
}
