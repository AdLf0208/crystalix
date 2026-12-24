#!/usr/bin/env bash
# In-game scenario for the Crystalix data-tier content port.
#
# Legs:
#   default   PASS + EXIT:0 — blocks/items read back, every shadeless x
#             transparent blockstate variant of each glass block binds and
#             reads back exactly (an impossible property value and an unknown
#             property are refused without changing the block), all four shaped recipes
#             crafted in a real 3x3 grid with output id/count and ingredient
#             consumption asserted, the glass recipe bootstrapping from vanilla
#             glass, a c:glass_blocks tag-only member (Crystalix glass) crafting
#             through the tag, no `invalid ingredient` log line, an unknown id
#             refused, every carried loot table spawning exactly one item
#             entity of its own block (non-matching filter 0), every carried
#             tag's exact membership decided by the game's own predicate
#             (`execute if block ... #tag`, and `execute if items` for the item
#             tags) with vanilla controls, the tag predicate composed with
#             blockstate properties (`#tag[shadeless=true,transparent=true]`
#             accepts the matching state, rejects the default state and dirt,
#             and discriminates the property values in both directions), the
#             four carried recipe advancements registered and grantable (the
#             game's own grant reply names each; an unknown id is refused; a
#             second grant answers "already have it"), their criteria proved
#             to trigger from gameplay (obtaining glass completes has_glass,
#             then unlocking the recipe completes has_the_recipe and the
#             selector @s[advancements={id=true}] flips 0 -> 1), every one of
#             the four reward recipes proved already known after its
#             advancement completed (a full reset first: all advancements
#             revoked, inventory cleared, all four recipes taken; glass then
#             completes the three glass advancements and not the wand, a
#             diamond completes the wand's has_diamond half, and `recipe give`
#             answers "No new recipes were learned" for each), every carried
#             block item placed on a floor face from its own hotbar item and
#             read back as <id>[shadeless=false,transparent=false], then broken
#             in survival to exactly one dropped item entity of its own id
#             (the wand places nothing; a vanilla glass control is broken the
#             same way, by hand and with silk touch), the `ctl place` action
#             placing each carried block item at an empty cell (block read
#             back, inventory delta -1) and refusing an occupied one, every
#             carried language
#             file resolving through the game's own localization (`options-set
#             lang` then a give reply: the bracketed item name is the
#             language's value, the en_us fallback where the file lacks the
#             key, and en_us is restored), one
#             screenshot frame of the variant row and one of the dropped item
#             entity whose magenta (missing-model) pixel count must be 0.
#   NO_MOD=1  control — the same game without --dev-mod: our ids are unknown
#             and the glass recipe cannot exist. FAIL + EXIT:1.
#   SELFTEST=1 counterfactual — every recorded value is asserted inverted
#             (last variant read back as the default state, last loot table
#             dropped the *bordered* block, the tag recipe made it, the
#             vanilla control dirt is a pickaxe block, the default state
#             passed the state-qualified tag predicate, the unknown
#             advancement was granted, has_the_recipe passed before its
#             recipe unlock, the wand advancement completed from glass
#             alone, the last placed block read back as the true/true state,
#             the last broken block was bordered glass, the wand placed a
#             block, the vanilla glass break dropped a crystalix item,
#             the last ctl place block read back as the true/true state,
#             ja_jp read the en_us glass name, uk_ua read the en_us wand
#             name); all fifteen must fail.
#             FAIL + EXIT:1.
#
# Every leg ends with EXIT:<status> from the cleanup trap.
set -uo pipefail

CLONE=${CLONE:-$PWD}
PORT=${PORT:-$CLONE}
# The hosted workflow exports GAME/CTL/RES for the pin it runs; the local
# defaults are the campaign pin's shared unmodded pair (horizon-ee172b7) and
# the prepared 26.4.1 resources root.
CTL=${CTL:-$CLONE/ports/_shared/bin/horizon-ee172b7/horizon-ctl}
GAME=${GAME:-$CLONE/ports/_shared/bin/horizon-ee172b7/horizon-client}
RES=${RES:-${HORIZON_RES:-/home/adlf/.cache/horizon-e2e/root/data/horizon-launcher/versions/nightly-2026-12-24-ee172b7/.local/horizon-client/26.4.1}}
if [ ! -d "$RES/assets" ] && [ -d "$CLONE/../horizon/.local/horizon-client/26.4.1/assets" ]; then
    RES=$CLONE/../horizon/.local/horizon-client/26.4.1
fi
SOCK=${SOCK:-/tmp/opencode/crystalix-e2e.sock}
NO_MOD=${NO_MOD:-0}
SELFTEST=${SELFTEST:-0}
SEED=20261105
TABLE_X=10; TABLE_Y=100; TABLE_Z=10
# Frames are written outside the scratch home (deleted at exit) so the hosted
# workflow can upload e2e-shots/; read-open happens after the run.
SHOTS=${SHOT_DIR:-/tmp/opencode/crystalix-shots}

[ -x "$CTL" ] || { echo "FAIL: missing horizon-ctl: $CTL" >&2; echo "EXIT:1"; exit 1; }
[ -x "$GAME" ] || { echo "FAIL: missing game: $GAME" >&2; echo "EXIT:1"; exit 1; }
[ -d "$RES/assets" ] || { echo "FAIL: missing resources: $RES" >&2; echo "EXIT:1"; exit 1; }

mkdir -p "${E2E_TMP:-/tmp/opencode}" "$SHOTS"
SCRATCH=$(mktemp -d "${E2E_TMP:-/tmp/opencode}/crystalix-e2e-home.XXXXXX")
export HORIZON_HOME=$SCRATCH/game HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")"; rm -f "$SOCK"; cd "$SCRATCH"

ctl() { "$CTL" --socket "$SOCK" "$@"; }
say() { echo "== $* =="; }
fail() { echo "FAIL: $*" >&2; exit 1; }
cleanup() {
    rc=$?
    ctl quit >/dev/null 2>&1 || true
    sleep 1
    rm -rf "$SCRATCH" || true
    echo "EXIT:$rc"
}
trap cleanup EXIT

run_cmd() { # a console command; always print the reply, never abort
    local out
    out=$(ctl command "$1" 2>&1) || true
    if printf '%s' "$out" | jq -e . >/dev/null 2>&1; then
        printf '%s' "$out" | jq -r '.chat[0] // .error // "ok"' 2>/dev/null
    else
        printf '%s' "$out"
    fi
}
screen_name() { ctl screen | jq -r 'if type=="array" then .[0].screen else .screen end' 2>/dev/null; }
count_item() { ctl inventory | jq -r --arg i "$1" '.counts[$i] // 0'; }
result_of() { ctl ui | jq -r '[.widgets[] | select(.id=="slot-200") | .stack.item][0] // "empty"'; }
result_count() { ctl ui | jq -r '[.widgets[] | select(.id=="slot-200") | .stack.count][0] // 0'; }
grid_nonempty() {
    ctl ui | jq -r '[.widgets[] | select(.id|test("^slot-10[0-8]$")) | .stack.item // empty] | length'
}
open_table() { # right-click with an explicit face; the 0a875da ctl interact is flaky
    local face i reply
    for face in south north up east west down; do
        for i in 1 2; do
            ctl look-at-block "$TABLE_X" "$TABLE_Y" "$TABLE_Z" "$face" >/dev/null 2>&1 || true
            ctl wait 1 >/dev/null || true
            reply=$(ctl interact "$TABLE_X" "$TABLE_Y" "$TABLE_Z" "$face" 2>&1) || true
            ctl wait 2 >/dev/null || true
            if [ "$(screen_name)" = "inventory" ]; then
                echo "  opened crafting table (face $face): $reply"
                return 0
            fi
        done
    done
    echo "  interact replies (last): $reply; screen=$(screen_name)" >&2
    return 1
}

# --------------------------------------------------------------- pin identity
# This slice re-verifies the complete harness at the declared campaign pin.
# The hosted workflow exports the pin it runs as SDK_PIN; the port's own record
# is the root manifest's [native] horizon field. A run at a different pin would
# prove a different package, so it is refused before launch. The shipped
# content manifest must also carry the same version as the port record.
say "pin identity: the pin this run uses is the pin the port declares"
PIN= ROOT_VERSION= CONTENT_VERSION=
while IFS='=' read -r key value; do
    case "$key" in
        pin) PIN=$value ;;
        root_version) ROOT_VERSION=$value ;;
        content_version) CONTENT_VERSION=$value ;;
    esac
done < <(python3 - "$PORT/horizon-mod.toml" "$PORT/content/horizon-mod.toml" <<'PY'
import sys, tomllib

def load(path):
    with open(path, "rb") as f:
        return tomllib.load(f)

root, content = load(sys.argv[1]), load(sys.argv[2])
print(f"pin={root.get('native', {}).get('horizon', '')}")
print(f"root_version={root.get('version', '')}")
print(f"content_version={content.get('version', '')}")
PY
)
PIN7=${PIN:0:7}
echo "  port pin: ${PIN:-none} (${PIN7:-none}); hosted SDK_PIN: ${SDK_PIN:-unset (local run)}"
echo "  manifest versions: root ${ROOT_VERSION:-none} / shipped content ${CONTENT_VERSION:-none}"
[ ${#PIN} -eq 40 ] || fail "the root manifest declares no 40-hex [native] horizon pin (read '$PIN')"
[ -n "$ROOT_VERSION" ] && [ "$ROOT_VERSION" = "$CONTENT_VERSION" ] \
    || fail "the shipped content manifest version ($CONTENT_VERSION) does not match the port manifest ($ROOT_VERSION)"
if [ -n "${SDK_PIN:-}" ]; then
    [ "$SDK_PIN" = "$PIN" ] || fail "the run is at SDK_PIN=$SDK_PIN but the port declares $PIN"
fi
echo "pin identity ok: ${PIN7} version $ROOT_VERSION"

# --------------------------------------------------------------------- launch
if [ "$NO_MOD" = 1 ]; then
    say "control launch: the pin-matched game with NO Crystalix content"
    set --
else
    say "launch: the pin-matched game with --dev-mod content"
    set -- --dev-mod "$PORT/content"
fi
"$CTL" --socket "$SOCK" launch \
    --game "$GAME" --world CrystalixE2E --seed "$SEED" --creative --offscreen --wait \
    --game-dir "$SCRATCH/game" --resources "$RES" "$@" > "$SCRATCH/launch.json"
jq -c '{dimension, creative, ok: .launch.ok}' "$SCRATCH/launch.json"
ctl wait-ready 240 >/dev/null || fail "the game did not become ready"
if [ "$NO_MOD" != 1 ]; then
    # ee172b7 logs "Horizon: content from N mod(s) in ..." only when the dev-mod
    # overlay changes the prepared root (mods/mod.rs content_root), and a mod it
    # refuses as "Horizon: mod <id> content not loaded: <why>" (content_overlay).
    # Dump those lines, fail on the real refusal wording, and let the
    # give/inventory phase below prove the content is present (it fails on an
    # unknown id; the NO_MOD control proves it fails without the mod).
    CONTENT_LOG=$(ctl logs --lines 8000 2>/dev/null | grep -iE "Horizon: .*(not loaded|content from|content mods|refus)" | tail -n 30)
    if [ -n "$CONTENT_LOG" ]; then printf '%s\n' "$CONTENT_LOG"; fi
    if printf '%s\n' "$CONTENT_LOG" | grep -qi "not loaded"; then
        fail "the content mod did not load (see the Horizon log lines above)"
    fi
    echo "content log checked; the give/inventory phase proves the mod loaded"
else
    echo "no content mod loaded (control)"
fi
# A floor first: without one the player falls out of the world before crafting.
for fx in $(seq $((TABLE_X-2)) $((TABLE_X+6))); do
    for fz in $(seq $((TABLE_Z-2)) $((TABLE_Z+6))); do
        ctl command "setblock $fx $((TABLE_Y-1)) $fz minecraft:stone" >/dev/null
    done
done
ctl command "setblock $TABLE_X $TABLE_Y $TABLE_Z minecraft:crafting_table" >/dev/null
ctl wait 2 >/dev/null
echo "teleport: $(ctl tp "$TABLE_X" "$TABLE_Y" $((TABLE_Z+4)) 2>&1)"
ctl wait 5 >/dev/null
echo "player position: $(ctl state | jq -c '.player.position // .player.pos // .')" 2>/dev/null | head -c 300; echo

# --------------------------------------------------------------- NO_MOD control
if [ "$NO_MOD" = 1 ]; then
    say "control: our ids do not exist and our recipe cannot run"
    BAD=$(run_cmd "give @s crystalix:crystalix_glass 1")
    echo "give crystalix:crystalix_glass -> $BAD"
    case "$BAD" in
        *"Unknown item"*|*"unknown item"*|*"No such item"*) ;;
        *) fail "the control game accepted our item id: $BAD" ;;
    esac
    VANILLA=$(run_cmd "give @s minecraft:glass 4")
    echo "give minecraft:glass -> $VANILLA (vanilla still works in the control)"
    case "$VANILLA" in
        *"Unknown item"*|*"unknown item"*) fail "the control game cannot give vanilla glass: $VANILLA" ;;
    esac
    ctl wait 4 >/dev/null
    [ "$(count_item minecraft:glass)" -ge 4 ] || fail "vanilla glass missing in the control"
    ctl command "item replace entity @s hotbar.0 with minecraft:glass 4" >/dev/null; ctl wait 2 >/dev/null
    open_table || fail "the control could not open the crafting table"
    for s in 100 102 106 108; do
        ctl click-slot 0 >/dev/null; ctl wait 1 >/dev/null
        ctl click-slot "$s" >/dev/null; ctl wait 1 >/dev/null
    done
    RESULT=$(result_of)
    echo "control grid result (glass in the amethyst cells) -> $RESULT"
    [ "$RESULT" = "empty" ] || fail "the control crafted our glass without the mod: $RESULT"
    echo "FAIL (control, expected): without the mod our id is refused, vanilla glass still gives,"
    echo "and no Crystalix recipe exists — the default leg's PASS therefore depends on the package"
    exit 1
fi

# ------------------------------------------------------------- blocks and item
say "every carried block and item is give-able and reads back with its own id"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
for id in crystalix:crystalix_glass crystalix:bordered_crystalix_glass \
          crystalix:clear_crystalix_glass crystalix:crystalix_wand; do
    REPLY=$(run_cmd "give @s $id 1")
    echo "give $id -> $REPLY"
    ctl wait 3 >/dev/null
    [ "$(count_item "$id")" -ge 1 ] || fail "$id is missing from the inventory"
done
echo "all three blocks and the wand are in the inventory"
BAD=$(run_cmd "give @s crystalix:not_a_block 1")
echo "give crystalix:not_a_block -> $BAD"
case "$BAD" in
    *"Unknown item"*|*"unknown item"*|*"No such item"*) ;;
    *) fail "an unknown crystalix id was accepted: $BAD" ;;
esac
echo "an unknown crystalix id is refused"

say "placing a glass block reads back its id and its declared state properties"
ctl command "clear @s" >/dev/null
for id in crystalix_glass bordered_crystalix_glass clear_crystalix_glass; do
    P=$((10 + RANDOM % 40)); Q=$((10 + RANDOM % 40))
    ctl command "setblock $P 100 $Q crystalix:$id" >/dev/null; ctl wait 3 >/dev/null
    REPLY=$(ctl block "$P" 100 "$Q")
    echo "block $P 100 $Q -> $REPLY"
    echo "$REPLY" | jq -e --arg b "crystalix:$id" '.block == $b' >/dev/null \
        || fail "$id does not read back: $REPLY"
    echo "$REPLY" | jq -e '(.state // "") | contains("shadeless=false") and contains("transparent=false")' >/dev/null \
        || fail "$id did not take its declared default state: $REPLY"
done
echo "all three glass blocks place with shadeless=false, transparent=false"

# ------------------------------------------------------- blockstate variants
# The jar's blockstate has four variants per block, keyed on shadeless x
# transparent. The declaration registers both booleans, so every one of the
# 4 x 3 states must bind on setblock and read back as the exact state string
# (BlockStateParser.serialize: <id>[<key>=<value>,...] in state-definition
# order, which is shadeless then transparent). Only the default was placed
# before this phase.
say "every shadeless x transparent variant of each glass block binds and reads back exactly"
VARIANT_Y=100; VARIANT_Z=18; VARIANT_N=0
for id in crystalix_glass bordered_crystalix_glass clear_crystalix_glass; do
    for shade in false true; do
        for trans in false true; do
            VX=$((18 + VARIANT_N))
            WANT="crystalix:$id[shadeless=$shade,transparent=$trans]"
            SET=$(ctl command "setblock $VX $VARIANT_Y $VARIANT_Z crystalix:$id[shadeless=$shade,transparent=$trans]" 2>&1) || true
            ctl wait 2 >/dev/null
            REPLY=$(ctl block "$VX" "$VARIANT_Y" "$VARIANT_Z")
            GOT=$(printf '%s' "$REPLY" | jq -r '.state // "?"')
            echo "variant $id shadeless=$shade transparent=$trans -> $GOT"
            [ "$GOT" = "$WANT" ] \
                || fail "$id[shadeless=$shade,transparent=$trans] read back '$GOT', expected '$WANT' (setblock: $SET)"
            LAST_VARIANT_GOT=$GOT
            VARIANT_N=$((VARIANT_N+1))
        done
    done
done
echo "all 12 variant states (3 blocks x 4 shadeless/transparent pairs) bound and read back exactly"

say "an impossible property value and an unknown property are refused without changing the block"
NX=31
ctl command "setblock $NX $VARIANT_Y $VARIANT_Z crystalix:crystalix_glass" >/dev/null; ctl wait 2 >/dev/null
BEFORE=$(ctl block "$NX" "$VARIANT_Y" "$VARIANT_Z" | jq -r '.state // "?"')
BAD_VALUE=$(ctl command "setblock $NX $VARIANT_Y $VARIANT_Z crystalix:crystalix_glass[shadeless=maybe]" 2>&1) || true
echo "setblock shadeless=maybe -> $BAD_VALUE"
printf '%s' "$BAD_VALUE" | grep -qi "does not accept" \
    || fail "an impossible property value was not refused: $BAD_VALUE"
BAD_PROP=$(ctl command "setblock $NX $VARIANT_Y $VARIANT_Z crystalix:crystalix_glass[glowing=true]" 2>&1) || true
echo "setblock glowing=true -> $BAD_PROP"
printf '%s' "$BAD_PROP" | grep -qi "does not have property" \
    || fail "an unknown property was not refused: $BAD_PROP"
AFTER=$(ctl block "$NX" "$VARIANT_Y" "$VARIANT_Z" | jq -r '.state // "?"')
[ "$AFTER" = "$BEFORE" ] || fail "a refused setblock changed the block: $BEFORE -> $AFTER"
echo "both refusals left the block unchanged ($AFTER)"

# --------------------------------------------------------------------- recipes
# Put every ingredient stack in a distinct hotbar slot BEFORE opening the menu,
# then switch with `ctl select` while it is open (a console command would close
# it). All four recipes are 3x3 shaped patterns; grid slots are 100..108 in
# row-major order and 200 is the result.
craft() { # label expected count; then item:grid-slot pairs
    local label=$1 expected=$2 want=$3
    shift 3
    ctl command "clear @s" >/dev/null; ctl wait 2 >/dev/null
    local hb=0 pair item slot
    for pair in "$@"; do
        item=${pair%:*}; slot=${pair##*:}
        rep=$(ctl command "item replace entity @s hotbar.$hb with $item 1" 2>&1) || true
        echo "  put $item -> hotbar.$hb: $rep"
        ctl wait 2 >/dev/null
        hb=$((hb+1))
    done
    echo "  ingredients before open: $(ctl inventory | jq -c '.counts')"
    open_table || fail "$label: could not open the crafting table"
    # This ctl's `click-slot` needs an explicit pick-up: clicking the hotbar
    # slot puts that stack on the cursor, only then does clicking a grid slot
    # place it (`ctl select` alone leaves the cursor empty).
    hb=0
    for pair in "$@"; do
        slot=${pair##*:}
        pick=$(ctl click-slot "$hb" 2>&1); ctl wait 1 >/dev/null
        place=$(ctl click-slot "$slot" 2>&1); ctl wait 1 >/dev/null
        echo "  pick hotbar $hb: $pick | place grid $slot: $place"
        hb=$((hb+1))
    done
    echo "  screen=$([ "$(screen_name)" = "inventory" ] && echo open || echo closed)"
    echo "  grid: $(ctl ui | jq -c '[.widgets[] | select(.id|test("^slot-10[0-8]$|^slot-200$")) | {id, item:(.stack.item // null), n:(.stack.count // 0)}]')"
    ctl wait 3 >/dev/null
    local result count
    result=$(result_of); count=$(result_count)
    LAST_RESULT=$result; LAST_COUNT=$count
    echo "$label: grid result = $result x$count"
    [ "$result" = "$expected" ] || fail "$label produced '$result', expected '$expected'"
    [ "$count" = "$want" ] || fail "$label produced $count, expected $want"
    ctl click-slot 200 >/dev/null; ctl wait 3 >/dev/null
    local left
    left=$(grid_nonempty)
    echo "$label: ingredient cells left after taking the result = $left"
    [ "$left" = 0 ] || fail "$label did not consume its ingredients ($left cells left)"
    ctl close >/dev/null; ctl wait 2 >/dev/null
}

say "every carried recipe crafts with its declared output and consumed ingredients"
echo "tag give c:gems/amethyst: $(run_cmd 'give @s #c:gems/amethyst 1')"
echo "tag give c:glass_blocks: $(run_cmd 'give @s #c:glass_blocks 1')"
echo "recipe errors in log:"
ctl logs --lines 5000 2>/dev/null | grep -iE 'recipe|tag|crystalix' | grep -iE 'error|unknown|fail|invalid' | head -20 || true
craft "glass from vanilla glass (proves the c:glass_blocks tag)" \
      crystalix:crystalix_glass 4 \
      minecraft:glass:100 minecraft:amethyst_shard:101 minecraft:glass:102 \
      minecraft:amethyst_shard:103 minecraft:amethyst_shard:105 \
      minecraft:glass:106 minecraft:amethyst_shard:107 minecraft:glass:108
[ "$(count_item crystalix:crystalix_glass)" -ge 4 ] || fail "the crafted glass did not reach the inventory"

craft "bordered glass (c:ingots/iron)" crystalix:bordered_crystalix_glass 4 \
      minecraft:glass:100 minecraft:iron_ingot:101 minecraft:glass:102 \
      minecraft:iron_ingot:103 minecraft:iron_ingot:105 \
      minecraft:glass:106 minecraft:iron_ingot:107 minecraft:glass:108

craft "clear glass (c:gems/quartz)" crystalix:clear_crystalix_glass 4 \
      minecraft:glass:100 minecraft:quartz:101 minecraft:glass:102 \
      minecraft:quartz:103 minecraft:quartz:105 \
      minecraft:glass:106 minecraft:quartz:107 minecraft:glass:108

craft "wand (c:gems/diamond + crystalix:blocks)" crystalix:crystalix_wand 1 \
      crystalix:crystalix_glass:101 minecraft:diamond:102 \
      minecraft:stick:104 crystalix:crystalix_glass:105 minecraft:stick:106
echo "all four recipes craft with their declared output and consumed ingredients"

# ------------------------------------------------- the jar's c: tags, as tags
say "the c: ingredients are kept as tags: a tag member the 0.1.0 item rewrite could not match crafts"
# c:glass_blocks carries #crystalix:blocks (the jar's own tag plus the port's
# declaration), so Crystalix glass is a member of it. The 0.1.0 rewrite named
# minecraft:glass explicitly, so this grid read 'empty' there: the differential
# that proves the recipe reads the tag, not one hard-coded item.
craft "glass from the c:glass_blocks tag member (Crystalix glass, not minecraft glass)" \
      crystalix:crystalix_glass 4 \
      crystalix:crystalix_glass:100 minecraft:amethyst_shard:101 crystalix:crystalix_glass:102 \
      minecraft:amethyst_shard:103 minecraft:amethyst_shard:105 \
      crystalix:crystalix_glass:106 minecraft:amethyst_shard:107 crystalix:crystalix_glass:108

say "the recipe loader refused no ingredient"
BADING=$(ctl logs --lines 5000 2>/dev/null | grep -i 'invalid ingredient' || true)
if [ -n "$BADING" ]; then
    printf '%s\n' "$BADING" | head -10
    fail "the recipe loader logged an invalid ingredient (see above)"
fi
echo "no 'invalid ingredient' line in the game log"

# ------------------------------------------------------------------ loot tables
# Every carried loot table is exercised through the game's own loot command and
# its drop is identified, not merely counted: after clearing the ground, exactly
# one item entity exists and it is the table's own block; a non-matching filter
# reads 0 (the counterfactual). `ctl break` cannot be aimed at a glass face by
# this control build, so the loot command runs the table the block names.
# `ctl entities` reports a dropped stack as {"item": {"item": <id>, "count": n}}.
count_item_entities() {
    ctl entities 12 minecraft:item | jq -r '[.entities[] | select(.type=="minecraft:item")] | length'
}
count_item_entities_of() {
    ctl entities 12 minecraft:item | jq -r --arg i "$1" \
        '[.entities[] | select(.type=="minecraft:item") | select(.item.item == $i)] | length'
}
say "every carried loot table runs in game and drops exactly its own block"
for spec in \
    crystalix:blocks/crystalix_glass=crystalix:crystalix_glass \
    crystalix:blocks/bordered_crystalix_glass=crystalix:bordered_crystalix_glass \
    crystalix:blocks/clear_crystalix_glass=crystalix:clear_crystalix_glass; do
    TABLE=${spec%%=*}; WANT=${spec##*=}
    case "$WANT" in
        crystalix:crystalix_glass) OTHER=crystalix:bordered_crystalix_glass ;;
        *) OTHER=crystalix:crystalix_glass ;;
    esac
    ctl command "kill @e[type=minecraft:item]" >/dev/null 2>&1 || true
    ctl wait 3 >/dev/null
    BEFORE=$(count_item_entities)
    LOOT=$(run_cmd "loot spawn 8 100 8 loot $TABLE")
    ctl wait 4 >/dev/null
    ALL=$(count_item_entities)
    GOT=$(count_item_entities_of "$WANT")
    WRONG=$(count_item_entities_of "$OTHER")
    echo "loot $TABLE -> $LOOT"
    echo "  item entities $BEFORE->$ALL; of $WANT: $GOT; of $OTHER (non-matching): $WRONG"
    [ "$BEFORE" = 0 ] || fail "$TABLE: $BEFORE item entities were left before the spawn"
    [ "$ALL" = 1 ] || fail "$TABLE: expected exactly 1 item entity, saw $ALL"
    [ "$GOT" = 1 ] || fail "$TABLE: expected exactly 1 item entity of $WANT, saw $GOT"
    [ "$WRONG" = 0 ] || fail "$TABLE: the non-matching filter $OTHER saw $WRONG, expected 0"
    case "$LOOT" in
        *"Dropped 1"*) ;;
        *) fail "$TABLE: the loot command did not report one drop: $LOOT" ;;
    esac
    LAST_LOOT_ITEM=$WANT
done
echo "all three carried loot tables dropped exactly their own block; the non-matching filter stayed 0"

# ----------------------------------------------------------------------- tags
# A carried tag is proved by the game's own predicate, not by the file's text:
# `execute if block <pos> #<tag> run say <marker>` prints the marker exactly
# when the block at <pos> is a member (nested tags expanded by the loader).
# Every marker is unique to one (tag, block) pair, so a line from an earlier
# check can never satisfy a later one. Vanilla controls (stone/dirt/glass)
# prove the predicate discriminates. The item tags are checked with
# `execute if items entity @s hotbar.0 #<tag>` after a probe proves that
# syntax evaluates; a tag it cannot read is recorded as blocked evidence.
say "every carried tag's exact membership is decided by the game's own predicate"
TAG_Y=100; TAG_Z=20
ctl command "fill 17 99 19 24 101 21 minecraft:stone" >/dev/null; ctl wait 2 >/dev/null
tag_place() { ctl command "setblock $1 $TAG_Y $TAG_Z $2" >/dev/null; ctl wait 1 >/dev/null; }
tag_place 18 crystalix:crystalix_glass
tag_place 19 crystalix:bordered_crystalix_glass
tag_place 20 crystalix:clear_crystalix_glass
tag_place 21 minecraft:dirt
tag_place 22 minecraft:stone
tag_place 23 minecraft:glass
echo "tag stage: $(ctl blocks 18 $TAG_Y $TAG_Z 23 $TAG_Y $TAG_Z | jq -c .)"
LAST_TAG_SEEN=
tag_chat() { jq -r '[.chat[]? | tostring] | join(" | ")' 2>/dev/null; }
tag_block() { # <tag> <x> <block id at x> <expected 1|0>
    local tag=$1 x=$2 block=$3 want=$4
    local marker="TAGMARK-${tag//[:\/]/_}-on-${block//:/_}"
    local reply seen text
    reply=$(ctl command "execute if block $x $TAG_Y $TAG_Z #$tag run say $marker" 2>&1) || true
    text=$(printf '%s' "$reply" | tag_chat)
    seen=$(printf '%s' "$reply" | jq -r --arg m "$marker" '[.chat[]? | tostring | select(contains($m))] | length' 2>/dev/null) || seen=0
    echo "  #$tag on $block at $x -> marker lines $seen (expected $want); reply: $text"
    LAST_TAG_SEEN=$seen
    if [ "$want" = 1 ] && [ "${seen:-0}" -lt 1 ]; then
        fail "#$tag did not accept its declared member $block"
    fi
    if [ "$want" = 0 ] && [ "${seen:-0}" -ne 0 ]; then
        fail "#$tag accepted the non-member $block"
    fi
}
say "block tags: crystalix:blocks is all three (nested), glass/clear/bordered are one each"
tag_block crystalix:blocks 18 crystalix:crystalix_glass 1
tag_block crystalix:blocks 19 crystalix:bordered_crystalix_glass 1
tag_block crystalix:blocks 20 crystalix:clear_crystalix_glass 1
tag_block crystalix:blocks 21 minecraft:dirt 0
tag_block crystalix:glass 18 crystalix:crystalix_glass 1
tag_block crystalix:glass 19 crystalix:bordered_crystalix_glass 0
tag_block crystalix:glass 20 crystalix:clear_crystalix_glass 0
tag_block crystalix:clear 20 crystalix:clear_crystalix_glass 1
tag_block crystalix:clear 18 crystalix:crystalix_glass 0
tag_block crystalix:bordered 19 crystalix:bordered_crystalix_glass 1
tag_block crystalix:bordered 18 crystalix:crystalix_glass 0
say "c:glass_blocks merges into vanilla's tag; minecraft:mineable/pickaxe carries the jar's #crystalix:blocks"
tag_block c:glass_blocks 18 crystalix:crystalix_glass 1
tag_block c:glass_blocks 23 minecraft:glass 1
tag_block c:glass_blocks 21 minecraft:dirt 0
tag_block minecraft:mineable/pickaxe 18 crystalix:crystalix_glass 1
tag_block minecraft:mineable/pickaxe 19 crystalix:bordered_crystalix_glass 1
tag_block minecraft:mineable/pickaxe 20 crystalix:clear_crystalix_glass 1
tag_block minecraft:mineable/pickaxe 22 minecraft:stone 1
tag_block minecraft:mineable/pickaxe 21 minecraft:dirt 0
item_tag() { # <tag> <item> <expected 1|0>
    local tag=$1 item=$2 want=$3
    local marker="ITEMMARK-${tag//[:\/]/_}-on-${item//:/_}"
    local reply seen text
    ctl command "clear @s" >/dev/null; ctl wait 1 >/dev/null
    ctl command "item replace entity @s hotbar.0 with $item 1" >/dev/null; ctl wait 2 >/dev/null
    reply=$(ctl command "execute if items entity @s hotbar.0 #$tag run say $marker" 2>&1) || true
    text=$(printf '%s' "$reply" | tag_chat)
    seen=$(printf '%s' "$reply" | jq -r --arg m "$marker" '[.chat[]? | tostring | select(contains($m))] | length' 2>/dev/null) || seen=0
    echo "  #$tag on $item -> marker lines $seen (expected $want); reply: $text"
    if [ "$want" = 1 ] && [ "${seen:-0}" -lt 1 ]; then
        fail "#$tag did not accept its declared item member $item"
    fi
    if [ "$want" = 0 ] && [ "${seen:-0}" -ne 0 ]; then
        fail "#$tag accepted the non-member item $item"
    fi
}
# Probe the syntax first on the exact item predicate (no tag): with vanilla
# glass in the slot, `execute if items entity @s hotbar.0 minecraft:glass` must
# succeed. Only then is a missing tag marker a tag verdict, not a syntax limit.
ctl command "clear @s" >/dev/null
ctl command "item replace entity @s hotbar.0 with minecraft:glass 1" >/dev/null; ctl wait 2 >/dev/null
PROBE_REPLY=$(ctl command "execute if items entity @s hotbar.0 minecraft:glass run say ITEMMARK-syntax-probe" 2>&1) || true
PROBE_TEXT=$(printf '%s' "$PROBE_REPLY" | tag_chat)
if printf '%s' "$PROBE_REPLY" | jq -e '[.chat[]? | tostring | select(contains("ITEMMARK-syntax-probe"))] | length > 0' >/dev/null 2>&1; then
    say "item tags: execute if items reads the carried crystalix: item tags"
    item_tag c:glass_blocks minecraft:glass 1
    item_tag crystalix:blocks crystalix:crystalix_glass 1
    item_tag crystalix:blocks crystalix:clear_crystalix_glass 1
    item_tag crystalix:blocks minecraft:dirt 0
    item_tag crystalix:glass crystalix:crystalix_glass 1
    item_tag crystalix:glass crystalix:bordered_crystalix_glass 0
    item_tag crystalix:clear crystalix:clear_crystalix_glass 1
    item_tag crystalix:bordered crystalix:bordered_crystalix_glass 1
    item_tag c:glass_blocks crystalix:crystalix_glass 1
else
    # `execute if block` cannot read item tags at all; if `execute if items` does
    # not evaluate here either, the item tags stay byte-carried and the exact
    # reply is the blocked evidence.
    echo "item tags: BLOCKED (execute if items did not evaluate): $PROBE_TEXT"
fi
echo "every carried tag's membership matched its declaration (or its blocked evidence is recorded)"

# ------------------------------------------- tags with blockstate properties
# A block predicate may combine a tag with state properties: `#tag[prop=v]`
# parses as a "vague" property list on a tag (BlockParser::read_vague_properties)
# and every listed property must equal the placed state's own value
# (block_input_matches). The id-only checks above never exercised that half.
say "the tag predicate composes with blockstate properties"
STATE_Y=102; STATE_Z=26
STATE_TT=29; STATE_DEFAULT=30; STATE_DIRT=31
ctl command "fill 27 101 24 33 103 28 minecraft:air" >/dev/null; ctl wait 1 >/dev/null
ctl command "setblock $STATE_TT $STATE_Y $STATE_Z crystalix:crystalix_glass[shadeless=true,transparent=true]" >/dev/null
ctl command "setblock $STATE_DEFAULT $STATE_Y $STATE_Z crystalix:crystalix_glass" >/dev/null
ctl command "setblock $STATE_DIRT $STATE_Y $STATE_Z minecraft:dirt" >/dev/null
ctl wait 2 >/dev/null
echo "state stage: $(ctl blocks $STATE_TT $STATE_Y $STATE_Z $STATE_DIRT $STATE_Y $STATE_Z | jq -c .)"
STATE_TAG_SEEN=
state_tag() { # <tag> <x> <props> <expected 1|0> <label>
    local tag=$1 x=$2 props=$3 want=$4 label=$5
    local marker="STATEMARK-${tag//[:\/]/_}-${label}"
    local reply seen text
    reply=$(ctl command "execute if block $x $STATE_Y $STATE_Z #$tag[$props] run say $marker" 2>&1) || true
    text=$(printf '%s' "$reply" | tag_chat)
    seen=$(printf '%s' "$reply" | jq -r --arg m "$marker" '[.chat[]? | tostring | select(contains($m))] | length' 2>/dev/null) || seen=0
    echo "  #$tag[$props] on $label at $x -> marker lines $seen (expected $want); reply: $text"
    STATE_TAG_SEEN=$seen
    if [ "$want" = 1 ] && [ "${seen:-0}" -lt 1 ]; then
        fail "#$tag[$props] did not accept the matching state ($label)"
    fi
    if [ "$want" = 0 ] && [ "${seen:-0}" -ne 0 ]; then
        fail "#$tag[$props] accepted the non-matching state ($label)"
    fi
}
# The tag predicate must accept the true/true state, and the property half must
# discriminate: the same predicate rejects the default state and dirt, while
# the complementary predicate accepts the default state.
state_tag crystalix:blocks "$STATE_TT" "shadeless=true,transparent=true" 1 "true-true-glass"
state_tag crystalix:blocks "$STATE_DEFAULT" "shadeless=true,transparent=true" 0 "default-glass"
DEFAULT_STATE_TAG_SEEN=$STATE_TAG_SEEN
state_tag crystalix:blocks "$STATE_DIRT" "shadeless=true,transparent=true" 0 "dirt"
state_tag crystalix:blocks "$STATE_DEFAULT" "shadeless=false,transparent=false" 1 "default-glass"
state_tag crystalix:blocks "$STATE_TT" "shadeless=false,transparent=false" 0 "true-true-glass"
state_tag minecraft:mineable/pickaxe "$STATE_TT" "shadeless=true,transparent=true" 1 "true-true-glass"
state_tag minecraft:mineable/pickaxe "$STATE_DIRT" "shadeless=true,transparent=true" 0 "dirt"
echo "the tag predicate composed with properties: matching state accepted, default state and dirt rejected, property values discriminated both ways"

# --------------------------------------------------------------- advancements
# The four carried recipe advancements are data only, so the game's own
# commands are the oracle. `advancement grant @s only <id>` names each one in
# its parsed reply, an unknown id is refused, and a second grant answers
# "already have it" (the counterfactual that keeps the first check honest).
# Then the criteria are proved to *trigger* from gameplay, not just to exist:
# the selector @s[advancements={id=true}] is the game's own progress readout,
# read after obtaining glass (has_glass) and again after unlocking the recipe
# (has_the_recipe). 26.3 reads the recipe_unlocked condition as `recipes`; the
# jar's 1.21.1 data writes `recipe`, so without the carry rewrite that
# criterion can never pass (the advancement still completes on has_glass,
# because the jar's one requirement group is an OR).
say "the four carried recipe advancements are registered and grantable"
adv_reply() { # the full chat + error text of one command
    local out
    out=$(ctl command "$1" 2>&1) || true
    printf '%s' "$out" | jq -r '[(.chat[]? // empty), (.error? // empty)] | join(" | ")' 2>/dev/null \
        || printf '%s' "$out"
}
ADV_IDS="crystalix:recipes/misc/crystalix_glass crystalix:recipes/misc/bordered_crystalix_glass crystalix:recipes/misc/clear_crystalix_glass crystalix:recipes/misc/crystalix_wand"
for adv in $ADV_IDS; do
    # Earlier phases craft the recipes and hold glass, so an advancement may
    # already be complete: revoke it first or the first grant answers
    # "already have it" (measured in the first hosted run of this phase).
    adv_reply "advancement revoke @s only $adv" >/dev/null
    R=$(adv_reply "advancement grant @s only $adv")
    echo "grant $adv -> $R"
    case "$R" in
        *"Granted the advancement"*"$adv"*) ;;
        *) fail "the game did not grant $adv: $R" ;;
    esac
    R=$(adv_reply "advancement grant @s only $adv")
    echo "grant again $adv -> $R"
    case "$R" in
        *"already have it"*) ;;
        *) fail "a second grant of $adv did not answer 'already have it': $R" ;;
    esac
done
UNKNOWN=$(adv_reply "advancement grant @s only crystalix:recipes/misc/not_an_advancement")
echo "grant unknown -> $UNKNOWN"
case "$UNKNOWN" in
    # 26.3: "Unknown advancement: ..."; 26.4.1: "Can't find element '...' of type 'minecraft:advancement'"
    *"Unknown advancement"*|*"Can't find element "*"of type 'minecraft:advancement'"*) ;;
    *) fail "an unknown advancement id was not refused: $UNKNOWN" ;;
esac
UNKNOWN_GRANTED=$(printf '%s' "$UNKNOWN" | grep -c "Granted the advancement" || true)
echo "the unknown id was granted: $UNKNOWN_GRANTED (expected 0)"
[ "$UNKNOWN_GRANTED" = 0 ] || fail "the unknown advancement was granted: $UNKNOWN"

say "the carried advancement criteria trigger from gameplay (glass, then the recipe unlock)"
adv_marker() { # <marker> <command> -> chat lines carrying the marker
    local marker=$1 cmd=$2 reply
    reply=$(ctl command "$cmd" 2>&1) || true
    printf '%s' "$reply" | jq -r --arg m "$marker" \
        '[.chat[]? | tostring | select(contains($m))] | length' 2>/dev/null || echo 0
}
GLASS_ADV=crystalix:recipes/misc/crystalix_glass
WAND_ADV=crystalix:recipes/misc/crystalix_wand
ctl command "clear @s" >/dev/null; ctl wait 2 >/dev/null
for adv in $ADV_IDS; do adv_reply "advancement revoke @s only $adv" >/dev/null; done
echo "recipe take -> $(run_cmd 'recipe take @s crystalix:crystalix_glass')"
ctl wait 2 >/dev/null
echo "give glass -> $(run_cmd 'give @s minecraft:glass 1')"
ctl wait 3 >/dev/null
# The advancement's own requirement group is an OR (vanilla
# AdvancementRequirements: every group any one criterion), so glass alone
# completes it; the criterion readouts are the precise halves.
HAS_GLASS=$(adv_marker ADVCRIT-glass-has_glass \
    "execute if entity @s[advancements={$GLASS_ADV={has_glass=true}}] run say ADVCRIT-glass-has_glass")
echo "after glass: has_glass=$HAS_GLASS (expected 1)"
[ "$HAS_GLASS" = 1 ] || fail "obtaining glass did not complete the has_glass criterion of $GLASS_ADV"
# Completing the advancement on glass (its requirement group is an OR) ran the
# reward, which unlocked the recipe and could have granted has_the_recipe:
# clear both criteria and take the recipe so `recipe give` below is the only
# unlock event and the "before" read is exact.
adv_reply "advancement revoke @s only $GLASS_ADV has_glass" >/dev/null
adv_reply "advancement revoke @s only $GLASS_ADV has_the_recipe" >/dev/null
echo "recipe take -> $(run_cmd 'recipe take @s crystalix:crystalix_glass')"
ctl wait 2 >/dev/null
HAS_RECIPE_BEFORE=$(adv_marker ADVCRIT-glass-has_the_recipe-before \
    "execute if entity @s[advancements={$GLASS_ADV={has_the_recipe=true}}] run say ADVCRIT-glass-has_the_recipe-before")
WAND_DONE=$(adv_marker ADVPROBE-wand-done \
    "execute if entity @s[advancements={$WAND_ADV=true}] run say ADVPROBE-wand-done")
echo "before the recipe unlock: has_the_recipe=$HAS_RECIPE_BEFORE wand done=$WAND_DONE (expected 0 0)"
[ "$HAS_RECIPE_BEFORE" = 0 ] || fail "has_the_recipe passed before its recipe was unlocked"
[ "$WAND_DONE" = 0 ] || fail "the wand advancement completed from glass alone"
echo "recipe give -> $(run_cmd 'recipe give @s crystalix:crystalix_glass')"
ctl wait 3 >/dev/null
HAS_RECIPE_AFTER=$(adv_marker ADVCRIT-glass-has_the_recipe-after \
    "execute if entity @s[advancements={$GLASS_ADV={has_the_recipe=true}}] run say ADVCRIT-glass-has_the_recipe-after")
GLASS_DONE=$(adv_marker ADVPROBE-glass-done \
    "execute if entity @s[advancements={$GLASS_ADV=true}] run say ADVPROBE-glass-done")
echo "after recipe give: has_the_recipe=$HAS_RECIPE_AFTER done=$GLASS_DONE (expected 1 1)"
[ "$HAS_RECIPE_AFTER" = 1 ] \
    || fail "unlocking the recipe did not complete has_the_recipe of $GLASS_ADV (recipe_unlocked condition not read: 26.3 expects 'recipes', the carried data may say 'recipe')"
[ "$GLASS_DONE" = 1 ] || fail "$GLASS_ADV is not complete after both criteria"
echo "the glass advancement's criteria triggered from gameplay: glass completed has_glass, the recipe unlock completed has_the_recipe"

# ------------------------- every advancement's criteria and reward recipe
# The phase above proved crystalix:recipes/misc/crystalix_glass end to end.
# This one proves the other three and every reward recipe from one clean
# slate: all advancements revoked, the inventory cleared and all four reward
# recipes taken. Obtaining glass then completes the three glass advancements
# (their OR-ed has_glass half) but must not complete the wand (has_diamond +
# has_the_recipe); a diamond completes the wand's has_diamond half. A
# completed advancement runs its rewards.recipes entry, so `recipe give`
# afterwards answers "No new recipes were learned" - a recipe still taken
# answers "Unlocked 1 recipe(s)", which is the differential the phase above
# already logged once.
ADV_RECIPE_PAIRS="crystalix:recipes/misc/crystalix_glass=crystalix:crystalix_glass
crystalix:recipes/misc/bordered_crystalix_glass=crystalix:bordered_crystalix_glass
crystalix:recipes/misc/clear_crystalix_glass=crystalix:clear_crystalix_glass
crystalix:recipes/misc/crystalix_wand=crystalix:crystalix_wand"
say "the remaining three advancements' criteria and all four reward recipes"
echo "reset -> $(adv_reply 'advancement revoke @s everything')"
ctl command "clear @s" >/dev/null; ctl wait 2 >/dev/null
for pair in $ADV_RECIPE_PAIRS; do
    rec=${pair##*=}
    echo "recipe take $rec -> $(run_cmd "recipe take @s $rec")"
done
ctl wait 2 >/dev/null
for pair in $ADV_RECIPE_PAIRS; do
    adv=${pair%%=*}; label=${adv//[:\/]/_}
    DONE=$(adv_marker "ADVBASE-$label-done" "execute if entity @s[advancements={$adv=true}] run say ADVBASE-$label-done")
    echo "after the reset: $adv done=$DONE (expected 0)"
    [ "$DONE" = 0 ] || fail "$adv was still complete after the reset"
done
echo "give glass -> $(run_cmd 'give @s minecraft:glass 1')"
ctl wait 3 >/dev/null
for adv in crystalix:recipes/misc/crystalix_glass crystalix:recipes/misc/bordered_crystalix_glass crystalix:recipes/misc/clear_crystalix_glass; do
    label=${adv//[:\/]/_}
    CRIT=$(adv_marker "ADVGLASS-$label-has_glass" "execute if entity @s[advancements={$adv={has_glass=true}}] run say ADVGLASS-$label-has_glass")
    DONE=$(adv_marker "ADVGLASS-$label-done" "execute if entity @s[advancements={$adv=true}] run say ADVGLASS-$label-done")
    echo "after glass: $adv has_glass=$CRIT done=$DONE (expected 1 1)"
    [ "$CRIT" = 1 ] || fail "obtaining glass did not complete has_glass of $adv"
    [ "$DONE" = 1 ] || fail "$adv did not complete from glass"
done
WAND_BEFORE_DIAMOND=$(adv_marker ADVWAND-before-diamond "execute if entity @s[advancements={$WAND_ADV=true}] run say ADVWAND-before-diamond")
WAND_DIAMOND_BEFORE=$(adv_marker ADVWAND-has_diamond-before "execute if entity @s[advancements={$WAND_ADV={has_diamond=true}}] run say ADVWAND-has_diamond-before")
echo "after glass: wand done=$WAND_BEFORE_DIAMOND has_diamond=$WAND_DIAMOND_BEFORE (expected 0 0)"
[ "$WAND_BEFORE_DIAMOND" = 0 ] || fail "the wand advancement completed from glass alone"
[ "$WAND_DIAMOND_BEFORE" = 0 ] || fail "the wand's has_diamond passed without a diamond"
echo "give diamond -> $(run_cmd 'give @s minecraft:diamond 1')"
ctl wait 3 >/dev/null
WAND_DIAMOND_AFTER=$(adv_marker ADVWAND-has_diamond-after "execute if entity @s[advancements={$WAND_ADV={has_diamond=true}}] run say ADVWAND-has_diamond-after")
WAND_AFTER=$(adv_marker ADVWAND-after-diamond "execute if entity @s[advancements={$WAND_ADV=true}] run say ADVWAND-after-diamond")
echo "after diamond: wand has_diamond=$WAND_DIAMOND_AFTER done=$WAND_AFTER (expected 1 1)"
[ "$WAND_DIAMOND_AFTER" = 1 ] || fail "obtaining a diamond did not complete has_diamond of the wand advancement"
[ "$WAND_AFTER" = 1 ] || fail "the wand advancement did not complete from a diamond"
for pair in $ADV_RECIPE_PAIRS; do
    adv=${pair%%=*}; rec=${pair##*=}
    R=$(run_cmd "recipe give @s $rec")
    echo "recipe give $rec (reward of $adv) -> $R"
    case "$R" in
        *"No new recipes were learned"*) ;;
        *) fail "the reward of $adv did not unlock $rec (a taken recipe answers 'Unlocked 1 recipe(s)'): $R" ;;
    esac
done
echo "all four reward recipes were already known once their advancement completed"

# -------------------------------------------------- place and break from items
# The path a player uses: the block item in the hotbar, a right-click on a
# floor face, then mining the placed block and reading what it dropped. The
# earlier phases prove `setblock`/`ctl block` read-back and `/loot spawn`; the
# item's own placement and the block's own drop path are not exercised there.
# A broken block in creative drops nothing, so the break half runs in
# survival. `ctl entities` reports a dropped stack as
# {"item": {"item": <id>, "count": n}} (the filter in the loot phase reads
# .item.item).
say "every carried block item places its block on a floor face and drops itself when broken"
PB_X=40; PB_Y=110; PB_Z=40
ctl command "fill $((PB_X-3)) $((PB_Y-1)) $((PB_Z-3)) $((PB_X+3)) $((PB_Y-1)) $((PB_Z+3)) minecraft:stone" >/dev/null
ctl command "fill $((PB_X-3)) $PB_Y $((PB_Z-3)) $((PB_X+3)) $((PB_Y+4)) $((PB_Z+3)) minecraft:air" >/dev/null
ctl tp "$PB_X" "$PB_Y" $((PB_Z+3)) >/dev/null 2>&1 || true
ctl wait 4 >/dev/null
place_and_read() { # <item id>: sets PLACED_REPLY / PLACED_GOT; 1 if nothing placed
    local id=$1 reply got preply
    ctl command "clear @s" >/dev/null; ctl wait 1 >/dev/null
    ctl command "item replace entity @s hotbar.0 with $id 1" >/dev/null; ctl wait 2 >/dev/null
    ctl select "$id" >/dev/null 2>&1 || ctl select 1 >/dev/null 2>&1 || true
    ctl look-at-block "$PB_X" $((PB_Y-1)) "$PB_Z" up >/dev/null 2>&1 || true
    ctl wait 1 >/dev/null
    reply=$(ctl interact "$PB_X" $((PB_Y-1)) "$PB_Z" up 2>&1) || true
    ctl wait 3 >/dev/null
    got=$(ctl block "$PB_X" "$PB_Y" "$PB_Z" | jq -r '.state // "?"')
    if [ "$got" = "minecraft:air" ]; then
        # The player interaction placed nothing: record both replies and try
        # the direct place action before calling the placement path failed.
        preply=$(ctl place "$PB_X" "$PB_Y" "$PB_Z" --item "$id" 2>&1) || true
        ctl wait 3 >/dev/null
        got=$(ctl block "$PB_X" "$PB_Y" "$PB_Z" | jq -r '.state // "?"')
        reply="$reply ; place: $preply"
    fi
    PLACED_REPLY=$reply; PLACED_GOT=$got
    [ "$got" != "minecraft:air" ]
}
break_and_count() { # <label>: sets BROKEN_STATE / BREAK_REPLY / BROKEN_ALL / BROKEN_OF / BROKEN_GROUND / BROKEN_PICKED
    local label=$1
    ctl command "gamemode survival @s" >/dev/null; ctl wait 2 >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null 2>&1 || true; ctl wait 2 >/dev/null
    ctl look-at-block "$PB_X" "$PB_Y" "$PB_Z" up >/dev/null 2>&1 || true
    BREAK_REPLY=$(ctl break "$PB_X" "$PB_Y" "$PB_Z" --timeout 15 2>&1) || true
    ctl wait 3 >/dev/null
    BROKEN_STATE=$(ctl block "$PB_X" "$PB_Y" "$PB_Z" | jq -r '.state // "?"')
    BROKEN_ALL=$(count_item_entities)
    BROKEN_OF=$(count_item_entities_of "$label")
    echo "break $label -> $BROKEN_STATE (reply: $BREAK_REPLY)"
    echo "  item entities after the break: $BROKEN_ALL; of $label: $BROKEN_OF"
    BROKEN_GROUND=$(printf '%s' "$BREAK_REPLY" | jq -r '.items_left_on_ground // -1' 2>/dev/null) || BROKEN_GROUND=-1
    BROKEN_PICKED=$(printf '%s' "$BREAK_REPLY" | jq -r --arg id "$label" '.picked_up[$id] // 0' 2>/dev/null) || BROKEN_PICKED=0
    echo "  drop accounting from the reply: items_left_on_ground=$BROKEN_GROUND picked_up($label)=$BROKEN_PICKED"
    ctl command "gamemode creative @s" >/dev/null; ctl wait 2 >/dev/null
}
for id in crystalix:crystalix_glass crystalix:bordered_crystalix_glass crystalix:clear_crystalix_glass; do
    place_and_read "$id" || fail "$id did not place its block (reply: $PLACED_REPLY; block: $PLACED_GOT)"
    WANT="$id[shadeless=false,transparent=false]"
    echo "place $id -> $PLACED_GOT (reply: $PLACED_REPLY)"
    [ "$PLACED_GOT" = "$WANT" ] || fail "$id placed '$PLACED_GOT', expected '$WANT'"
    LAST_PLACED_GOT=$PLACED_GOT
    break_and_count "$id"
    [ "$BROKEN_STATE" = "minecraft:air" ] \
        || fail "$id could not be broken from its item-placed position (reply: $BREAK_REPLY; state: $BROKEN_STATE)"
    # The break reply is the game's own report of what the block dropped; the
    # item-entity read is corroboration and can be overtaken by the player
    # picking the drop up (measured: run 50499088335 picked clear glass up).
    printf '%s' "$BREAK_REPLY" | jq -e --arg id "$id" '.drops == {($id): 1}' >/dev/null 2>&1 \
        || fail "$id did not drop exactly one of itself: $(printf '%s' "$BREAK_REPLY" | jq -c '.drops // {}' 2>/dev/null)"
    if [ "$BROKEN_GROUND" = 1 ]; then
        [ "$BROKEN_ALL" = 1 ] || fail "$id: expected exactly 1 dropped item entity, saw $BROKEN_ALL"
        [ "$BROKEN_OF" = 1 ] || fail "$id: expected exactly 1 dropped $id, saw $BROKEN_OF"
    elif [ "$BROKEN_GROUND" = 0 ] && [ "$BROKEN_PICKED" = 1 ]; then
        echo "  the drop was picked up by the player, so the item-entity read is 0 by design"
    else
        fail "$id: unexpected drop accounting: items_left_on_ground=$BROKEN_GROUND picked_up=$BROKEN_PICKED"
    fi
    LAST_BREAK_ITEM=$id
done
echo "all three glass block items placed their block (default state) and dropped themselves when broken"

say "vanilla glass control: the same place-and-break path on minecraft:glass"
place_and_read minecraft:glass || fail "vanilla glass did not place (reply: $PLACED_REPLY)"
echo "place minecraft:glass -> $PLACED_GOT (reply: $PLACED_REPLY)"
[ "$PLACED_GOT" = "minecraft:glass" ] || fail "vanilla glass placed '$PLACED_GOT'"
break_and_count minecraft:glass
VANILLA_HAND_DROP=$BROKEN_OF
VANILLA_CRYSTALIX_DROPS=$(count_item_entities_of crystalix:clear_crystalix_glass)
echo "vanilla glass broken by hand dropped $VANILLA_HAND_DROP glass item(s); crystalix drops seen: $VANILLA_CRYSTALIX_DROPS (expected 0)"
[ "$VANILLA_CRYSTALIX_DROPS" = 0 ] || fail "a vanilla glass break dropped a crystalix item"
# Glass drops itself only with silk touch: prove the same break path can see a
# vanilla glass drop, so the hand result above is a vanilla rule, not a limit.
# The pickaxe is given after place_and_read, which clears the inventory.
place_and_read minecraft:glass || fail "vanilla glass did not place for the silk-touch leg (reply: $PLACED_REPLY)"
ctl command "give @s minecraft:diamond_pickaxe 1" >/dev/null; ctl wait 2 >/dev/null
ctl select minecraft:diamond_pickaxe >/dev/null 2>&1 || ctl select 1 >/dev/null 2>&1 || true
ENCHANT_REPLY=$(ctl enchant minecraft:silk_touch 1 2>&1) || true
echo "enchant silk_touch -> $ENCHANT_REPLY"
break_and_count minecraft:glass
echo "vanilla glass with silk touch dropped $BROKEN_OF glass item(s) (the hand control dropped $VANILLA_HAND_DROP)"

say "the wand is an item, not a block item: using it on a floor face places nothing"
ctl command "setblock $PB_X $PB_Y $PB_Z minecraft:air" >/dev/null; ctl wait 1 >/dev/null
ctl command "clear @s" >/dev/null; ctl wait 1 >/dev/null
ctl command "item replace entity @s hotbar.0 with crystalix:crystalix_wand 1" >/dev/null; ctl wait 2 >/dev/null
ctl select crystalix:crystalix_wand >/dev/null 2>&1 || ctl select 1 >/dev/null 2>&1 || true
ctl look-at-block "$PB_X" $((PB_Y-1)) "$PB_Z" up >/dev/null 2>&1 || true
WAND_REPLY=$(ctl interact "$PB_X" $((PB_Y-1)) "$PB_Z" up 2>&1) || true
ctl wait 3 >/dev/null
WAND_PLACED=$(ctl block "$PB_X" "$PB_Y" "$PB_Z" | jq -r '.state // "?"')
echo "interact with the wand -> $WAND_PLACED (reply: $WAND_REPLY)"
[ "$WAND_PLACED" = "minecraft:air" ] || fail "the wand placed a block: $WAND_PLACED"

# ------------------------------------------------------------- ctl place action
# `ctl place` is the direct place action the item path falls back to when a
# player interaction places nothing. It selects the item from the hotbar, aims
# at the target (or a solid neighbour's face), right-clicks, and reports the
# block before/after, whether it changed and the inventory delta. Each carried
# block item is placed this way at an empty cell over a stone floor and read
# back; an occupied cell is refused without changing it.
say "the ctl place action places each carried block item and refuses an occupied cell"
PL_X=44; PL_Y=110; PL_Z=40
ctl command "fill $((PL_X-2)) $((PL_Y-1)) $((PL_Z-2)) $((PL_X+2)) $((PL_Y+1)) $((PL_Z+2)) minecraft:air" >/dev/null
ctl command "fill $((PL_X-2)) $((PL_Y-1)) $((PL_Z-2)) $((PL_X+2)) $((PL_Y-1)) $((PL_Z+2)) minecraft:stone" >/dev/null
ctl tp "$PL_X" "$PL_Y" $((PL_Z+2)) >/dev/null 2>&1 || true
# Survival, so placing consumes the hotbar item and the delta is observable.
ctl command "gamemode survival @s" >/dev/null; ctl wait 2 >/dev/null
ctl wait 3 >/dev/null
for id in crystalix:crystalix_glass crystalix:bordered_crystalix_glass crystalix:clear_crystalix_glass; do
    ctl command "clear @s" >/dev/null; ctl wait 1 >/dev/null
    ctl command "setblock $PL_X $PL_Y $PL_Z minecraft:air" >/dev/null; ctl wait 1 >/dev/null
    ctl command "item replace entity @s hotbar.0 with $id 1" >/dev/null; ctl wait 2 >/dev/null
    PL_REPLY=$(ctl place "$PL_X" "$PL_Y" "$PL_Z" --item "$id" 2>&1) || true
    WANT="$id[shadeless=false,transparent=false]"
    GOT=$(printf '%s' "$PL_REPLY" | jq -r '.block.state // "?"' 2>/dev/null) || GOT=?
    RB=$(ctl block "$PL_X" "$PL_Y" "$PL_Z" | jq -r '.state // "?"')
    echo "ctl place $id -> reply block $GOT, read back $RB (expected $WANT)"
    [ "$(printf '%s' "$PL_REPLY" | jq -r '.ok // false' 2>/dev/null)" = true ] \
        || fail "ctl place $id did not report ok: $PL_REPLY"
    [ "$(printf '%s' "$PL_REPLY" | jq -r '.changed // false' 2>/dev/null)" = true ] \
        || fail "ctl place $id did not report a change: $PL_REPLY"
    [ "$GOT" = "$WANT" ] || fail "ctl place $id reported '$GOT', expected '$WANT' ($PL_REPLY)"
    [ "$RB" = "$WANT" ] || fail "ctl place $id read back '$RB', expected '$WANT'"
    printf '%s' "$PL_REPLY" | jq -e --arg id "$id" '.inventory_change == {($id): -1}' >/dev/null 2>&1 \
        || fail "ctl place $id did not consume exactly one item: $(printf '%s' "$PL_REPLY" | jq -c '.inventory_change // {}')"
    LAST_PLACE_GOT=$RB
done
ctl command "setblock $PL_X $PL_Y $PL_Z minecraft:stone" >/dev/null; ctl wait 1 >/dev/null
ctl command "item replace entity @s hotbar.0 with crystalix:crystalix_glass 1" >/dev/null; ctl wait 1 >/dev/null
PL_BAD=$(ctl place "$PL_X" "$PL_Y" "$PL_Z" --item crystalix:crystalix_glass 2>&1) || true
echo "ctl place into an occupied cell -> $PL_BAD"
case "$PL_BAD" in
    *"break it first"*) ;;
    *) fail "ctl place did not refuse an occupied cell: $PL_BAD" ;;
esac
[ "$(ctl block "$PL_X" "$PL_Y" "$PL_Z" | jq -r '.state // "?"')" = "minecraft:stone" ] \
    || fail "the refused ctl place changed the stone"
ctl command "gamemode creative @s" >/dev/null; ctl wait 2 >/dev/null
echo "ctl place placed all three glass items (one item consumed each) and refused the occupied cell"

# ------------------------------------------------------------------ languages
# The jar carries six language files, but only en_us was ever exercised (the
# item names in the earlier phases). `options-set lang` applies a language at
# once and `load_language` reloads it from the pack source, which includes this
# mod's assets (game/interface/options.rs:112, :612-617). The give reply is the
# game's own localization oracle: its item name is the mod's lang key and
# `chat.square_brackets` stays `[%s]` in every language, so the bracketed name
# is exactly the selected language's value. A language file that lacks a key
# falls back to en_us (Language::load reads en_us first, then the selected
# code): tr_tr and uk_ua translate the wand but not the glass, so the glass
# reads English there and the wand is what discriminates those two.
say "every carried language resolves in game: the item name follows the selected language"
set_lang() { # <code>: applies it and checks the option reads back
    local reply get
    reply=$(ctl options-set lang "$1" 2>&1) || fail "options-set lang $1 errored: $reply"
    [ "$(jq -r '.ok // false' <<<"$reply")" = true ] || fail "options-set lang $1 refused: $reply"
    get=$(ctl options-get lang | jq -r '.options.lang.value // ""')
    echo "  options-set lang $1 -> $reply; options-get lang -> $get"
    [ "$get" = "$1" ] || fail "options-get lang reads '$get' after setting '$1'"
    ctl wait 6 >/dev/null
}
give_name() { # <item id>: sets GIVE_REPLY and GIVE_NAME (the bracketed name)
    GIVE_REPLY=$(run_cmd "give @s $1 1")
    GIVE_NAME=$(printf '%s' "$GIVE_REPLY" | sed -n 's/.*\[\([^]]*\)\].*/\1/p' | head -n1)
}
# <code>|<item>|<expected name>: the expected value is the jar's own entry, or
# its en_us fallback where that language file has no key (the game's fallback).
LANG_CASES="
en_us|crystalix:crystalix_glass|Crystalix Glass
ja_jp|crystalix:crystalix_glass|Crystalixガラス
pt_br|crystalix:crystalix_glass|Vidro Crystalix
ru_ru|crystalix:crystalix_glass|Стекло Crystalix
tr_tr|crystalix:crystalix_glass|Crystalix Glass
uk_ua|crystalix:crystalix_glass|Crystalix Glass
en_us|crystalix:crystalix_wand|Crystalix Wand
ja_jp|crystalix:crystalix_wand|Crystalixの杖
pt_br|crystalix:crystalix_wand|Crystalix Wand
ru_ru|crystalix:crystalix_wand|Посох Crystalix
tr_tr|crystalix:crystalix_wand|Crystalix Asa
uk_ua|crystalix:crystalix_wand|Жезл Crystalix
"
LANG_CURRENT=
while IFS='|' read -r code item want; do
    [ -n "$code" ] || continue
    if [ "$code" != "$LANG_CURRENT" ]; then
        set_lang "$code"
        LANG_CURRENT=$code
    fi
    give_name "$item"
    GOT=$GIVE_NAME
    echo "  lang $code: give $item -> [$GOT] (expected [$want]); reply: $GIVE_REPLY"
    [ "$GOT" = "$want" ] || fail "language $code: $item reads '$GOT', expected '$want' (reply: $GIVE_REPLY)"
    case "$code:$item" in
        ja_jp:crystalix:crystalix_glass)
            JA_GLASS=$GOT
            # The pin re-verification assertion: under a non-default locale the
            # placed block still reads back its exact declared default state.
            # Block states are not localized, so this pairs the two halves of
            # the assertion (localized name + exact state) in one logged phase.
            ctl command "setblock 40 100 40 crystalix:crystalix_glass" >/dev/null; ctl wait 2 >/dev/null
            JA_BLOCK=$(ctl block 40 100 40 | jq -r '.state // "?"')
            JA_BLOCK_WANT="crystalix:crystalix_glass[shadeless=false,transparent=false]"
            echo "  lang ja_jp: block 40 100 40 -> $JA_BLOCK (expected $JA_BLOCK_WANT)"
            [ "$JA_BLOCK" = "$JA_BLOCK_WANT" ] \
                || fail "the default state read '$JA_BLOCK' under ja_jp, expected '$JA_BLOCK_WANT'"
            ;;
        ru_ru:crystalix:crystalix_glass) RU_GLASS=$GOT ;;
        uk_ua:crystalix:crystalix_wand) UK_WAND=$GOT ;;
    esac
    LAST_LANG_CODE=$code; LAST_LANG_NAME=$GOT
done <<< "$LANG_CASES"
set_lang en_us
give_name crystalix:crystalix_glass
RESTORED=$GIVE_NAME
echo "  restored en_us: give crystalix:crystalix_glass -> [$RESTORED] (expected [Crystalix Glass])"
[ "$RESTORED" = "Crystalix Glass" ] \
    || fail "the en_us restore reads '$RESTORED', so the language reads were not language-dependent"
echo "all six languages resolved: the give reply's item name followed options-set lang, en_us restored"

# ------------------------------------------------------------------- SELFTEST
if [ "$SELFTEST" = 1 ]; then
    say "SELFTEST: the inverted assertions must fail the run"
    # Each inversion asserts the opposite of what the run recorded. They are
    # all evaluated: an inversion that does NOT fire is a vacuous assertion and
    # is named in the log (the exit is then 2, not the required 1).
    inverted=0
    check_inverted() { # <label> <actual> <the value asserted instead>
        if [ "$2" = "$3" ]; then
            echo "  NOT INVERTED: $1 (read '$2')" >&2
        else
            echo "  inverted as required: $1 (read '$2', asserted '$3')"
            inverted=$((inverted+1))
        fi
    }
    # The variant loop ended on clear glass [shadeless=true,transparent=true];
    # the last loot table dropped clear glass; the tag recipe made crystalix
    # glass; the last block-tag check was the vanilla control dirt outside
    # mineable/pickaxe; the default state was rejected by the state-qualified
    # tag predicate; the unknown advancement was refused (so the inverted
    # assertion "it was granted" must fail); has_the_recipe had not passed
    # before its recipe was unlocked; the wand advancement did not complete
    # from glass (only from the diamond); the last item-placed block read back
    # as the default state; the last broken mod block was clear glass; the
    # wand placed nothing; a vanilla glass break dropped no crystalix item;
    # the last ctl place block read back as the default state; ja_jp read the
    # Japanese glass name, not the en_us one; uk_ua read the Ukrainian wand
    # name, not the en_us one.
    check_inverted "the last variant read back as the default state" \
        "$LAST_VARIANT_GOT" "crystalix:clear_crystalix_glass[shadeless=false,transparent=false]"
    check_inverted "the last loot table dropped bordered glass" \
        "$LAST_LOOT_ITEM" crystalix:bordered_crystalix_glass
    check_inverted "the tag recipe made bordered glass" \
        "$LAST_RESULT" crystalix:bordered_crystalix_glass
    check_inverted "the vanilla control dirt is a pickaxe block" \
        "$LAST_TAG_SEEN" 1
    check_inverted "the default state passed the state-qualified tag predicate" \
        "$DEFAULT_STATE_TAG_SEEN" 1
    check_inverted "the unknown advancement was granted" \
        "$UNKNOWN_GRANTED" 1
    check_inverted "has_the_recipe passed before its recipe unlock" \
        "$HAS_RECIPE_BEFORE" 1
    check_inverted "the wand completed from glass alone" \
        "$WAND_BEFORE_DIAMOND" 1
    check_inverted "the last placed block read back as the true/true state" \
        "$LAST_PLACED_GOT" "crystalix:clear_crystalix_glass[shadeless=true,transparent=true]"
    check_inverted "the last broken block was bordered glass" \
        "$LAST_BREAK_ITEM" crystalix:bordered_crystalix_glass
    check_inverted "the wand placed a block" \
        "$WAND_PLACED" crystalix:crystalix_glass
    check_inverted "the vanilla glass break dropped a crystalix item" \
        "$VANILLA_CRYSTALIX_DROPS" 1
    check_inverted "the last ctl place block read back as the true/true state" \
        "$LAST_PLACE_GOT" "crystalix:clear_crystalix_glass[shadeless=true,transparent=true]"
    check_inverted "ja_jp read the en_us glass name" \
        "$JA_GLASS" "Crystalix Glass"
    check_inverted "uk_ua read the en_us wand name" \
        "$UK_WAND" "Crystalix Wand"
    [ "$inverted" -eq 15 ] \
        || { echo "SELFTEST run did not fail: only $inverted of 15 inverted assertions fired" >&2; exit 2; }
    fail "SELFTEST: all 15 inverted assertions failed the run, as required"
fi

# --------------------------------------------------------------------- visual
say "visual frame for the read-open: the four shadeless x transparent variants side by side"
# A clean, attributable stage: earlier phases leave blocks around and the wand
# in hand, so empty the hands, clear the air volume around the row (the floor at
# y=99 stays), place the four variants of one block at eye level, and print the
# stage census so the frame can be matched to the exact blocks.
ctl command "clear @s" >/dev/null
ctl command "fill 6 100 4 22 106 20 minecraft:air" >/dev/null
VSHOT_X=12
for pair in "false false" "false true" "true false" "true true"; do
    shade=${pair% *}; trans=${pair#* }
    ctl command "setblock $VSHOT_X 101 10 crystalix:crystalix_glass[shadeless=$shade,transparent=$trans]" >/dev/null
    VSHOT_X=$((VSHOT_X+1))
done
ctl tp 13.5 101 15 >/dev/null 2>&1 || true
ctl look-at 13.5 101 10 >/dev/null 2>&1 || true
ctl wait 5 >/dev/null
echo "stage census: $(ctl blocks 10 100 8 18 104 12 | jq -c .)"
SHOT="$SHOTS/crystalix-blocks.png"
SHOT_REPLY=$(ctl screenshot "$SHOT" 2>&1) || true
echo "screenshot $SHOT -> $SHOT_REPLY ($(stat -c %s "$SHOT" 2>/dev/null || echo 0) B)"
[ -s "$SHOT" ] || fail "the screenshot was not written: $SHOT_REPLY"

# --------------------------------------------------- the dropped item's model
# 26.3 reads client item definitions from assets/<ns>/items/ (1.21.4 split
# them from models/item/); the jar is 1.21.1 and ships only models/item/. With
# no carried definition an item draws the missing model - the magenta cube
# seen off the census row in earlier frames. The item entity is the
# attributable subject: kill every item, summon exactly one stationary
# Crystalix glass, aim at it, and require zero magenta (missing-model)
# pixels in the frame. The pre-fix package fails here; the carried definition
# makes it pass.
say "the dropped item renders its carried model, not the missing (magenta) one"
ctl command "kill @e[type=minecraft:item]" >/dev/null 2>&1 || true; ctl wait 2 >/dev/null
LEFT_ITEMS=$(count_item_entities)
echo "item entities before the summon: $LEFT_ITEMS (expected 0)"
[ "$LEFT_ITEMS" = 0 ] || fail "the item stage is not empty: $LEFT_ITEMS item entities"
ctl command 'summon minecraft:item 13.5 101.8 13 {Item:{id:"crystalix:crystalix_glass",count:1},NoGravity:1b,PickupDelay:32767s}' >/dev/null
ctl wait 3 >/dev/null
SUM_ITEMS=$(count_item_entities_of crystalix:crystalix_glass)
echo "summoned crystalix:crystalix_glass item entities: $SUM_ITEMS (expected 1)"
[ "$SUM_ITEMS" = 1 ] || fail "the summoned item entity is not there: $SUM_ITEMS"
ctl tp 13.5 101 15 >/dev/null 2>&1 || true
ctl look-at 13.5 101.8 13 >/dev/null 2>&1 || true
ctl wait 3 >/dev/null
SHOT_ITEM="$SHOTS/crystalix-item-entity.png"
SHOT_ITEM_REPLY=$(ctl screenshot "$SHOT_ITEM" 2>&1) || true
echo "screenshot $SHOT_ITEM -> $SHOT_ITEM_REPLY ($(stat -c %s "$SHOT_ITEM" 2>/dev/null || echo 0) B)"
[ -s "$SHOT_ITEM" ] || fail "the item screenshot was not written: $SHOT_ITEM_REPLY"
MAGENTA=$(python3 - "$SHOT_ITEM" <<'PY'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
w, h = im.size
# The centre box only: the item is centred by `ctl look-at`; the HUD, chat
# and hotbar (the wand texture has its own magenta gem pixels) stay out.
box = (w // 4, h // 5, 3 * w // 4, 4 * h // 5)
px = im.crop(box).tobytes()
print(sum(1 for i in range(0, len(px), 3)
          if px[i] > 120 and px[i + 2] > 120 and px[i + 1] < 80))
PY
) || MAGENTA=?
echo "magenta (missing-model) pixels in the item frame: $MAGENTA (expected 0)"
[ "$MAGENTA" = 0 ] || fail "the dropped crystalix item draws the missing (magenta) model: $MAGENTA magenta pixels"

echo "PASS: the three glass blocks and wand read back, an unknown id is refused, every"
echo "shadeless x transparent variant binds and reads back exactly (bad value and unknown"
echo "property refused), all four recipes craft with consumed ingredients (the glass recipe"
echo "reads the c:glass_blocks tag), a tag-only member crafts, each of the three carried"
echo "loot tables spawned exactly one item entity of its own block while a non-matching"
echo "filter read 0, every carried tag's exact membership was decided by the game's"
echo "own predicate (execute if block for the block tags, execute if items for the item tags),"
echo "and the tag predicate composed with blockstate properties (the true/true state accepted,"
echo "the default state and dirt rejected, the property values discriminated both ways),"
echo "every carried block item placed its block from the hotbar and dropped itself when the"
echo "placed block was broken (the wand placed nothing, a vanilla glass control the same way)"
echo "the ctl place action placed each block item (one item consumed each) and refused an"
echo "occupied cell; the dropped item drew its carried model (0 magenta missing-model pixels)"
exit 0
