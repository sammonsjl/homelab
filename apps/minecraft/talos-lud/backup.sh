#!/usr/bin/env bash
# Copies the world to the NAS at 04:00, and keeps 14 copies. "backup.sh now"
# makes one straight away. The server holds its writes while the copy is made.
set -uo pipefail

backup() {
  name=$(date -u +%Y%m%d-%H%M%SZ)
  send-command save hold || return 1
  sleep 30
  tar czf "/backups/.partial-$name" -C /data worlds config allowlist.json permissions.json
  result=$?
  send-command save resume
  [ $result = 0 ] && gzip -t "/backups/.partial-$name" || return 1
  mv "/backups/.partial-$name" "/backups/$name.tar.gz"
  echo "saved $name.tar.gz: $(du -h "/backups/$name.tar.gz" | cut -f1)"
  ls -1 /backups/2???????-??????Z.tar.gz | sort -r | tail -n +15 | xargs -r rm -f --
}

[ "${1:-}" = now ] && { backup; exit; }
while true; do
  sleep $(( $(date -d 'tomorrow 04:00' +%s) - $(date +%s) ))
  backup || echo "BACKUP FAILED"
done
