#!/usr/bin/env bash
# Install Talos on lud. THIS ERASES lud's DISK.
# First boot lud from the Talos USB stick (Secure Boot off). Usage: install-lud.sh <address it shows>
set -euo pipefail
cd "$(dirname "$0")"
export PATH="$HOME/.local/bin:$PATH"
NOW=$1 IP=192.168.1.2 S=$HOME/.config/talos-lud; mkdir -p -m 700 "$S"
export TALOSCONFIG=$S/talosconfig
talosctl -n $NOW -e $NOW get disks --insecure
read -rp "Type 'erase lud' to wipe the disk above and install: " a; [ "$a" = "erase lud" ]
[ -f $S/controlplane.yaml ] || talosctl gen config --kubernetes-version 1.37.4 lud https://$IP:6443 \
  --config-patch @patch.yaml --config-patch @lud.yaml -o "$S"
talosctl apply-config --insecure -n $NOW -f $S/controlplane.yaml
./finish.sh lud $IP
