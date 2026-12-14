# lenowo

Laptop. The disk below is this laptop's now. To make a disk for NixOS, on this
laptop or a new one, see "Make the disk".

## Disk now

1 TB NVMe, shared with Windows. 62 GiB RAM. GPT. Windows made partitions 1–4.

| Partition | Size | Type | Contains | Mounted at |
|---|---|---|---|---|
| `nvme0n1p1` | 1 GiB | EFI System, FAT32, label `EFI` | Windows and NixOS boot files | `/boot` |
| `nvme0n1p2` | 16 MiB | Microsoft reserved | Windows | — |
| `nvme0n1p3` | 254 GiB | NTFS | Windows | — |
| `nvme0n1p4` | 892 MiB | NTFS | Windows recovery | — |
| `nvme0n1p5` | 698 GiB | LUKS2, partition label `root` | btrfs, label `root` | see below |

The btrfs filesystem in `nvme0n1p5`:

| Subvolume | Mounted at | Note |
|---|---|---|
| top level | `/` | |
| `home` | `/home` | |
| `nix` | `/nix` | |
| `swap` | (inside `/`, at `/swap`) | `swapfile`, 64 GiB: RAM size or more, for hibernation |

Every mount uses `compress=zstd,noatime` (`modules/workstation/system/storage.nix`).
The swap file is set in `modules/workstation/system/swap.nix`, and its position on the disk in `disk.nix`.

## Make the disk

Do this in the NixOS installer, as root. The result is the layout above: an
EFI partition, and one LUKS partition with btrfs and its subvolumes. Sizes
come from the disk and the RAM, not from the table.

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

Hibernation needs it. Put the number in `disk.nix` (`resume_offset`):

```sh
btrfs inspect-internal map-swapfile -r /mnt/swap/swapfile
```

Then continue at "New machine: lenowo" in `secrets/README.md`.
