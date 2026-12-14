# nixos-config

NixOS and Home Manager configuration for my machines, as one flake.

| Host | What | Docs |
|---|---|---|
| lenowo | Laptop: KDE Plasma, development tools | `hosts/lenowo/README.md`, `secrets/README.md` |
| kitsune | Oracle Cloud micro VM: soju, Miniflux, ntfy | `hosts/kitsune/README.md` |

## Layout

| Path | Contains |
|---|---|
| `flake.nix` | Inputs, hosts, commands (`apps`), packages |
| `me.nix` | My name, email, SSH public key, domain. Modules get it as `me`. |
| `hosts/<host>/` | One host: its hardware and its own services |
| `modules/common/` | Settings for every host: my user, flakes, sops |
| `modules/workstation/` | lenowo: system, network, desktop, terminal, development |
| `home/` | Home Manager: my programs and dotfiles (`home/files/`) |
| `pkgs/` | My packages (overlay), nixpkgs config, fixes to nixpkgs packages |
| `apps/` | Commands for `nix run .#<name>` |
| `secrets/` | Encrypted secrets (sops). Start at `secrets/README.md`. |

## Daily use

| Task | Command |
|---|---|
| Apply a change to lenowo | `nh os switch` |
| Apply a change to kitsune | `nix run .#kitsune-deploy` |
| Change a password or key | `sops secrets/<host>.yaml`, then apply |
| Update all inputs | `nix flake update`, then apply |

Commit each change. kitsune is built on lenowo, never on the VM.

## New machine

1. Install lenowo, and get back my keys: "New machine: lenowo" in `secrets/README.md`.
   It points to the disk steps in `hosts/lenowo/README.md`.
2. Do the manual steps below. They are not in this repo: they hold sign-in
   state or data, or need an installer that runs by hand.

| Step | Where it is noted |
|---|---|
| `gh auth login` | `home/git.nix` |
| First SSH login after boot: let KWallet remember the passphrase | `home/ssh.nix` |
| eduroam: SecureW2 enrollment, then `sudo eduroam-iwd` | `modules/workstation/network/eduroam.nix` |
| Python for PyPI tools: `uv python install`, then the pipx tools | `home/pganguli.nix` |
| MATLAB: run the MathWorks installer in `matlab-shell` | `modules/workstation/dev/matlab.nix` |
| Thunderbird and Zotero: restore their profiles from backup. The config writes into the profile folders it names. | `home/thunderbird.nix`, `home/zotero.nix` |
| Plasma panel: weather location and battery percentage | `home/plasma/panel.nix` |
