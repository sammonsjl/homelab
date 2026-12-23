#!/usr/bin/env bash
# Adds the add-ons that make Jim Bob huge, immortal and shaped like the Claude
# Code critter to a world, and restarts the server (unless RESTART=0). It redefines the iron golem (every golem in that world changes),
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
# His looks: a resource pack the console downloads when it joins.
python3 -I - "$work/look" <<'PY'
import json, os, struct, sys, zlib
d = sys.argv[1]
def put(path, data):
    f = os.path.join(d, path); os.makedirs(os.path.dirname(f), exist_ok=True)
    open(f, "wb").write(data if isinstance(data, bytes) else json.dumps(data, indent=1).encode())
# 16x16 texture: left half orange, right half near black
rows = b"".join(b"\0" + bytes((217, 119, 87, 255)) * 8 + bytes((25, 20, 18, 255)) * 8 for _ in range(16))
def chunk(t, b): return struct.pack(">I", len(b)) + t + b + struct.pack(">I", zlib.crc32(t + b))
put("textures/entity/jimbob.png", b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 16, 16, 8, 6, 0, 0, 0))
    + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))
def cube(x, y, z, w, h, depth, u=1):
    face = {"uv": [u, 1], "uv_size": [4, 4]}
    return {"origin": [x, y, z], "size": [w, h, depth], "uv": {f: face for f in ("north", "south", "east", "west", "up", "down")}}
cubes = [cube(-14, 9, -7, 28, 22, 14),                                  # body
         cube(-19, 15, -3, 5, 7, 6), cube(14, 15, -3, 5, 7, 6),          # arms
         cube(-9, 20, -7.4, 3, 7, 0.4, 9), cube(6, 20, -7.4, 3, 7, 0.4, 9)]  # eyes
cubes += [cube(x, 0, z, 3, 9, 4) for x in (-13, -7, 4, 10) for z in (-2,)]   # legs
put("models/entity/jimbob.geo.json", {"format_version": "1.12.0", "minecraft:geometry": [{
    "description": {"identifier": "geometry.jimbob", "texture_width": 16, "texture_height": 16,
                    "visible_bounds_width": 16, "visible_bounds_height": 16, "visible_bounds_offset": [0, 5, 0]},
    "bones": [{"name": "body", "pivot": [0, 0, 0], "cubes": cubes}]}]})
put("entity/iron_golem.entity.json", {"format_version": "1.10.0", "minecraft:client_entity": {"description": {
    "identifier": "minecraft:iron_golem", "materials": {"default": "entity"},
    "textures": {"default": "textures/entity/jimbob"}, "geometry": {"default": "geometry.jimbob"},
    "render_controllers": ["controller.render.default"]}}})
put("manifest.json", {"format_version": 2,
    "header": {"name": "Jim Bob look", "description": "Jim Bob as the Claude Code critter", "version": [1, 0, 1],
               "uuid": "c3d8e1a2-5b6f-4f0a-9c2d-7e4a1b8f3d55", "min_engine_version": [1, 26, 20]},
    "modules": [{"type": "resources", "version": [1, 0, 0], "uuid": "d91f4b6c-2a37-45e8-a1c9-0f5e8d7b6a42"}]})
PY
# VOICE=file.ogg adds a spoken line, played with "playsound homelab.voice".
if [ -n "${VOICE:-}" ]; then
  mkdir -p "$work/look/sounds/homelab"; cp "$VOICE" "$work/look/sounds/homelab/voice.ogg"
  printf '%s' '{"format_version":"1.14.0","sound_definitions":{"homelab.voice":{"category":"neutral","sounds":[{"name":"sounds/homelab/voice","volume":1.0}]}}}' > "$work/look/sounds/sound_definitions.json"
fi
look="/data/worlds/$world/resource_packs/jimbob"
tar -C "$work/look" -cf - . | in_pod "rm -rf '$look' && mkdir -p '$look' && tar -C '$look' -xf - --no-same-owner"
in_pod "cat '/data/worlds/$world/world_resource_packs.json'" > "$work/res.json"
python3 -I - "$work/res.json" <<'PY'
import json, sys
p = sys.argv[1]
i = "c3d8e1a2-5b6f-4f0a-9c2d-7e4a1b8f3d55"
l = [x for x in json.load(open(p)) if x["pack_id"] != i]
json.dump([{"pack_id": i, "version": [1, 0, 1]}] + l, open(p, "w"), indent=1)
PY
in_pod "cat > '/data/worlds/$world/world_resource_packs.json'" < "$work/res.json"
[ "${RESTART:-1}" = 0 ] && exit 0
kubectl -n minecraft rollout restart deploy/bedrock
kubectl -n minecraft rollout status deploy/bedrock --timeout=10m
