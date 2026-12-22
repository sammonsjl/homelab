#!/usr/bin/env bash
# Build the rehearsal VM: Talos, Cilium, Argo CD. Needs libvirt, and this branch pushed.
set -euo pipefail
cd "$(dirname "$0")"
export PATH="$HOME/.local/bin:$PATH" LIBVIRT_DEFAULT_URI=qemu:///system
S=$HOME/.config/talos-lab; IP=192.168.122.10; mkdir -p -m 700 "$S"
export TALOSCONFIG=$S/talosconfig KUBECONFIG=$S/kubeconfig
ISO=/var/lib/libvirt/images/talos-v1.14.9.iso
[ -f $ISO ] || sudo curl -fLo $ISO https://github.com/siderolabs/talos/releases/download/v1.14.9/metal-amd64.iso
net=$(virsh net-dumpxml default)
grep -q 52:54:00:7a:10:10 <<<"$net" || virsh net-update default add ip-dhcp-host \
  "<host mac='52:54:00:7a:10:10' ip='$IP'/>" --live --config
# libvirt here writes the reservation readable by root only, and dnsmasq is not root.
sudo chmod 644 /var/lib/libvirt/dnsmasq/default.hostsfile /var/lib/libvirt/dnsmasq/default.addnhosts
sudo pkill -HUP -f 'dnsmasq.*dnsmasq/default.conf'
# Talos's ISO needs UEFI, with secure boot off.
virt-install --boot firmware=efi,firmware.feature0.name=secure-boot,firmware.feature0.enabled=no,hd,cdrom \
  --name talos-lab --memory 6144 --vcpus 4 --cpu host-passthrough \
  --disk size=30,bus=virtio --cdrom $ISO --os-variant linux2022 \
  --network network=default,mac=52:54:00:7a:10:10 --noautoconsole
[ -f $S/controlplane.yaml ] || talosctl gen config lab https://$IP:6443 \
  --config-patch @patch.yaml --config-patch @vm.yaml -o "$S"
until talosctl -n $IP -e $IP get disks --insecure >/dev/null 2>&1; do sleep 5; done
talosctl apply-config --insecure -n $IP -f $S/controlplane.yaml
talosctl config endpoint $IP; talosctl config node $IP
until talosctl bootstrap 2>/dev/null; do sleep 10; done
talosctl kubeconfig $KUBECONFIG --force
until kubectl get nodes >/dev/null 2>&1; do sleep 5; done
helm upgrade --install cilium cilium --repo https://helm.cilium.io --version 1.20.6 -n kube-system -f cilium-values.yaml
until [ -n "$(kubectl get nodes -o name)" ]; do sleep 5; done
kubectl wait node --all --for=condition=Ready --timeout=10m
helm upgrade --install argocd argo-cd --repo https://argoproj.github.io/argo-helm --version 10.20.13 \
  -n argocd --create-namespace -f argocd-values.yaml --wait --timeout 10m
kubectl create namespace ghost --dry-run=client -o yaml | kubectl apply -f -
kubectl -n ghost get secret ghost-db >/dev/null 2>&1 || kubectl -n ghost create secret generic ghost-db \
  --from-literal=password="$(openssl rand -hex 24)" --from-literal=root-password="$(openssl rand -hex 24)"
kubectl apply -f ../clusters/talos-lud/root.yaml
echo "Watch: KUBECONFIG=$KUBECONFIG kubectl -n argocd get applications -w"
