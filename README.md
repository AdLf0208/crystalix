# Crystalix (Horizon port)

A Minecraft 26.3 data carry of **Crystalix 3.0.3** by Satherov
([upstream](https://github.com/Satherov/Crystalix), LGPL-3.0-or-later).

## What this port implements

- three glass blocks — `crystalix:crystalix_glass`,
  `crystalix:bordered_crystalix_glass`, `crystalix:clear_crystalix_glass` —
  with their blockstates, vanilla-format models, textures, six languages and
  the two model-selecting state properties (`shadeless`, `transparent`); all
  four `shadeless x transparent` variants of each block are proved in game
  (`notes.md`), and so is the item -> block -> drop path: each block item
  places its block from the hotbar and the broken block drops itself. All six
  carried languages are proved in game through `options-set lang`: each
  language's own item name resolves (with the en_us fallback where a language
  file has no key), and en_us restores;
- the `crystalix:crystalix_wand` item, and the 26.3 client item
  definitions (`assets/crystalix/items/`) for all four items, so each draws
  its carried model instead of the missing (magenta) one - proved in game by
  a magenta-pixel differential on a summoned item entity;
- all four shaped recipes, three block loot tables, the block/item tags
  (including vanilla's `minecraft:mineable/pickaxe`, which the jar extends with
  `#crystalix:blocks`; proved in game both as id membership and as the
  state-qualified predicate `#crystalix:blocks[shadeless=true,transparent=true]`)
  and the four recipe advancements (proved in game: each grants by id, an
  unknown id is refused, a second grant answers "already have it", the
  `has_glass`/`has_diamond`/`has_the_recipe` criteria trigger from glass, a
  diamond and a recipe unlock, and every reward recipe is proved already
  known once its advancement completes).

## Recipe tags

The jar's recipes name `c:` tags (`c:gems/amethyst`, `c:gems/diamond`,
`c:gems/quartz`, `c:ingots/iron`, `c:glass_blocks`). The port keeps them as
tags in 26.3's bare-string ingredient form (`"#c:glass_blocks"`) and declares
the tags the jar does not ship (the jar has only `c:glass_blocks`, which names
`#crystalix:blocks`; `minecraft:glass` is added to it to break the bootstrap).
A recipe therefore accepts every member of a tag, including other mods'
additions, not only one vanilla item. `notes.md` records the dialect rewrite
and the in-game proof.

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
