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
# A shutdown leaves finished pods behind; they never go away on their own.
k delete pod -l app.kubernetes.io/name=ghost --field-selector=status.phase!=Running
k wait --for=delete pod -l app.kubernetes.io/name=ghost --timeout=5m
k exec -i mysql-0 -- sh -c 'MYSQL_PWD=$MYSQL_ROOT_PASSWORD mysql -uroot ghost' < "$B/ghost-db.sql"
k exec -i mysql-0 -- sh < "$B/counts.sh" | diff "$B/counts.txt" - && echo "row counts match"
# The claim Ghost really uses: on the NAS on lud, on the local disk on the test VM.
claim=$(k get deploy ghost -o jsonpath='{.spec.template.spec.volumes[0].persistentVolumeClaim.claimName}')
k apply -f - <<POD
apiVersion: v1
kind: Pod
metadata: {name: restore}
spec:
  securityContext: {runAsUser: 1000, runAsGroup: 1000, fsGroup: 1000}
  containers:
    - name: restore
      image: docker.io/library/ghost:6.85.0
      command: [sleep, "3600"]
      volumeMounts: [{name: content, mountPath: /content}]
  volumes:
    - name: content
      persistentVolumeClaim: {claimName: $claim}
POD
k wait pod/restore --for=condition=Ready --timeout=5m
k exec -i restore -- tar xzf - -C /content --strip-components=1 < "$B/content.tar.gz"
k delete pod restore --wait
k scale deploy/ghost --replicas=1
k rollout status deploy/ghost --timeout=10m
# Ask Ghost itself, from inside the pod, as the proxy in front of it would.
k exec deploy/ghost -- node -e "require('http').get({port:2368,path:'/',headers:{'x-forwarded-proto':'https'}},r=>process.exit(r.statusCode<400?0:1))" && echo "site answers"
