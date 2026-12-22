#!/usr/bin/env bash
# Load a neokube.net backup into the cluster. Usage: [CLUSTER=lud] restore.sh <backup directory>
set -euo pipefail
B=$(cd "$1" && pwd)
export PATH="$HOME/.local/bin:$PATH" KUBECONFIG=${KUBECONFIG:-$HOME/.config/talos-${CLUSTER:-lab}/kubeconfig}
(cd "$B" && sha256sum -c SHA256SUMS)
k() { kubectl -n ghost "$@"; }
until k get sts/mysql >/dev/null 2>&1; do sleep 5; done   # Argo CD may not have made it yet
k rollout status sts/mysql --timeout=10m
k scale deploy/ghost --replicas=0
k wait --for=delete pod -l app.kubernetes.io/name=ghost --timeout=5m
k exec -i mysql-0 -- sh -c 'MYSQL_PWD=$MYSQL_ROOT_PASSWORD mysql -uroot ghost' < "$B/ghost-db.sql"
k exec -i mysql-0 -- sh < "$B/counts.sh" | diff "$B/counts.txt" - && echo "row counts match"
k apply -f - <<'POD'
apiVersion: v1
kind: Pod
metadata: {name: restore}
spec:
  securityContext: {runAsUser: 1000, runAsGroup: 1000, fsGroup: 1000}
  containers:
    - name: restore
      image: docker.io/library/ghost:6.70.0
      command: [sleep, "3600"]
      volumeMounts: [{name: content, mountPath: /content}]
  volumes:
    - name: content
      persistentVolumeClaim: {claimName: ghost-content}
POD
k wait pod/restore --for=condition=Ready --timeout=5m
k exec -i restore -- tar xzf - -C /content --strip-components=1 < "$B/content.tar.gz"
k delete pod restore --wait
k scale deploy/ghost --replicas=1
k rollout status deploy/ghost --timeout=10m
# The address can lag a few seconds behind the rollout.
ip=$(k get svc ghost -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
for i in $(seq 60); do curl -sf -o /dev/null "http://$ip/" && break; sleep 2; done
curl -sf -o /dev/null "http://$ip/" && echo "site answers on http://$ip/"
