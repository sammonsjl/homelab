#!/usr/bin/env bash
# Jim Bob: a giant golem (run jimbob-pack.sh first) who follows the player and puts up random little builds.
# He is reckless on purpose: he builds over what is there, then blows it up.
# Reset the world from its .mcworld file to undo him.
#
#   ./jimbob.sh [minutes]   start (default 60); runs inside the server's pod
#   ./jimbob.sh stop        stop, and send Jim Bob home
set -euo pipefail
in_pod() { kubectl -n minecraft exec -i deploy/bedrock -c backup -- bash "$@"; }
stop='for p in /proc/[0-9]*; do case "$(tr "\0" " " < $p/cmdline 2>/dev/null)" in "bash /tmp/jimbob-loop.sh"*) kill ${p#/proc/};; esac; done 2>/dev/null; true'
if [ "${1:-}" = stop ]; then
  in_pod -c "$stop; send-command 'event entity @e[name=\"Jim Bob\"] homelab:leave'"; exit
fi
in_pod -c "$stop"
in_pod -c 'cat > /tmp/jimbob-loop.sh' <<'LOOP'
c() { send-command "$@" >/dev/null; sleep 0.2; }
J='@e[name="Jim Bob"]'
# put DX DY DZ DX2 DY2 DZ2 BLOCK: fill, relative to Jim Bob. It replaces whatever is there.
put() { c "execute at $J run fill ~$1 ~$2 ~$3 ~$4 ~$5 ~$6 $7"; }
say() { c "tellraw @a {\"rawtext\":[{\"text\":\"§e<Jim Bob> §r$1\"}]}"; }
hut() {
  put 3 0 3 7 2 3 oak_planks; put 3 0 7 7 2 7 oak_planks; put 3 0 4 3 2 6 oak_planks
  put 7 0 4 7 2 4 oak_planks; put 7 0 6 7 2 6 oak_planks; put 7 2 5 7 2 5 oak_planks
  put 3 3 3 7 3 7 spruce_planks; put 5 4 5 5 4 5 lantern; say "Built you a house. No refunds."; }
tower() {
  put 4 0 4 6 7 6 cobblestone; put 3 8 3 7 8 7 stone_bricks; put 5 9 5 5 9 5 glowstone
  say "A tower! I do not know why either."; }
pyramid() {
  for i in 0 1 2 3; do put $((3+i)) $i $((3+i)) $((9-i)) $i $((9-i)) sandstone; done
  put 6 4 6 6 4 6 gold_block; say "Pyramid. Very old. Built just now."; }
arch() {
  put 4 0 4 4 4 4 red_wool; put 4 5 4 4 5 4 orange_wool; put 5 6 4 5 6 4 yellow_wool; put 6 6 4 6 6 4 lime_wool
  put 7 6 4 7 6 4 light_blue_wool; put 8 5 4 8 5 4 blue_wool; put 8 0 4 8 4 4 purple_wool; say "Rainbow. You're welcome."; }
snowman() {
  put 4 0 4 6 2 6 snow; put 5 3 5 5 4 5 snow; put 5 5 5 5 5 5 carved_pumpkin; say "This is my cousin Snow Bob."; }
lamp() {
  put 4 0 4 4 3 4 oak_fence; put 4 4 4 4 4 4 sea_lantern; say "You looked like you needed a lamp."; }
tnt() {
  say "Hold my beer."
  for o in "5 1 5" "7 1 5" "5 1 7" "7 1 7" "6 3 6"; do c "execute at $J run summon tnt ~${o// / ~}"; done; }
hole() { put 3 -6 3 7 1 7 air; put 3 -7 3 7 -7 7 water; say "Put in a pool. Did not check for pipes."; }
volcano() { put 5 0 5 5 6 5 netherrack; put 5 7 5 5 7 5 lava; say "Volcano. Probably fine."; }
storm() { for o in "6 0 0" "-6 0 0" "0 0 6"; do c "execute at $J run summon lightning_bolt ~${o// / ~}"; done; say "Watch this."; }
party() { for i in $(seq 8); do c "execute at $J run summon chicken \"crew\" ~3 ~3 ~3"; done; say "Brought the crew."; }
meow() { c "execute as @a at @s run playsound mob.cat.meow @s ~ ~ ~ 1"; say "Meow."; }
builds=(hut tower pyramid arch snowman lamp volcano)
# stay on the player's heels
follow() {
  c "execute unless entity $J at @p run summon iron_golem \"Jim Bob\" ~9 ~1 ~9"
  c "execute at @p run tp @e[name=\"Jim Bob\",rm=16] ~9 ~1 ~9 facing @p"
}
pause() { for i in $(seq $1); do follow; [ $((RANDOM % 5)) = 0 ] && meow; sleep 1; done; }
# every build gets blown up: 32 blocks of TNT in and around it
blow() {
  meow; sleep 2
  say "Fire in the hole!"
  for x in 2 4 6 8; do for z in 2 4 6 8; do for y in 1 5; do
    c "execute at $J run summon tnt ~$x ~$y ~$z"
  done; done; done; }
end=$((SECONDS + ${1:-60} * 60))
say "Howdy. Jim Bob, demolition and general contracting."
while [ $SECONDS -lt $end ]; do
  follow
  ${builds[$((RANDOM % ${#builds[@]}))]}
  pause 6
  blow
  pause $((15 + RANDOM % 15))
done
say "Quittin' time."
LOOP
in_pod -c "nohup bash /tmp/jimbob-loop.sh ${1:-60} >/dev/null 2>&1 &"
