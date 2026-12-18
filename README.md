# Crystalix (Horizon port)

A Minecraft 26.3 data carry of **Crystalix 3.0.3** by Satherov
([upstream](https://github.com/Satherov/Crystalix), LGPL-3.0-or-later).

## What this port implements

- three glass blocks — `crystalix:crystalix_glass`,
  `crystalix:bordered_crystalix_glass`, `crystalix:clear_crystalix_glass` —
  with their blockstates, vanilla-format models, textures, six languages and
  the two model-selecting state properties (`shadeless`, `transparent`);
- the `crystalix:crystalix_wand` item;
- all four shaped recipes, three block loot tables, the block/item tags and
  the four recipe advancements.

**Pin rewrite:** this pin's recipe loader refuses every `c:` tag the jar uses
(`recipes: invalid ingredient (unresolved tag or malformed input)`), so each
`c:` ingredient is rewritten to the exact vanilla item the pack's tag denotes
(`c:gems/amethyst` → `minecraft:amethyst_shard`, and so on). This also removes
the jar's self-referential `c:glass_blocks` bootstrap. Evidence and the full
mapping are in `notes.md` and `ports/_shared/evidence/crystalix/recipe-tag-gate.log`.

## What this port does not implement

The wand's property-cycling behaviour, the off-hand application on placement,
the colour-picker/radial screens and keybinds, the block entity's stored
properties (colour, conductor, ghost, light, redstone, reinforced,
waterloggable, invisibility), the Jade and FramedBlocks integrations and the
network payloads. The ledger's tier is `data`: registries and carried data
only. They are listed in `notes.md`'s coverage table with reasons.

## Install

Drop `crystalix.hmod` into the launcher's mod list (or pass it with
`--dev-mod`). One flat package; no `.hnmod`, no build step for the player.

## Layout

`content/` holds the carried assets, data and content manifest; `tools/carry.py`
rebuilds it deterministically from the cached jar (`--check` verifies it);
`tools/package.sh` builds and checks the package; `tools/e2e.sh` is the
in-game scenario. `notes.md` is the full scope, licence and verification
record.
