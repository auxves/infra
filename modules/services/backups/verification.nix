{ ... }: {
  flake.modules.nixos.tide = { config, pkgs, ... }: {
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
      wants = [
        "network-online.target"
        "zfs-canary.service"
      ];
      after = [
        "network-online.target"
        "zfs-canary.service"
      ];
      startAt = "Sun *-*-* 04:00:00";
      serviceConfig.Type = "oneshot";
      serviceConfig.TimeoutStartSec = 1800;
      serviceConfig.LogExtraFields = [ "ALLOY_ENABLE=true" ];
      path = with pkgs; [
        coreutils
        gnugrep
        openssh
        python3
        zfs
      ];
      script = ''
        scratch=storage/drill
        root=/storage/drill
        key=${config.sops.secrets."syncoid/ssh".path}
        now=$(date +%s)
        failures=0
        snapshot=
        age=0
        verified_files=0
        datasets_checked=0

        report() {
          echo "zfs-drill: FAILED stage=$1 detail=$2" >&2
          failures=1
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

        restore() {
          listing=$(remote "zfs list -Hp -t snapshot -o name,creation -p -s creation -d 1 backups/tide/canary" | tail -n 1)
          snapshot=$(printf '%s' "$listing" | cut -f1)
          creation=$(printf '%s' "$listing" | cut -f2)
          if [ -z "$snapshot" ] || [ -z "$creation" ]; then
            report snapshot-list "no canary snapshot found on harpy"
            return
          fi

          age=$((now - creation))
          if [ "$age" -gt 172800 ]; then
            report freshness "newest snapshot $snapshot is $((age / 3600))h old, limit 48h, syncoid replication is stale"
          fi

          if ! remote "zfs send -w $snapshot" | zfs receive -o syncoid:sync=false -u "$scratch"; then
            report receive "zfs receive failed for $snapshot"
            return
          fi

          if ! zfs load-key -L file:///root/storage.key "$scratch"; then
            report load-key "could not load the key for $scratch"
            return
          fi

          if ! zfs mount "$scratch"; then
            report mount "could not mount $scratch"
            return
          fi

          if [ ! -f "$root/manifest.sha256" ]; then
            report manifest "manifest.sha256 missing in the received snapshot"
            return
          fi

          if ! (cd "$root" && sha256sum -c manifest.sha256); then
            report verify "checksum verification failed for $snapshot"
            return
          fi

          verified_files=$(grep -c . "$root/manifest.sha256")
        }

        sweep() {
          local_file=$(mktemp)
          remote_file=$(mktemp)

          if ! zfs list -Hp -o name,creation,syncoid:sync -r storage > "$local_file"; then
            report dataset-list "could not list datasets on tide"
            rm -f "$local_file" "$remote_file"
            return
          fi

          if ! remote "zfs list -Hp -t snapshot -o name,creation -p -r backups/tide" > "$remote_file"; then
            report dataset-freshness "could not list snapshots on harpy"
            rm -f "$local_file" "$remote_file"
            return
          fi

          datasets_checked=$(python3 - "$now" "$local_file" "$remote_file" <<'PYEOF'
        import sys

        now = int(sys.argv[1])
        limit = 172800

        newest = {}
        with open(sys.argv[3]) as handle:
            for line in handle:
                parts = line.rstrip("\n").split("\t")
                if len(parts) != 2:
                    continue
                dataset = parts[0].split("@", 1)[0]
                creation = int(parts[1])
                if creation > newest.get(dataset, 0):
                    newest[dataset] = creation

        checked = 0
        bad = []
        with open(sys.argv[2]) as handle:
            for line in handle:
                parts = line.rstrip("\n").split("\t")
                if len(parts) != 3:
                    continue
                name, creation, sync = parts
                if sync == "false":
                    continue
                if name == "storage/drill" or name.startswith("storage/drill/"):
                    continue
                target = "backups/tide" + name[len("storage"):]
                snapshot = newest.get(target)
                if snapshot is None:
                    if now - int(creation) <= limit:
                        continue
                    bad.append(f"{name} has no snapshot on harpy at {target}")
                elif now - snapshot > limit:
                    bad.append(
                        f"{name} newest snapshot on harpy is {(now - snapshot) // 3600}h old, limit 48h"
                    )
                checked += 1

        for detail in bad:
            print(
                f"zfs-drill: FAILED stage=dataset-freshness detail={detail}",
                file=sys.stderr,
            )
        print(checked)
        sys.exit(1 if bad else 0)
        PYEOF
          ) || failures=1

          rm -f "$local_file" "$remote_file"
        }

        restore
        sweep

        if [ "$failures" -ne 0 ]; then
          exit 1
        fi

        echo "zfs-drill: success snapshot=$snapshot age_hours=$((age / 3600)) verified_files=$verified_files datasets_checked=$datasets_checked"
      '';
    };

    systemd.timers.zfs-drill.timerConfig.Persistent = true;
  };
}
