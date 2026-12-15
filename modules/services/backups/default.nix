{ ... }: {
  flake.modules.nixos.tide = { config, pkgs, ... }: {
    services.zfs = {
      autoScrub.enable = true;
      trim.enable = true;
    };

    services.sanoid = {
      enable = true;

      interval = "*:0/15";

      datasets = {
        storage = {
          useTemplate = [ "data" ];
          recursive = true;
        };
      };

      templates.data = {
        autosnap = true;
        autoprune = true;
        hourly = 12;
        daily = 6;
        weekly = 3;
        monthly = 2;
      };
    };

    sops.secrets."syncoid/ssh" = {
      owner = "syncoid";
      group = "syncoid";
      mode = "0400";
    };

    services.syncoid = {
      enable = true;
      interval = "daily";
      sshKey = config.sops.secrets."syncoid/ssh".path;

      commands = {
        storage = {
          target = "tide@harpy:backups/tide";
          recursive = true;
          sendOptions = "w p";
          extraArgs = [ "--exclude-snaps=autosnap" "--no-stream" ];
        };
      };

      # Enable log scraping
      service.serviceConfig.LogExtraFields = [ "ALLOY_ENABLE=true" ];
    };

    systemd.services.zfs-canary = {
      after = [ "zfs-mount.service" ];
      serviceConfig.Type = "oneshot";
      serviceConfig.TimeoutStartSec = 600;
      serviceConfig.LogExtraFields = [ "ALLOY_ENABLE=true" ];
      path = with pkgs; [
        coreutils
        gnugrep
        python3
        zfs
      ];
      script = ''
        dataset=storage/canary
        root=/storage/canary

        fail() {
          echo "zfs-canary: FAILED stage=$1 detail=$2" >&2
          exit 1
        }

        if ! zfs list "$dataset" >/dev/null 2>&1; then
          zfs create "$dataset" || fail create "zfs create $dataset failed"
        fi

        mounted=$(zfs get -Hp -o value mounted "$dataset") || fail mount-check "could not read the mounted property of $dataset"
        if [ "$mounted" != yes ]; then
          zfs mount "$dataset" || fail mount "could not mount $dataset"
        fi

        if [ -f "$root/manifest.sha256" ] && (cd "$root" && sha256sum -c manifest.sha256 >/dev/null 2>&1); then
          echo "zfs-canary: ok files=$(grep -c . "$root/manifest.sha256")"
          exit 0
        fi

        python3 - "$root" <<'PYEOF' || fail generate "python generation failed"
        import hashlib
        import os
        import sys

        root = sys.argv[1]
        seed = "auxves-zfs-canary-v1"
        files = [
            ("data/a.bin", 4194304),
            ("data/nested/b.bin", 4194304),
            ("data/nested/deep/c.bin", 2097152),
            ("d.txt", 1048576),
        ]

        lines = []
        for rel, size in files:
            block = hashlib.sha256(f"{seed}:{rel}".encode()).hexdigest().encode()
            data = bytearray()
            while len(data) < size:
                data += block
                block = hashlib.sha256(block).hexdigest().encode()
            data = bytes(data[:size])
            dest = os.path.join(root, rel)
            os.makedirs(os.path.dirname(dest), exist_ok=True)
            with open(dest + ".tmp", "wb") as handle:
                handle.write(data)
            os.rename(dest + ".tmp", dest)
            lines.append(f"{hashlib.sha256(data).hexdigest()}  {rel}")

        with open(os.path.join(root, "manifest.sha256.tmp"), "w") as handle:
            handle.write("\n".join(sorted(lines)) + "\n")
        os.rename(
            os.path.join(root, "manifest.sha256.tmp"),
            os.path.join(root, "manifest.sha256"),
        )
        PYEOF

        (cd "$root" && sha256sum -c manifest.sha256 >/dev/null) || fail verify "generated content does not verify"
        echo "zfs-canary: regenerated files=$(grep -c . "$root/manifest.sha256")"
      '';
    };

    systemd.services.zfs-drill = {
      requires = [ "zfs-canary.service" ];
      wants = [ "network-online.target" ];
      after = [
        "network-online.target"
        "zfs-canary.service"
      ];
      startAt = "*-*-01 04:00:00";
      serviceConfig.Type = "oneshot";
      serviceConfig.TimeoutStartSec = 1800;
      serviceConfig.LogExtraFields = [ "ALLOY_ENABLE=true" ];
      path = with pkgs; [
        coreutils
        gnugrep
        openssh
        zfs
      ];
      script = ''
        scratch=storage/drill
        root=/storage/drill
        key=${config.sops.secrets."syncoid/ssh".path}

        fail() {
          echo "zfs-drill: FAILED stage=$1 detail=$2" >&2
          exit 1
        }

        cleanup() {
          zfs umount "$scratch" >/dev/null 2>&1 || true
          zfs destroy -r "$scratch" >/dev/null 2>&1 || true
        }
        trap cleanup EXIT
        cleanup

        remote() {
          ssh -i "$key" -o BatchMode=yes -o StrictHostKeyChecking=accept-new tide@harpy "$1"
        }

        listing=$(remote "zfs list -Hp -t snapshot -o name,creation -p -s creation -d 1 backups/tide/canary" | tail -n 1)
        snapshot=$(printf '%s' "$listing" | cut -f1)
        creation=$(printf '%s' "$listing" | cut -f2)
        if [ -z "$snapshot" ] || [ -z "$creation" ]; then
          fail snapshot-list "no canary snapshot found on harpy"
        fi

        age=$(( $(date +%s) - creation ))
        if [ "$age" -gt 172800 ]; then
          fail freshness "newest snapshot $snapshot is $((age / 3600))h old, limit 48h, syncoid replication is stale"
        fi

        remote "zfs send -w $snapshot" | zfs receive -o syncoid:sync=false -u "$scratch" || fail receive "zfs receive failed for $snapshot"

        zfs load-key -L file:///root/storage.key "$scratch" || fail load-key "could not load the key for $scratch"
        zfs mount "$scratch" || fail mount "could not mount $scratch"

        if [ ! -f "$root/manifest.sha256" ]; then
          fail manifest "manifest.sha256 missing in the received snapshot"
        fi

        (cd "$root" && sha256sum -c manifest.sha256) || fail verify "checksum verification failed for $snapshot"

        echo "zfs-drill: success snapshot=$snapshot age_hours=$((age / 3600)) verified_files=$(grep -c . "$root/manifest.sha256")"
      '';
    };

    systemd.timers.zfs-drill.timerConfig.Persistent = true;
  };

  flake.modules.nixos.harpy = { pkgs, ... }: {
    services.zfs = {
      autoScrub.enable = true;
      trim.enable = true;
    };

    users.groups.syncoid = { };

    users.users.tide = {
      isNormalUser = true;
      group = "syncoid";
      home = "/home/tide";
      openssh.authorizedKeys.keys = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHXrz2geCofvG1mAsSrYw+JG4XVTdLgNP2yuHVqXCiRy syncoid@tide" ];

      packages = with pkgs; [
        lzop
        mbuffer
      ];
    };

    systemd.services.allow-remote-users = {
      after = [ "zfs.target" ];
      wantedBy = [ "multi-user.target" ];
      path = [ pkgs.zfs ];

      script =
        let
          perms = builtins.concatStringsSep "," [
            "change-key"
            "compression"
            "create"
            "mount"
            "mountpoint"
            "receive"
            "send"
            "rollback"
            "destroy"

            # dataset properties
            "sharenfs"
            "aclmode"
            "aclinherit"
          ];
        in
        ''
          zfs allow tide ${perms} backups/tide 
        '';
    };
  };
}
