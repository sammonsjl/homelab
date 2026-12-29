#!/usr/bin/env bash
# Copies the world to the NAS at $BACKUP_AT (04:00 if unset), and keeps 14 copies. "backup.sh now"
# makes one straight away. The server is stopped while the copy is made, which
# takes a few minutes: copies of a running world kept changing under tar.
# While /control/hold exists, the server container waits before starting again.
set -uo pipefail

running() {
  [ -n "$(find /proc -mindepth 2 -maxdepth 2 -name exe -lname '/data/bedrock_server-*' -print -quit 2>/dev/null)" ]
}

copy() {
  send-command stop || return 1
  for _ in $(seq 60); do
    running || break
    sleep 2
  done
  running && { echo "server did not stop"; return 1; }
  tar czf "/backups/.partial-$1" -C /data worlds config allowlist.json permissions.json
}

backup() {
  exec 9>/control/lock
  flock -n 9 || { echo "a backup is already running"; return 1; }
  name=$(date -u +%Y%m%d-%H%M%SZ)
  # Start the server again even if this run is cut off part way through.
  trap 'rm -f /control/hold' EXIT
  touch /control/hold
  copy "$name"
  result=$?
  rm -f /control/hold
  [ $result = 0 ] && gzip -t "/backups/.partial-$name" || return 1
  mv "/backups/.partial-$name" "/backups/$name.tar.gz"
  echo "saved $name.tar.gz: $(du -h "/backups/$name.tar.gz" | cut -f1)"
  ls -1 /backups/2???????-??????Z.tar.gz | sort -r | tail -n +15 | xargs -r rm -f --
}

[ "${1:-}" = now ] && { backup; exit; }
rm -f /control/hold
while true; do
  sleep $(( $(date -d "tomorrow ${BACKUP_AT:-04:00}" +%s) - $(date +%s) ))
  # A subshell, so the lock is let go after each run.
  (backup) || echo "BACKUP FAILED"
done
