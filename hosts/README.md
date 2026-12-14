# Hosts

| Host | Kind | Docs |
|---|---|---|
| `lenowo` | workstation | `lenowo/README.md` |
| `kitsune` | Oracle Cloud VM | `kitsune/README.md` |

A **workstation** is a laptop with my full desktop setup. `flake.nix` builds
each one with the `workstation` function: it adds `modules/common` and
`modules/workstation`. `hosts/<name>/` holds only that laptop's hardware:

| File | Contains |
|---|---|
| `default.nix` | host name, `stateVersion`, imports of the files below |
| `hardware-configuration.nix` | made by `nixos-generate-config` during the install |
| `disk.nix` | the swap file's position, for hibernation |
| `laptop.nix` | optional: this laptop's hardware, e.g. NVIDIA (`workstation.nvidia`) |

Workstations share their Wi-Fi passwords (`secrets/workstation.yaml`).

## Add a workstation

Do this on a workstation you have (lenowo). Example name: `foxwork`.

1. Make `hosts/foxwork/default.nix`:
   ```nix
   { ... }: {
     imports = [ ./hardware-configuration.nix ./disk.nix ];
     networking.hostName = "foxwork";
     # The NixOS release on the installer. Do not change it later.
     system.stateVersion = "26.11";
   }
   ```
   If the laptop has an NVIDIA GPU, add `./laptop.nix` with `workstation.nvidia`
   (see `lenowo/laptop.nix`). NVIDIA is off by default.
2. In `flake.nix`, add:
   ```nix
   nixosConfigurations.foxwork = workstation "foxwork";
   ```
3. Make its host key, and let it decrypt `secrets/workstation.yaml`:
   ```sh
   nix run .#keys -- new-host foxwork --workstation
   ```
4. Commit and push.

The install makes the other two files.

## Install a workstation

For a new workstation (after "Add a workstation"), or to install one again.
You need: a NixOS installer USB, a copy of my GPG private key, and my passphrase.

On the installer:

1. Become root, turn on flakes, and set the host name:
   ```sh
   sudo -i
   export NIX_CONFIG="experimental-features = nix-command flakes"
   host=foxwork
   ```
2. Make the disk, and mount it at `/mnt`: "Make the disk" below.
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
5. Put the host key in place:
   ```sh
   nix run .#keys -- install "$host" /mnt
   ```
6. Write the hardware file and `disk.nix`. Add them to git: the flake sees only files that git knows.
   ```sh
   nixos-generate-config --root /mnt --show-hardware-config > "hosts/$host/hardware-configuration.nix"
   printf '{ ... }: {\n  boot.kernelParams = [ "resume_offset=%s" ];\n}\n' "$offset" > "hosts/$host/disk.nix"
   git add "hosts/$host"
   ```
7. Give the repo to my user (the first user gets uid 1000). Install. Set my login password.
   ```sh
   chown -R 1000:users /mnt/home/pganguli
   nixos-install --flake ".#$host"
   nixos-enter --root /mnt -c 'passwd pganguli'
   ```
8. Reboot. At first boot, sops-nix decrypts the Wi-Fi passwords, so Wi-Fi works.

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
3. Commit the hardware files, and push:
   ```sh
   git commit -m "$(hostname): hardware configuration" && git push
   ```
4. Get the pass store:
   ```sh
   git clone git@github.com:pganguli/password-store.git ~/.password-store
   ```
5. Run `nh os switch`. Home Manager does the rest.
6. Do the manual steps in `../README.md` ("New machine").

## Make the disk

Do this in the NixOS installer, as root (step 1 of "Install a workstation"). The result is the layout in
`lenowo/README.md`: an EFI partition, and one LUKS partition with btrfs and
its subvolumes. Sizes come from the disk and the RAM.

### 1. Find the disk

```sh
lsblk -o NAME,SIZE,FSTYPE,PARTTYPENAME,MOUNTPOINTS
```

Find the disk name: `nvme0n1` on most laptops, `sda` on SATA disks.
NVMe partitions have a `p` before the number (`nvme0n1p1`); SATA partitions do not (`sda1`).

### 2. Make the partitions

Do **one** of these.

**A. The whole disk for NixOS.** This erases everything on the disk.

```sh
disk=/dev/nvme0n1
sgdisk --zap-all "$disk"
sgdisk -n1:0:+1G -t1:ef00 -c1:"EFI system partition" \
       -n2:0:0   -t2:8300 -c2:root "$disk"
p=$([[ $disk == *[0-9] ]] && echo p)   # "p" for NVMe names only
esp=${disk}${p}1
root=${disk}${p}2
mkfs.fat -F 32 -n EFI "$esp"
```

**B. Next to another OS (Windows).** Keep its EFI partition: it holds that OS's boot files.
Do not format it. It must have at least 500 MiB free for NixOS kernels.

1. Make free space for NixOS, for example by shrinking Windows from Windows.
2. Make the root partition in the free space:
   ```sh
   disk=/dev/nvme0n1
   sgdisk -n0:0:0 -t0:8300 -c0:root "$disk"
   ```
3. Find the new partition and the existing EFI partition with `lsblk`, and set their names:
   ```sh
   esp=/dev/nvme0n1p1
   root=/dev/nvme0n1p5
   ```

### 3. Encrypt the root partition

Set the disk passphrase when asked:

```sh
cryptsetup luksFormat --type luks2 "$root"
name=luks-$(cryptsetup luksUUID "$root")
cryptsetup open "$root" "$name"
```

### 4. Make the filesystem, the subvolumes and the swap file

The swap file is the RAM size, rounded up, so hibernation fits:

```sh
ram=$(( ($(awk '/MemTotal/ {print $2}' /proc/meminfo) + 1048575) / 1048576 ))
mkfs.btrfs -L root "/dev/mapper/$name"
mount -o compress=zstd,noatime "/dev/mapper/$name" /mnt
btrfs subvolume create /mnt/home /mnt/nix /mnt/swap
btrfs filesystem mkswapfile --size "${ram}g" /mnt/swap/swapfile
```

### 5. Mount

```sh
mount -o subvol=home,compress=zstd,noatime "/dev/mapper/$name" /mnt/home
mount -o subvol=nix,compress=zstd,noatime "/dev/mapper/$name" /mnt/nix
mkdir -p /mnt/boot && mount -o umask=0077 "$esp" /mnt/boot
```

### 6. Get the swap file's position

Hibernation needs it. "Install a workstation" puts it in `hosts/$host/disk.nix`:

```sh
offset=$(btrfs inspect-internal map-swapfile -r /mnt/swap/swapfile)
```
