#!/usr/bin/env bash
# Adds the add-on that makes Jim Bob huge and immortal to a world, and restarts
# the server. It redefines the iron golem (every golem in that world changes),
# starting from Mojang's published definition. Usage: ./jimbob-pack.sh [world]
set -euo pipefail
world=${1:-BOTW}
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
curl -sfo "$work/golem.json" https://raw.githubusercontent.com/Mojang/bedrock-samples/main/behavior_pack/entities/iron_golem.json
python3 -I - "$work" <<'PY'
import json, sys
d = sys.argv[1]
g = json.load(open(d + "/golem.json"))
e = g["minecraft:entity"]
e["components"]["minecraft:scale"] = {"value": 5}
e["components"]["minecraft:damage_sensor"] = {"triggers": [{"cause": "all", "deals_damage": "no"}]}
# nothing can hurt him, /kill included, so this is how he is sent home
e.setdefault("component_groups", {})["homelab:gone"] = {"minecraft:instant_despawn": {}}
e.setdefault("events", {})["homelab:leave"] = {"add": {"component_groups": ["homelab:gone"]}}
json.dump(g, open(d + "/iron_golem.json", "w"), indent=1)
json.dump({"format_version": 2,
           "header": {"name": "Jim Bob", "description": "A very large golem", "version": [1, 0, 0],
                      "uuid": "6f1c2b1e-4a0d-4d57-9a43-2f6d0a5b9c11", "min_engine_version": [1, 26, 20]},
           "modules": [{"type": "data", "version": [1, 0, 0], "uuid": "a2b7c9d4-7e15-4c3a-8b60-91d4f2e6a807"}]},
          open(d + "/manifest.json", "w"), indent=1)
PY
in_pod() { kubectl -n minecraft exec -i deploy/bedrock -c server -- sh -c "$1"; }
pack="/data/worlds/$world/behavior_packs/jimbob"
in_pod "mkdir -p '$pack/entities'"
in_pod "cat > '$pack/manifest.json'" < "$work/manifest.json"
in_pod "cat > '$pack/entities/iron_golem.json'" < "$work/iron_golem.json"
in_pod "cat '/data/worlds/$world/world_behavior_packs.json'" > "$work/list.json"
python3 -I - "$work/list.json" <<'PY'
import json, sys
p = sys.argv[1]
l = [x for x in json.load(open(p)) if x["pack_id"] != "6f1c2b1e-4a0d-4d57-9a43-2f6d0a5b9c11"]
json.dump(l + [{"pack_id": "6f1c2b1e-4a0d-4d57-9a43-2f6d0a5b9c11", "version": [1, 0, 0]}], open(p, "w"), indent=1)
PY
in_pod "cat > '/data/worlds/$world/world_behavior_packs.json'" < "$work/list.json"
kubectl -n minecraft rollout restart deploy/bedrock
kubectl -n minecraft rollout status deploy/bedrock --timeout=10m
