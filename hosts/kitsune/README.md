# kitsune

Oracle Cloud Always Free VM (VM.Standard.E2.1.Micro: 1/8 OCPU, 1 GB RAM,
us-ashburn-1) at `kitsune.prateekganguli.com`, for what must stay online while
lenowo and the phone are off.

| Service  | Where                                         | File          |
|----------|-----------------------------------------------|---------------|
| soju     | `ircs://kitsune.prateekganguli.com:6697`      | soju.nix      |
| Miniflux | `https://kitsune.prateekganguli.com`          | miniflux.nix  |
| ntfy     | `https://kitsune.prateekganguli.com:8443`     | ntfy.nix      |
| Backups  | restic -> OCI Object Storage, nightly ~04:00  | backup.nix    |
| TLS      | one Let's Encrypt cert, HTTP-01 on port 80    | acme.nix      |

The system is never built on the VM (1 GB runs out of memory): lenowo builds
and pushes. Commands, run from lenowo inside this repo:

| Command                                  | Does                                                    |
|------------------------------------------|---------------------------------------------------------|
| `nix run .#kitsune-provision -- <ip>`    | fresh Ubuntu VM -> NixOS with kitsune's host key; its hardware files into the repo |
| `nix run .#kitsune-deploy -- [host]`     | build here, switch the VM to this flake                 |
| `kitsune-restore` (on the VM)            | put the latest backup back                              |

`host` defaults to `kitsune.prateekganguli.com`; use the IP until DNS points
at the VM. (Not the `kitsune` ssh alias: it runs tmux on login.)

## Secrets

In `secrets/kitsune.yaml` (sops). kitsune decrypts them at deploy with its SSH
host key, into `/run/secrets`. `secrets/README.md` tells how it works.

| Key                       | What                                                         |
|---------------------------|--------------------------------------------------------------|
| `soju-password`           | soju login (user `pgan`); Halloy reads it too                |
| `libera-sasl`             | Libera NickServ password (account `pgan`)                    |
| `miniflux-admin-password` | Miniflux admin password (user `pgan`)                        |
| `ntfy-pgan-password`      | ntfy password for `pgan` (phone, laptop)                     |
| `ntfy-kitsune-password`   | ntfy password for `kitsune` (alerts, Miniflux), publish-only |
| `restic-password`         | backup encryption password; without it backups are unreadable |
| `restic-repository`       | `s3:https://<namespace>.compat.objectstorage.us-ashburn-1.oraclecloud.com/<bucket>` |
| `oci-s3-key-id`           | OCI Customer Secret Key: access key                          |
| `oci-s3-secret`           | OCI Customer Secret Key: secret                              |

`miniflux-admin-password` and `oci-s3-*` go into env files: no `'` or `\`.

To change one: `sops secrets/kitsune.yaml`, commit, `nix run .#kitsune-deploy`.
The deploy restarts the services that read it. Halloy reads `soju-password`
on its next login.

## Recreating the VM (data from backup)

### 1. OCI console
- Compute > Create instance: shape VM.Standard.E2.1.Micro, image Ubuntu
  24.04, your `~/.ssh/ssh_ed25519.pub`, the existing VCN/subnet.
- The subnet's security list allows TCP 22, 80, 443, 6697, 8443 (already
  set unless the VCN was recreated too).
- Open the instance's serial console (Resources > Console connection) and
  keep it ready.

The bucket and Customer Secret Key stay; nothing to do there.

### 2. Convert to NixOS
```sh
cd ~/.config/nixos
nix run .#kitsune-provision -- <ip>
```
It runs nixos-infect with this flake's NixOS release, waits for the reboot,
puts kitsune's SSH host key (from `secrets/bootstrap.yaml`) on the VM, and
copies `hardware-configuration.nix` and `networking.nix` over the old ones.
Check the diff, make sure `hardware-configuration.nix` sets a bootloader
(`boot.loader.grub...`), and commit.

### 3. Deploy
```sh
ssh-keygen -R <ip>
nix run .#kitsune-deploy -- <ip>
```
The deploy also installs the secrets.
The first deploy cannot get a certificate yet (DNS points elsewhere): services
start on a temporary self-signed one, and the renewal unit fails. Expected.

### 4. Restore the data
```sh
ssh -t root@<ip> kitsune-restore            # or: kitsune-restore <snapshot-id>
```
Brings back soju's database and logs and Miniflux's database. Until this (or
`kitsune-restore --fresh`) has run, the nightly backup refuses to run, so a
fresh VM cannot push an empty snapshot over the real ones.

### 5. Cut over
1. Point the `kitsune.prateekganguli.com` A record at the new IP (lower its
   TTL a day ahead if you can). Shut the old VM's services down if it still runs.
2. Get the real certificate: `ssh root@<ip> systemctl start acme-kitsune.prateekganguli.com`
3. Serial console password for root: `ssh -t root@kitsune.prateekganguli.com passwd`
4. Terminate the old instance once happy (Always Free allows two Micros at a time).

### 6. Check
```sh
ssh root@kitsune.prateekganguli.com 'systemctl --failed; free -m'
ssh root@kitsune.prateekganguli.com 'systemctl start restic-backups-oci && restic-oci snapshots'
ssh root@kitsune.prateekganguli.com systemctl start notify-failure@test.service   # alert on the phone
```
Halloy shows Libera with history; Miniflux logs in; the ntfy app connects.

## Routine changes
Edit, commit, `nix run .#kitsune-deploy`.

## First install (from the Ubuntu VM with ZNC, 2026-12)

Done once; kept for reference. Same as above, except:

- Before step 2, make kitsune's host key and fill its secrets:
  ```sh
  nix run .#keys -- new-host kitsune
  sops secrets/kitsune.yaml        # replace every CHANGE-ME
  ```
  Commit. The OCI bucket (private) and Customer Secret Key (Profile > Customer
  secret keys) are made once in the console; the namespace is under Tenancy details.
- Instead of step 4 (nothing to restore yet), copy the ZNC logs in, then allow backups:
  ```sh
  ssh -o RemoteCommand=none -o RequestTTY=no kitsune 'sudo tar -C /var/lib/znc/users/pgan/moddata/log -cz libera' \
    | ssh root@<ip> 'd=/var/lib/private/soju/logs/pgan; mkdir -p $d && tar -C $d -xz \
        && chown -R --reference=/var/lib/private/soju /var/lib/private/soju/logs && systemctl restart soju'
  ssh root@<ip> kitsune-restore --fresh
  ```
- In step 5, also:
  - Forget the Ubuntu VM's host key: `ssh-keygen -R kitsune.prateekganguli.com`
  - Stop ZNC on the old VM, so soju gets the nick `pgan`: `sudo systemctl disable --now znc`
  - On lenowo, in `home/files/ssh/config.d/vps`, change `User=ubuntu` to `pganguli`.
- On the phone: ntfy app -> add server `https://kitsune.prateekganguli.com:8443`,
  user `pgan`, subscribe to `kitsune-alerts` and `kitsune-rss`. In Miniflux:
  Settings > Integrations > ntfy: URL `http://127.0.0.1:2586`, topic
  `kitsune-rss`, user `kitsune`.

## If something goes wrong
- **VM does not come back after nixos-infect**: serial console. If it is not
  worth debugging, terminate and recreate the instance (a few minutes).
- **`kitsune-deploy` runs out of memory on the VM**: it should not build
  there; check that it was run from lenowo, not on the VM.
- **"REMOTE HOST IDENTIFICATION HAS CHANGED"**: not expected; a recreated VM
  gets the same host key. Only on the first install (the Ubuntu VM had another
  key): `ssh-keygen -R kitsune.prateekganguli.com`.
- **A service has no secret** (`/run/secrets` empty, "failed to decrypt" in the
  deploy output): the VM's host key is not the one in `secrets/bootstrap.yaml`,
  or `.sops.yaml` has no `kitsune` recipient. See `secrets/README.md`.
- **A unit failed**: the phone gets a kitsune-alerts notification with its last
  log lines; full log with `journalctl -u <unit>`.
