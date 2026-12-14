# Nightly encrypted backups with restic to OCI Object Storage (Always Free:
# 20 GB; this is well under 100 MB). Failures go to ntfy (kitsune-alerts).
#
# Backed up: Miniflux's database (pg_dump), soju's database and logs. Not the
# secrets: they are in this repo (secrets/kitsune.yaml).
#
# Secrets (secrets/kitsune.yaml):
#   restic-repository   s3:https://<namespace>.compat.objectstorage.us-ashburn-1.oraclecloud.com/<bucket>
#                       (namespace: OCI console > Tenancy details; make a private bucket first)
#   restic-password     the repository's encryption password. Without it the backups are unreadable.
#   oci-s3-key-id       an OCI "Customer Secret Key" (Profile > Customer secret keys):
#   oci-s3-secret       access key and secret (no ' or \)
#
# Restore on a recreated VM: "kitsune-restore" (below; see README.md).
#
# Guard: backups refuse to run until /var/lib/kitsune/data-ready exists, so a freshly recreated
# VM cannot push an empty "latest" snapshot before its data is restored.
# kitsune-restore creates it; on a first-ever install: kitsune-restore --fresh
{ config, lib, pkgs, ... }:
let
  stage = "/var/backup/kitsune";      # consistent copies of the live databases
  sojuDir = "/var/lib/private/soju";  # soju runs as a dynamic user
  ready = "/var/lib/kitsune/data-ready";

  restore = pkgs.writeShellApplication {
    name = "kitsune-restore";
    runtimeInputs = with pkgs; [ coreutils util-linux config.services.postgresql.package config.systemd.package ];
    text = ''
      restic=/run/current-system/sw/bin/restic-oci
      if [ "''${1:-}" = --fresh ]; then
        # First-ever install: nothing to restore, allow backups from now on
        mkdir -p "$(dirname ${ready})"; touch ${ready}
        echo "Marked as a fresh install; nightly backups are enabled."
        exit 0
      fi
      snapshot=''${1:-latest}

      "$restic" snapshots --latest 3
      echo "This replaces soju's and Miniflux's data on this VM with snapshot '$snapshot'."
      read -rp "Type yes to continue: " answer
      [ "$answer" = yes ] || exit 1

      tmp=$(mktemp -d)
      trap 'rm -rf "$tmp"' EXIT
      "$restic" restore "$snapshot" --target "$tmp" \
        --include ${stage} --include ${sojuDir}/logs

      systemctl stop soju-setup.service soju.service miniflux.service

      # soju: database and logs, owned by soju's dynamic user (the state dir's owner)
      rm -rf ${sojuDir}/logs ${sojuDir}/soju.db ${sojuDir}/soju.db-wal ${sojuDir}/soju.db-shm
      cp -a "$tmp${sojuDir}/logs" ${sojuDir}/
      install -m 600 "$tmp${stage}/soju.db" ${sojuDir}/soju.db
      chown -R --reference=${sojuDir} ${sojuDir}

      # Miniflux: replace the (empty) database's contents with the dump
      runuser -u postgres -- pg_restore --clean --if-exists --single-transaction \
        -d miniflux "$tmp${stage}/miniflux.dump"

      systemctl start soju.service miniflux.service   # soju-setup follows soju
      mkdir -p "$(dirname ${ready})"; touch ${ready}
      echo "Restored. Nightly backups are enabled."
    '';
  };
in {
  environment.systemPackages = [ restore ];

  services.restic.backups.oci = {
    initialize = true;   # creates the repository on the first run
    repositoryFile = config.sops.secrets.restic-repository.path;
    passwordFile = config.sops.secrets.restic-password.path;
    environmentFile = config.sops.templates.restic-env.path;
    extraOptions = [
      "s3.bucket-lookup=path"      # OCI's S3 API wants path-style URLs
      "s3.region=us-ashburn-1"
    ];
    createWrapper = true;   # "restic-oci" command with all of the above, for restores

    backupPrepareCommand = ''
      set -eu
      if [ ! -e ${ready} ]; then
        echo "Refusing to back up: data not restored yet. Run kitsune-restore (or kitsune-restore --fresh)." >&2
        exit 1
      fi
      umask 077
      mkdir -p ${stage}
      # Miniflux: custom-format dump (compressed; restore with pg_restore)
      ${pkgs.util-linux}/bin/runuser -u postgres -- \
        ${config.services.postgresql.package}/bin/pg_dump -Fc miniflux > ${stage}/miniflux.dump
      # soju: SQLite's online backup, safe while soju writes to it
      ${pkgs.sqlite}/bin/sqlite3 ${sojuDir}/soju.db ".timeout 10000" ".backup ${stage}/soju.db"
    '';
    paths = [ stage "${sojuDir}/logs" ];

    # Few, small runs: well inside the free tier's monthly API request limit
    timerConfig = {
      OnCalendar = "04:00";
      RandomizedDelaySec = "30m";
      Persistent = true;   # catch up after downtime
    };
    pruneOpts = [ "--keep-daily 7" "--keep-weekly 4" "--keep-monthly 6" ];
  };

  # Each run reads these fresh: no restarts needed
  sops.secrets = {
    restic-repository = { };
    restic-password = { };
    oci-s3-key-id = { };
    oci-s3-secret = { };
  };
  sops.templates.restic-env.content = ''
    AWS_ACCESS_KEY_ID='${config.sops.placeholder.oci-s3-key-id}'
    AWS_SECRET_ACCESS_KEY='${config.sops.placeholder.oci-s3-secret}'
  '';

  systemd.services.restic-backups-oci = {
    onFailure = [ "notify-failure@%n.service" ];
    environment.GOGC = "20";   # less Go heap growth: smaller memory peak on 1 GB
    serviceConfig = {
      CPUSchedulingPolicy = "idle";
      IOSchedulingClass = "idle";
    };
  };
}
