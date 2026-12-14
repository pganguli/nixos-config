# lenowo

Workstation: Lenovo Legion 7 16IAX10, with an NVIDIA GPU (`laptop.nix`).
To install it again, or another workstation: `../README.md`.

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
