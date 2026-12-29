#!/usr/bin/env bash
# Lights the lamps in the AI Playground's model of lud from real health
# readings. Each question answers 1 for good and 0 for bad. A room with no
# answer is left out, and the game shows it as "no reading yet".
PROM=${PROM:-http://kps-prometheus.monitoring.svc:9090}
declare -A Q=(
  [argocd]='probe_success{instance="http://argocd-server.argocd.svc"}'
  [vault]='probe_success{instance=~".*:8200/.*"}'
  [pihole]='probe_success{instance="192.168.1.11:53"}'
  [cilium]='kube_daemonset_status_number_unavailable{daemonset="cilium"} == bool 0'
  [grafana]='kube_deployment_status_replicas_unavailable{namespace="monitoring",deployment=~".*grafana"} == bool 0'
  [neokube]='probe_success{instance="https://neokube.net/"}'
  [nas]='probe_success{instance="192.168.1.4:2049"}'
  [loki]='kube_statefulset_status_replicas_ready{namespace="monitoring",statefulset="loki"} >= bool 1'
  [uptime]='sum(kube_deployment_status_replicas_unavailable{namespace="uptime-kuma"}) == bool 0'
  [minecraft]='probe_success{instance="192.168.1.2:19132"}'
  [botw]='probe_success{instance="botw.minecraft.svc:19132"}'
  [talos]='min(kube_node_status_condition{condition="Ready",status="true"})'
)
while :; do
  out=''
  for room in "${!Q[@]}"; do
    v=$(curl -s -m 5 --data-urlencode "query=${Q[$room]}" "$PROM/api/v1/query" | jq -r '.data.result[0].value[1] // empty' 2>/dev/null)
    case $v in 1) out+=",\"$room\":true" ;; 0) out+=",\"$room\":false" ;; esac
  done
  [ -n "$out" ] && send-command "scriptevent pg:status {${out#,}}" >/dev/null
  [ -n "$ONCE" ] && { echo "{${out#,}}"; exit; }
  sleep 30
done
