#!/usr/bin/env python3
"""Carry Crystalix 3.0.3's data-tier families into a flat 26.3 content .hmod.

The jar is the authority; nothing is invented from the mod's name. The three
glass blocks and the wand are declared here with the pin's content schema
(`data/<id>/horizon/block|item/*.json`), and the jar's own assets, recipes,
loot tables, tags, advancements and lang are copied byte-for-byte, with the
26.3 dialect rewrites 26.3's loaders require.

Recorded rewrites and declarations (see notes.md):
  * recipe ingredients are written as 26.3's bare strings
    (`"minecraft:stick"` for an item, `"#c:glass_blocks"` for a tag): the
    jar's 1.21.1 object form ({"item":…}/{"tag":…}) is refused by the loader.
    The jar's tag names are kept, so every member of a `c:` tag works.
  * `c:glass_blocks` shipped by the jar contains only `#crystalix:blocks`, so
    the glass recipe cannot bootstrap. `minecraft:glass` is added to both the
    block and item tag, which is what the pack's other tag contributors supply.
  * the four `c:` ingredient tags the recipes name (`c:gems/amethyst`,
    `c:ingots/iron`, `c:gems/quartz`, `c:gems/diamond`) are not in the jar and
    not in the prepared 26.3 resources, so they are declared here naming the
    vanilla item each modpack tag resolves to (other mods' tag files merge
    with these; a tag member of any mod then matches the recipe).
  * a recipe advancement's `recipe_unlocked` criterion writes its recipe as
    `conditions.recipe` in the jar's 1.21.1 dialect; 26.3 reads
    `conditions.recipes`, so the key is renamed (un-rewritten the criterion
    can never pass).
  * 26.3's client item definitions are `assets/<id>/items/<name>.json`
    (1.21.4 split them from `models/item/`); the jar ships only the model, so
    one definition per carried item model is declared, pointing at it.

`--check` re-derives every file and compares bytes without writing.

    python3 ports/crystalix/tools/carry.py            # write content/
    python3 ports/crystalix/tools/carry.py --check    # verify it is current
"""
from __future__ import annotations

import argparse
import json
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
PORT = ROOT / "ports" / "crystalix"
CONTENT = PORT / "content"
JAR = ROOT / "ports/_shared/licence-cache/crystalix-3.0.3.jar"
ID = "crystalix"

BLOCKS = ("crystalix_glass", "bordered_crystalix_glass", "clear_crystalix_glass")

# The three glass blocks: vanilla `minecraft:glass` template (0.3 strength,
# glass sound, no occlusion), with the jar's own two model-selecting state
# properties. Defaults are false/false: the jar's `CSProperties` boolean item
# extractors default every wand property to false, and the blockstate's four
# variants are keyed by exactly these two flags.
BLOCK_DECL = {
    "template": "minecraft:glass",
    "properties": {
        "hardness": 0.3,
        "explosion_resistance": 0.3,
        "requires_tool": False,
        "map_color": 0,
        "sounds": "minecraft:glass",
    },
    "state_properties": {
        "shadeless": {"type": "boolean"},
        "transparent": {"type": "boolean"},
    },
    "default_state": {"shadeless": "false", "transparent": "false"},
    "item": True,
}
ITEM_DECL = {"template": "minecraft:stick", "max_stack_size": 1}

# The jar's `c:` tags, declared so the tag-based recipes resolve. Each names the
# vanilla item the ATM10 pack's tag denotes; other mods' tag files merge with
# these at load, so their members match too. The jar's standalone
# `c:glass_blocks` contains only `#crystalix:blocks`, which makes the glass
# recipe self-referential; minecraft:glass breaks that bootstrap.
FIX_TAGS: dict[str, dict] = {
    "data/c/tags/block/glass_blocks.json": {
        "values": ["minecraft:glass", "#crystalix:blocks"]
    },
    "data/c/tags/item/glass_blocks.json": {
        "values": ["minecraft:glass", "#crystalix:blocks"]
    },
    "data/c/tags/item/gems/amethyst.json": {"values": ["minecraft:amethyst_shard"]},
    "data/c/tags/item/gems/diamond.json": {"values": ["minecraft:diamond"]},
    "data/c/tags/item/gems/quartz.json": {"values": ["minecraft:quartz"]},
    "data/c/tags/item/ingots/iron.json": {"values": ["minecraft:iron_ingot"]},
}


def rendered() -> dict[str, bytes]:
    out: dict[str, bytes] = {}
    with zipfile.ZipFile(JAR) as zf:
        names = set(zf.namelist())
        # Every jar-owned asset and data file, exactly as shipped. The Fusion
        # override resource-pack folder is deliberately excluded: Fusion is an
        # optional integration, and the base models are plain vanilla JSON.
        # Additions to vanilla's own tags (`data/minecraft/tags/…`) are carried
        # too: a content mod may write the `minecraft` namespace for tags, and
        # `mineable/pickaxe` (values `#crystalix:blocks`) is the jar's only one.
        for name in sorted(names):
            if not (
                name.startswith(f"assets/{ID}/")
                or name.startswith(f"data/{ID}/")
                or name.startswith("data/minecraft/tags/")
            ):
                continue
            if name.endswith("/"):
                continue
            data = zf.read(name)
            if name.startswith("data/crystalix/loot_table/") and name.endswith(".json"):
                doc = json.loads(data)
                # 26.3's loot dialect uses `condition` (singular) where 1.21.1
                # wrote `conditions: [...]`. The un-rewritten table is accepted
                # by `check` but `/loot spawn` drops 0 items (e2e evidence).
                for pool in doc.get("pools", []):
                    conds = pool.pop("conditions", None)
                    if conds:
                        main = conds[0] if len(conds) == 1 else {
                            "type": "minecraft:all_of", "terms": conds
                        }
                        # The jar writes the condition discriminator as
                        # `"condition"`; 26.3 expects `"type"`.
                        if "condition" in main and "type" not in main:
                            main["type"] = main.pop("condition")
                        pool["condition"] = main
                    pool.pop("bonus_rolls", None)
                data = (json.dumps(doc, indent=2) + "\n").encode()
            if name.startswith("data/crystalix/recipe/") and name.endswith(".json"):
                doc = json.loads(data)
                # 26.3's recipe dialect writes ingredients as bare strings:
                # `"minecraft:glass"` for an item, `"#crystalix:blocks"` for a
                # tag. The jar's 1.21.1 object form (`{"item":…}`/`{"tag":…}`)
                # is refused as "invalid ingredient (unresolved tag or
                # malformed input)" by the pin's loader. The tag is kept as a
                # tag: any member of c:glass_blocks etc. matches, not only one
                # hard-coded vanilla item.
                for symbol, ingredient in doc.get("key", {}).items():
                    if not isinstance(ingredient, dict):
                        continue
                    tag = ingredient.get("tag")
                    if tag:
                        doc["key"][symbol] = f"#{tag}"
                    elif "item" in ingredient:
                        doc["key"][symbol] = ingredient["item"]
                data = (json.dumps(doc, indent=2) + "\n").encode()
            if name.startswith(f"data/{ID}/advancement/") and name.endswith(".json"):
                doc = json.loads(data)
                # 26.3's recipe_unlocked criterion reads `conditions.recipes`
                # (a string) - horizon-client tests `c["recipes"]` when a
                # recipe is unlocked. The jar's 1.21.1 dialect writes
                # `conditions.recipe`, so un-rewritten the criterion can never
                # pass (the advancement only completes through its OR-ed
                # has_glass/has_diamond half). Measured in game: has_the_recipe
                # stayed 0 while its recipe was unlocked.
                for criterion in doc.get("criteria", {}).values():
                    cond = criterion.get("conditions")
                    if isinstance(cond, dict) and "recipe" in cond:
                        cond["recipes"] = cond.pop("recipe")
                data = (json.dumps(doc, indent=2) + "\n").encode()
            out[name] = data
        for name, doc in FIX_TAGS.items():
            out[name] = (json.dumps(doc, indent=2) + "\n").encode()
        # 26.3 reads client item definitions from assets/<id>/items/<name>.json
        # (1.21.4 split them from models/item/). The jar is 1.21.1 and ships
        # only models/item/, so every carried item model gets its definition
        # pointing at it. Without one the item draws the missing (magenta)
        # model in the hotbar, in hand and as a dropped entity.
        model_prefix = f"assets/{ID}/models/item/"
        for name in sorted(names):
            if not (name.startswith(model_prefix) and name.endswith(".json")):
                continue
            item = name[len(model_prefix):-len(".json")]
            out[f"assets/{ID}/items/{item}.json"] = (
                json.dumps(
                    {"model": {"type": "minecraft:model", "model": f"{ID}:item/{item}"}},
                    indent=2,
                )
                + "\n"
            ).encode()
        for block in BLOCKS:
            p = f"data/{ID}/horizon/block/{block}.json"
            out[p] = (json.dumps(BLOCK_DECL, indent=2, sort_keys=True) + "\n").encode()
        p = f"data/{ID}/horizon/item/crystalix_wand.json"
        out[p] = (json.dumps(ITEM_DECL, indent=2, sort_keys=True) + "\n").encode()
    return out


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()
    files = rendered()
    if args.check:
        bad = []
        for rel, want in files.items():
            p = CONTENT / rel
            if not p.is_file() or p.read_bytes() != want:
                bad.append(rel)
        extra = []
        for p in sorted(CONTENT.rglob("*")):
            if not p.is_file() or p.suffix == ".hmod":
                continue
            rel = p.relative_to(CONTENT).as_posix()
            if rel not in files and rel not in ("horizon-mod.toml",):
                extra.append(rel)
        if bad or extra:
            print(f"carry --check: {len(bad)} wrong/missing, {len(extra)} unexpected")
            for r in bad[:20]:
                print("  changed:", r)
            for r in extra[:20]:
                print("  extra:  ", r)
            return 1
        print(f"carry --check: {len(files)} files byte-identical to the jar + declarations")
        return 0
    for rel, data in files.items():
        p = CONTENT / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        if not p.is_file() or p.read_bytes() != data:
            p.write_bytes(data)
    print(f"carried {len(files)} files into {CONTENT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
