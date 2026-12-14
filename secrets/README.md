# Secrets

Passwords and keys for the hosts, encrypted with [sops](https://github.com/getsops/sops).
This repo is public: only the values are encrypted. Key names are readable.

## Files

| File | Contains | Who can decrypt |
|---|---|---|
| `bootstrap.yaml` | `ssh_ed25519` (my SSH key), `<host>_host_key` (each host's SSH host key) | me |
| `workstation.yaml` | `wifi/home`, `wifi/hotspot_nomap`, `wifi/direct-tf-net_nomap` (the phone's Wi-Fi Direct); `ssh-config/home`, `ssh-config/unc`, `ssh-config/vps` (my SSH host lists, `~/.ssh/config.d/`) | me, every workstation |
| `kitsune.yaml` | soju, ntfy, Miniflux and restic secrets (`hosts/kitsune/README.md`) | me, kitsune |

`../.sops.yaml` sets who can decrypt each file:

- **me**: my GPG key, the same key as pass.
- **a host**: an age key made from the host's SSH host key.

## How the keys connect

```
passphrase + GPG key ──► bootstrap.yaml ──► host keys, my SSH key
host key ──► <host>.yaml, workstation.yaml ──► /run/secrets (RAM, root only) ──► services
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
| `nix run .#keys -- new-host <host> [--workstation]` | Makes a host key and stores it. Adds the host to `.sops.yaml`; with `--workstation`, also to `workstation.yaml`. |
| `nix run .#keys -- age <host>` | Prints the host's age recipient. |
| `nix run .#keys -- install <host> <root>` | Writes the host key to `<root>/etc/ssh`. |
| `nix run .#keys -- paper` | Prints my GPG key for a paper backup. |
| `nix run .#keys -- paper-check` | Rebuilds the key from a typed paper copy, and tests it. |

Every command that decrypts asks for the GPG passphrase. gpg-agent keeps it for some minutes.

## Back up the GPG key

Everything in this repo and in pass opens with my GPG key. Keep it on paper,
in two places, apart from lenowo. The public part is in `gpg-public.asc`.

The paper copy stays encrypted with my passphrase: paper alone opens nothing.
The repo files do not depend on the passphrase. To read them, you need the
private key itself.

### Make the paper copy

1. Print the key to the terminal. It asks for the passphrase:
   ```sh
   nix run .#keys -- paper
   ```
   You get a header line and about 11 numbered lines of hex. Each line ends in a checksum.
2. Copy everything by hand, on two sheets. Or print it from a computer you trust:
   printers can keep a copy of each job.
3. Run `clear`. Do not save the output to a file.
4. Test each sheet. Type it in, then press Ctrl-D. It asks for the passphrase:
   ```sh
   nix run .#keys -- paper-check
   ```
   It rebuilds the key in a temporary keyring and decrypts a test message.
   A typo stops it with the line number: `CRC on line 3 does not match`.
5. Keep the sheets in two different places, apart from the passphrase if you
   wrote that down.

### Restore the key from paper

On any machine with this repo:

```sh
nix shell nixpkgs#paperkey nixpkgs#gnupg
gpg --dearmor < secrets/gpg-public.asc > /tmp/pub.gpg
paperkey --pubring /tmp/pub.gpg --secrets <typed copy> | gpg --import
```

### Revocation certificate

It tells others that the key is no longer valid. You need it only if the
public key is published (on a keyserver or GitHub), and the private key is
lost or stolen. Someone who has it can revoke the key, but cannot decrypt anything.

1. Find out if the key is published:
   - GitHub: Settings > SSH and GPG keys.
   - keys.openpgp.org: `gpg --keyserver hkps://keys.openpgp.org --recv-keys C29AE6E6D0DA008211EC726D3C5E65391FC7EFC5`
     ("No data" means not published there).
2. Make it. Answer the questions, and give the passphrase:
   ```sh
   gpg --gen-revoke C29AE6E6D0DA008211EC726D3C5E65391FC7EFC5 > revoke.asc
   ```
3. Print it or keep it with the paper copies. Then remove the file: `shred -u revoke.asc`.
4. To use it: `gpg --import revoke.asc`, then send the key to where it was published.

## One-time setup

Done on 2026-12-14. Kept for reference.

1. Store my SSH key:
   ```sh
   nix run .#keys -- add ssh_ed25519 ~/.ssh/ssh_ed25519
   ```
2. Store lenowo's host key:
   ```sh
   sudo cat /etc/ssh/ssh_host_ed25519_key | nix run .#keys -- add lenowo_host_key
   ```
3. Put the Wi-Fi passwords in `workstation.yaml`:
   ```sh
   sops secrets/workstation.yaml
   ```
4. For kitsune: "First install" in `hosts/kitsune/README.md`.

## New machine

- Workstation: "Install a workstation" in `hosts/README.md`. `keys install` puts the host key in place.
- kitsune: `hosts/kitsune/README.md`. `kitsune-provision` puts the host key in place, and the deploy installs the secrets.

## Day to day

| Task | Do |
|---|---|
| Change a secret | `sops secrets/<file>.yaml`, commit, then apply: `nh os switch` on each workstation, `nix run .#kitsune-deploy` for kitsune. The services that read it restart. |
| Add a secret | Add the key with `sops`, then declare it in the host's config: `sops.secrets.<name> = { };`. |
| Add a workstation | "Add a workstation" in `hosts/README.md`. |
| Add another host | `nix run .#keys -- new-host <host>`. For secrets of its own, add a `creation_rules` entry for `secrets/<host>.yaml`. |
| A host is lost or stolen | Remove its recipient from `.sops.yaml`. Run `sops updatekeys` on its file. **Change every secret in that file**: the host had them all. |
| New SSH key for me | `nix run .#keys -- add ssh_ed25519 <file>` |
| New passphrase | Run `gpg --passwd` and `ssh-keygen -p -f ~/.ssh/ssh_ed25519`. Store the new SSH key file again with `keys add`. Update the GPG key copy. |
| New GPG key | Run `pass init <id>`. Change `&me` in `.sops.yaml`. Run `sops updatekeys` on each file. Update the GPG key copy. |
