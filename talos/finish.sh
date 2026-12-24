#!/usr/bin/env bash
# After the machine config is applied: bootstrap, Cilium, Argo CD. Usage: finish.sh <lab|lud> <ip>
set -euo pipefail
cd "$(dirname "$0")"
export PATH="$HOME/.local/bin:$PATH"
ENV=$1 IP=$2 S=$HOME/.config/talos-$1
export TALOSCONFIG=$S/talosconfig KUBECONFIG=$S/kubeconfig
talosctl config endpoint $IP; talosctl config node $IP
until talosctl bootstrap 2>/dev/null; do sleep 10; done
talosctl kubeconfig $KUBECONFIG --force
until kubectl get nodes >/dev/null 2>&1; do sleep 5; done
# Cilium's gateway needs the CRDs to be there when it starts.
kubectl apply --server-side -k ../infrastructure/talos/gateway-api
helm upgrade --install cilium cilium --repo https://helm.cilium.io --version 1.20.6 -n kube-system -f cilium-values.yaml
until [ -n "$(kubectl get nodes -o name)" ]; do sleep 5; done
kubectl wait node --all --for=condition=Ready --timeout=10m
helm upgrade --install argocd argo-cd --repo https://argoproj.github.io/argo-helm --version 10.20.14 \
  -n argocd --create-namespace -f argocd-values.yaml --wait --timeout 10m
kubectl create namespace ghost --dry-run=client -o yaml | kubectl apply -f -
kubectl -n ghost get secret ghost-db >/dev/null 2>&1 || kubectl -n ghost create secret generic ghost-db \
  --from-literal=password="$(openssl rand -hex 24)" --from-literal=root-password="$(openssl rand -hex 24)"
kubectl apply -f ../clusters/talos-$ENV/root.yaml
echo "Watch: KUBECONFIG=$KUBECONFIG kubectl -n argocd get applications -w"
