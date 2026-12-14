# nixos-config

NixOS and Home Manager configuration for my machines, as one flake.

| Host | What | Docs |
|---|---|---|
| lenowo | Workstation: laptop with KDE Plasma and development tools | `hosts/README.md`, `hosts/lenowo/README.md` |
| kitsune | Oracle Cloud micro VM: soju, Miniflux, ntfy | `hosts/kitsune/README.md` |

## Layout

| Path | Contains |
|---|---|
| `flake.nix` | Inputs, hosts, commands (`apps`), packages |
| `me.nix` | My name, email, SSH public key, domain. Modules get it as `me`. |
| `hosts/<host>/` | One host: its hardware and its own services. `hosts/README.md` tells how to add one. |
| `modules/common/` | Settings for every host: my user, flakes, sops |
| `modules/workstation/` | Every workstation: system, network, desktop, terminal, development. NVIDIA is opt-in. |
| `home/` | Home Manager: my programs and dotfiles (`home/files/`) |
| `pkgs/` | My packages (overlay), nixpkgs config, fixes to nixpkgs packages |
| `apps/` | Commands for `nix run .#<name>`: `keys` (secrets), `kitsune-*` |
| `secrets/` | Encrypted secrets (sops). Start at `secrets/README.md`. |
| `.sops.yaml` | Who can decrypt each file in `secrets/` |

## Daily use

| Task | Command |
|---|---|
| Apply a change to this workstation | `nh os switch` |
| Apply a change to kitsune | `nix run .#kitsune-deploy` |
| Change a password or key | `sops secrets/<host>.yaml`, then apply |
| Update all inputs | `nix flake update`, then apply |

Commit each change, and pull it on the other workstations. kitsune is built
on a workstation, never on the VM.

## New machine

1. Install it: "Install a workstation" in `hosts/README.md`. For a new laptop,
   do "Add a workstation" first.
2. Do the manual steps below. They are not in this repo: they hold sign-in
   state or data, or need an installer that runs by hand.

| Step | Where it is noted |
|---|---|
| `gh auth login` | `home/git.nix` |
| First SSH login after boot: let KWallet remember the passphrase | `home/ssh.nix` |
| eduroam: SecureW2 enrollment, then `sudo eduroam-iwd` | `modules/workstation/network/eduroam.nix` |
| Python for PyPI tools: `uv python install`, then the pipx tools | `home/pganguli.nix` |
| MATLAB: run the MathWorks installer in `matlab-shell` | `modules/workstation/dev/matlab.nix` |
| Thunderbird: add the mail accounts, calendars and address books | `home/thunderbird.nix` |
| Zotero: sign in to sync (Settings > Sync). The library comes back from the server; attachment files too, if file syncing is on. | `home/zotero.nix` |
| Plasma panel: weather location and battery percentage | `home/plasma/panel.nix` |
