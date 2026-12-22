#!/usr/bin/env bash
# Build the rehearsal VM: Talos, Cilium, Argo CD. Needs libvirt, and this branch pushed.
set -euo pipefail
cd "$(dirname "$0")"
export PATH="$HOME/.local/bin:$PATH" LIBVIRT_DEFAULT_URI=qemu:///system
S=$HOME/.config/talos-lab; IP=192.168.122.10; mkdir -p -m 700 "$S"
export TALOSCONFIG=$S/talosconfig KUBECONFIG=$S/kubeconfig
ISO=/var/lib/libvirt/images/talos-v1.14.9-secureboot.iso
[ -f $ISO ] || sudo curl -fLo $ISO https://factory.talos.dev/image/376567988ad370138ad8b2698212367b8edcb69b5fd68c80be1f2ec7d603b4ba/v1.14.9/metal-amd64-secureboot.iso
net=$(virsh net-dumpxml default)
grep -q 52:54:00:7a:10:10 <<<"$net" || virsh net-update default add ip-dhcp-host \
  "<host mac='52:54:00:7a:10:10' ip='$IP'/>" --live --config
# libvirt here writes the reservation readable by root only, and dnsmasq is not root.
sudo chmod 644 /var/lib/libvirt/dnsmasq/default.hostsfile /var/lib/libvirt/dnsmasq/default.addnhosts
sudo pkill -HUP -f 'dnsmasq.*dnsmasq/default.conf'
# UEFI with Secure Boot and no keys enrolled (setup mode): the ISO enrolls Talos's. A TPM for the disk.
virt-install --boot firmware=efi,firmware.feature0.name=secure-boot,firmware.feature0.enabled=yes,firmware.feature1.name=enrolled-keys,firmware.feature1.enabled=no,hd,cdrom \
  --machine q35 --features smm=on --tpm emulator,model=tpm-crb,version=2.0 \
  --name talos-lab --memory 6144 --vcpus 4 --cpu host-passthrough \
  --disk size=30,bus=virtio --import --disk path=$ISO,device=cdrom --os-variant linux2022 \
  --network network=default,mac=52:54:00:7a:10:10 --noautoconsole
[ -f $S/controlplane.yaml ] || talosctl gen config --kubernetes-version 1.37.4 lab https://$IP:6443 \
  --config-patch @patch.yaml --config-patch @vm.yaml -o "$S"
until talosctl -n $IP -e $IP get disks --insecure >/dev/null 2>&1; do sleep 5; done
talosctl apply-config --insecure -n $IP -f $S/controlplane.yaml
./finish.sh lab $IP
