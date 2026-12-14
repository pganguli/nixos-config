# Secrets

Passwords and keys for the hosts, encrypted with [sops](https://github.com/getsops/sops).
This repo is public: only the values are encrypted. Key names are readable.

## Files

| File | Contains | Who can decrypt |
|---|---|---|
| `bootstrap.yaml` | `ssh_ed25519` (my SSH key), `<host>_host_key` (each host's SSH host key) | me |
| `lenowo.yaml` | `wifi/home`, `wifi/hotspot_nomap`, `wifi/direct-tf-net_nomap` (the phone's Wi-Fi Direct) | me, lenowo |
| `kitsune.yaml` | soju, ntfy, Miniflux and restic secrets (`hosts/kitsune/README.md`) | me, kitsune |

`../.sops.yaml` sets who can decrypt each file:

- **me**: my GPG key, the same key as pass.
- **a host**: an age key made from the host's SSH host key.

## How the keys connect

```
passphrase + GPG key ──► bootstrap.yaml ──► host keys, my SSH key
host key ──► <host>.yaml, at boot or deploy ──► /run/secrets (RAM, root only) ──► services
my SSH key ──► pass store, git push (not needed to build a host)
```

To build any host from scratch, you need only:

1. This repo.
2. A copy of my GPG private key.
3. My passphrase. It is the same for GPG and SSH.

## Commands

| Command | Does |
|---|---|
| `sops secrets/<file>.yaml` | Opens the file decrypted in `$EDITOR`, and encrypts it again on save. |
| `nix run .#keys -- add <name> [file]` | Stores a key file (default: stdin) in `bootstrap.yaml`. |
| `nix run .#keys -- get <name>` | Prints a stored key. |
| `nix run .#keys -- new-host <host>` | Makes a host key, stores it, and adds the host to `.sops.yaml`. |
| `nix run .#keys -- age <host>` | Prints the host's age recipient. |
| `nix run .#keys -- install <host> <root>` | Writes the host key to `<root>/etc/ssh`. |

Every command that decrypts asks for the GPG passphrase. gpg-agent keeps it for some minutes.

## One-time setup

Done for lenowo on 2026-12-14. Kept for reference, and for kitsune.

1. Store my SSH key:
   ```sh
   nix run .#keys -- add ssh_ed25519 ~/.ssh/ssh_ed25519
   ```
2. Store lenowo's host key:
   ```sh
   sudo cat /etc/ssh/ssh_host_ed25519_key | nix run .#keys -- add lenowo_host_key
   ```
3. Put the Wi-Fi passwords in `lenowo.yaml`:
   ```sh
   sops secrets/lenowo.yaml
   ```
4. For kitsune: "First install" in `hosts/kitsune/README.md`.

## New machine: lenowo

You need: a NixOS installer USB, a copy of my GPG private key, and my passphrase.

On the installer:

1. Become root, and turn on flakes for this shell:
   ```sh
   sudo -i
   export NIX_CONFIG="experimental-features = nix-command flakes"
   ```
2. Partition the disk. Encrypt the root partition (LUKS), and mount everything at `/mnt`.
3. Get the tools. Clone this repo to its final place on the new disk:
   ```sh
   nix shell nixpkgs#git nixpkgs#gnupg nixpkgs#pinentry-curses
   git clone https://github.com/pganguli/nixos-config.git /mnt/home/pganguli/.config/nixos
   cd /mnt/home/pganguli/.config/nixos
   ```
4. Import the GPG key:
   ```sh
   mkdir -p -m 700 ~/.gnupg && echo "pinentry-program $(command -v pinentry-curses)" > ~/.gnupg/gpg-agent.conf
   export GPG_TTY=$(tty)
   gpg --import <copy of the GPG private key>
   ```
5. Put lenowo's host key in place:
   ```sh
   nix run .#keys -- install lenowo /mnt
   ```
6. Write the hardware file for this disk. Then check `hosts/lenowo/disk.nix`: `resume_offset` changes with a new swap file.
   ```sh
   nixos-generate-config --root /mnt --show-hardware-config > hosts/lenowo/hardware-configuration.nix
   ```
7. Give the repo to my user (the first user gets uid 1000). Install. Set my login password when asked for one.
   ```sh
   chown -R 1000:users /mnt/home/pganguli
   nixos-install --flake .#lenowo
   nixos-enter --root /mnt -c 'passwd pganguli'
   ```
8. Reboot. At first boot, sops-nix decrypts `lenowo.yaml`, so Wi-Fi works.

After you log in as yourself:

1. Import the GPG key into your own keyring:
   ```sh
   gpg --import <copy of the GPG private key>
   ```
2. Put back my SSH key, and use SSH for this repo:
   ```sh
   cd ~/.config/nixos
   mkdir -p -m 700 ~/.ssh
   (umask 077; nix run .#keys -- get ssh_ed25519 > ~/.ssh/ssh_ed25519)
   ssh-keygen -y -f ~/.ssh/ssh_ed25519 > ~/.ssh/ssh_ed25519.pub
   git remote set-url origin git@github.com:pganguli/nixos-config.git
   ```
3. Commit the new hardware file, if it changed:
   ```sh
   git commit -am "lenowo: hardware configuration for the new disk" && git push
   ```
4. Get the pass store:
   ```sh
   git clone git@github.com:pganguli/password-store.git ~/.password-store
   ```
5. Run `nh os switch`. Home Manager does the rest.

## New machine: kitsune

`hosts/kitsune/README.md`. `kitsune-provision` installs the host key, and the deploy installs the secrets.

## Day to day

| Task | Do |
|---|---|
| Change a secret | `sops secrets/<host>.yaml`, commit, then `nh os switch` (lenowo) or `nix run .#kitsune-deploy`. The services that read it restart. |
| Add a secret | Add the key with `sops`, then declare it in the host's config: `sops.secrets.<name> = { };`. |
| Add a host | `nix run .#keys -- new-host <host>`. Add a `creation_rules` entry for `secrets/<host>.yaml` if it has none. |
| A host is lost or stolen | Remove its recipient from `.sops.yaml`. Run `sops updatekeys` on its file. **Change every secret in that file**: the host had them all. |
| New SSH key for me | `nix run .#keys -- add ssh_ed25519 <file>` |
| New passphrase | Run `gpg --passwd` and `ssh-keygen -p -f ~/.ssh/ssh_ed25519`. Store the new SSH key file again with `keys add`. Update the GPG key copy. |
| New GPG key | Run `pass init <id>`. Change `&me` in `.sops.yaml`. Run `sops updatekeys` on each file. Update the GPG key copy. |
