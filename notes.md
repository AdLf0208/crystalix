# Crystalix — port notes

Skills: superpowers/using-superpowers, brainstorming, writing-plans, test-driven-development, systematic-debugging, verification-before-completion; BeautifulRust/rust-best-practices, rust-review, rust-port (loaded; **no Rust code authored** — content/data carry)

Ported from **Crystalix 3.0.3** (NeoForge 1.21.1) by Satherov to Minecraft Java
**26.3** at the campaign SDK pin
**`0a875da91dbb0fdcb7ba8c42c11341aa229af51a`** + horizon-mixins
**`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`** (SDK `api = "0.2"`, package
format 6). **Class `content`, tier `data`** from `ports/ledger.csv` and
`ports/_shared/source-map/atm10-sources.csv`. Approach: the tier's carry-over
shape from `horizon/docs/modpacks.md` — assets, data and content registries,
**no behaviour code**. Nothing was re-tiered.

**Version 0.1.0 — first publication.** `dispatch-gate.py crystalix` printed
"licence → LGPL-3.0-or-later: ok; registry → not on main: a first publication",
so the upstream title is `Add crystalix 0.1.0` when/if upstream is reachable.
Upstream `horizon-rust/horizon-mods` answered HTTP 404 for this wave, so **no
registry or PR API call was made and this package is verified-but-held**. The
registry entry, PR, ledger and `ARCHITECTURE.md` are the orchestrator's.

**Licence: LGPL-3.0-or-later, rank 1.** The jar's `META-INF/neoforge.mods.toml`
says `license = "LGPLv3"` and `authors = "Satherov"`; the upstream repository
ships the GNU LGPL v3 text. `LICENSE` is carried verbatim and `LICENSE-NOTICE.md`
records provenance; both are injected into the delivered `.hmod` (95 entries).
Copyleft is publishable under the same licence **with the complete corresponding
source**, subject to the maintainer's approval (`ARCHITECTURE.md` §8).

## Artefact inventory (read before choosing a family)

`ports/_shared/licence-cache/crystalix-3.0.3.jar`, **817,004 B**,
sha256 `42f97cf776cff8261bf671e64a333bbec65a8bf28e519d39cd958e0af9848e6c`,
**406 entries**. The jar — not the mod's name — decided the slice:

| Family | Entries | Port decision |
|---|---:|---|
| 3 glass blocks (`crystalix_glass`, `bordered_crystalix_glass`, `clear_crystalix_glass`): blockstates, vanilla-format models, 50+ texture files | 3 blockstates, 63 `assets/crystalix` files | **carried** (content registrations on `minecraft:glass`) |
| 1 item `crystalix_wand`: model + texture | 2 | **carried** |
| 4 shaped recipes (`minecraft:crafting_shaped`) | 4 | **carried with dialect rewrite** (below) |
| 3 block loot tables | 3 | **carried with dialect rewrite** (below) |
| tags: `crystalix:{blocks,glass,clear,bordered}` (block+item), `c:glass_blocks`, `minecraft:mineable/pickaxe` | 11 | **carried** |
| 4 recipe advancements | 4 | **carried** |
| 6 languages (`en_us`, `ja_jp`, `pt_br`, `ru_ru`, `tr_tr`, `uk_ua`) | 6 | **carried** |
| `crystalix-fusion-overrides/assets` — 14 `fusion:model` connecting-model overrides | 14 | `not ported (Fusion loader absent; base vanilla-format models carried)` |
| code: `CrystalixGlass` / `CrystalixGlassTile`, `CrystalixWand`, 11 `CSProperties` (colour, ghost, light, conductor, redstone, reinforced, waterloggable, invisible, shadeless, transparent, apply-colourless), 4 network payloads, colour-picker/radial screens, keybinds, Jade + FramedBlocks integrations | 72 `dev/satherov` classes | `not ported (tier data; behaviour/client code exceeds the ledger tier)` |

**Jar-derived asset byte count: all 63 `assets/crystalix` files are the jar's
own bytes** (LGPL art, so carrying is allowed; no regeneration needed). The 14
Fusion overrides are excluded.

The upstream repository (`Satherov/Crystalix`, shallow commit
`d9aaaf1bd4b9047762ae503a67c2c2892bb565be`) was read as an analysis aid only
to confirm property names and defaults; its head is 4.1.1/26.1 with `CX*`
class names, **not** the jar's 3.0.3 `CS*` classes, so the jar remained the
authority. No Java was translated or decompiled; the clone was deleted after
the findings were recorded.

## SDK gate (before content was written)

Grepped `ports/_shared/sdk/0b14f8a/surface.json` and the SDK crates:

- **Present**: content-registry schema `Block.state_properties` /
  `default_state` / `properties` (`horizon-mod-vocab/src/content/content_declarations.rs:174`),
  block/item declarations in `data/<id>/horizon/{block,item}/*.json` (measured
  on `ports/additional_lights` and `ports/herbsandharvest`), and a content mod's
  `capabilities = ["registries"]`. All three glass blocks and the wand are
  expressible — confirmed in game below.
- **Absent**: a recipe-loader dialect accepting 1.21.1 `c:` tags, `{"item":…}`
  ingredient objects, or `conditions:[…]` loot pools — the game logged
  `recipes: invalid ingredient (unresolved tag or malformed input)` and
  `/loot spawn` dropped 0 items. These are pin gaps, not invented symbols;
  the minimal rewrites below close them and are proved in game.
- **Absent**: Fusion's `fusion:model` loader (the override pack is not carried).

## Upstream defects and 26.3 dialect rewrites

1. **`c:` tags in ingredients** — the jar's four recipes name
   `c:gems/amethyst`, `c:gems/diamond`, `c:gems/quartz`, `c:ingots/iron` and
   `c:glass_blocks`. Pin `0a875da` refuses every one:
   `ports/_shared/evidence/crystalix/recipe-tag-gate.log` holds four distinct
   `recipes: invalid ingredient (unresolved tag or malformed input)` lines,
   and the counterfactual recipe produced an empty result cell in game. The
   port rewrites each tag to the exact vanilla item the pack's tag denotes
   (`minecraft:amethyst_shard`, `minecraft:diamond`, `minecraft:quartz`,
   `minecraft:iron_ingot`, `minecraft:glass`) and writes ingredients as 26.3's
   bare strings (`"minecraft:glass"`, `"#crystalix:blocks"` for a tag). A user
   notices that only those vanilla items work, not every mod's tag member.
2. **Self-referential bootstrap** — the jar's standalone `data/c/tags/item/glass_blocks.json`
   contains only `#crystalix:blocks`, so the glass recipe needs a Crystalix
   glass to make the first Crystalix glass. The rewrite above makes the recipe
   start from `minecraft:glass`; the e2e crafts it that way.
3. **Loot-table dialect** — the jar writes `conditions: [{condition: "…"}]`
   and `bonus_rolls`; 26.3 expects `condition: {type: "…"}`. Un-rewritten,
   `/loot spawn crystalix:blocks/clear_crystalix_glass` answered
   `Dropped 0 items`. The port rewrites the discriminator and proves
   `Dropped 1 [Clear Crystalix Glass]` in game.
4. **Declared defaults** — `shadeless=false, transparent=false` are the port's
   declared defaults (the jar's `CSProperties` boolean item extractors default
   to false and the blockstate's four variants are keyed on exactly these two
   flags). The other nine wand-driven properties live in the jar's block
   entity, which the tier does not carry.

`tools/carry.py` performs all three rewrites deterministically and
`tools/carry.py --check` verifies all 92 carried files byte-for-byte.

## Kind decision

**kind `mod`.** Evidence: the delivered `.hmod` has no `[native]` table and no
`src/`, so `cargo horizon-mod check` prints `no code: content only, nothing to
run`; all ported families are registries/assets/data. The ledger's tier is
`data` and the campaign does not re-tier, so the jar's code families are
recorded as `not ported` rather than future native slices. A later maintainer
wanting the wand behaviour must use a **new id**, since the registry refuses
a kind change on a published entry. (Contrast `underground_villages`, whose own
gap list named a native slice and therefore declared `native-mod` at 0.1.0.)

## Verification

- `carry --check`: **92 files byte-identical** to the jar + declarations.
- `cargo horizon-mod check`: `crystalix 0.1.0 (mod, API 0.2, both)`, 56,218 B,
  `no code: content only`, exit 0.
- Both `fits` runs with full 40-hex shas:
  `cargo horizon-mod fits crystalix.hmod --build 0a875da91dbb0fdcb7ba8c42c11341aa229af51a`
  → *"Crystalix is a content mod, with no code to check against a build; `fits` doesn't apply."*
  (`FITS_PIN_EXIT:2`) and
  `--build 0b14f8acfd97fa2c750e42795249dcc981178ca4` → the same answer
  (`FITS_OTHER_EXIT:2`). The brief's "`0a875da made for` / `0b14f8a fits`"
  wording is a **native-package** expectation: a content package has no code to
  check against a build, so this is the honest, accepted answer on both builds — the same accepted result as `underground_villages`,
  `regions_unexplored`, `repurposed_structures` and `xtonesreworked`, and the
  marker `verify-sdk-package.py` reads. There is no Rust unit/clippy/fmt step:
  the port authors no Rust, which the gate records as `content-only package`.
- e2e at pin `0a875da` (unmodded control game + shared ctl, scratch home):
  `e2e-default.log` **PASS + EXIT:0**, `e2e-control.log` **FAIL + EXIT:1**,
  `e2e-selftest.log` **FAIL + EXIT:1**;
  `python3 ports/tools/check-e2e-logs.py crystalix-e2e --strict` →
  `logs=3 ok=3 missing-exit=0 bad-exit=0`.
- Package: `ports/crystalix/crystalix.hmod`, **56,218 B**, sha256
  `22588cd687f18a9b0872a5c560962e3c2f659ca704b9ca03baafae3bed6a7b3d`,
  **95 entries**, `LICENSE` + `LICENSE-NOTICE.md` inside, **no packed Cargo.lock**.
- Shared games: `ports/tools/shared-bin.sh env` resolves to the **1d63e0a5**
  pair (`BUILD-INFO.json horizon_revision = 1d63e0a5…`), which predates the
  flat-`.hmod` pin this package declares, so the e2e uses the pin-matched
  unmodded launcher-export pair at
  `~/.cache/horizon-e2e/0a875da/control/{horizon-client,horizon-ctl}`, as the
  other 0a875da content ports do. Recorded here rather than silently switched.

## Coverage table

| Jar family | Status | Proof / reason |
|---|---|---|
| `crystalix:crystalix_glass` block + blockstate + models | tested | `give`/`ctl block` → `crystalix:crystalix_glass[shadeless=false,transparent=false]` (default leg) |
| `crystalix:bordered_crystalix_glass` | tested | same read-back at a placed position (default leg) |
| `crystalix:clear_crystalix_glass` | tested | same read-back (default leg) |
| `crystalix:crystalix_wand` item | tested | `give` + inventory count = 1 (default leg) |
| recipe `crystalix:crystalix_glass` (count 4) | tested | 3×3 grid from `minecraft:glass` + amethyst; result `crystalix:crystalix_glass` ×4, 0 ingredient cells left |
| recipe `crystalix:bordered_crystalix_glass` (count 4) | tested | grid from glass + iron ingot, result ×4, 0 cells left |
| recipe `crystalix:clear_crystalix_glass` (count 4) | tested | grid from glass + quartz, result ×4, 0 cells left |
| recipe `crystalix:crystalix_wand` (count 1) | tested | grid from 2 glass + diamond + 2 sticks, result ×1, 0 cells left |
| loot table `crystalix:blocks/clear_crystalix_glass` | tested | `/loot spawn …` → `Dropped 1 [Clear Crystalix Glass]`, item entities 0→1 |
| other two loot tables | tested (static) | byte-carried, same rewritten dialect; result item give-able in game |
| `crystalix:*` block/item tags | tested (static) | byte-carried; `crystalix:blocks` resolves in the wand recipe's `g` cell |
| `c:glass_blocks` and the four `c:` ingredient tags | `blocked(c-tags-unadmitted)` | pin logs `invalid ingredient (unresolved tag…)`; rewrites above stand in |
| 4 recipe advancements | tested (static) | byte-carried, no in-game advancement oracle in `ctl` |
| 6 languages | tested (static) | byte-carried; `en_us` names confirmed by in-game item names |
| Fusion override models (14) | `not ported (Fusion loader absent)` | no `fusion:model` loader at the pin; base vanilla-format models carried |
| wand property cycling / off-hand placement | `not ported (tier data)` | needs logic/client code; exceeds the ledger tier |
| block entity properties (colour/ghost/light/conductor/redstone/reinforced/waterloggable/invisible) | `not ported (tier data)` | stored in `CrystalixGlassTile`, not in the jar's data |
| colour-picker + radial screens, keybinds, network payloads | `not ported (tier data)` | client/input code, no parsed client oracle |
| Jade + FramedBlocks integrations | `not ported (tier data)` | parent mods not provided by the pin |

## Publish state

Verified-but-held. Upstream `horizon-rust/horizon-mods` answered HTTP 404 for
this wave, so no registry/PR API call was made. The orchestrator will decide
when to publish `Add crystalix 0.1.0` with this exact sha.

## Next slice

**Family: restore the jar's `c:` recipe ingredients at the next pin** (pin
re-check of the gate above).

- **Exact gap line:** "`blocked(c-tags-unadmitted)` — pin `0a875da` logs
  `recipes: invalid ingredient (unresolved tag or malformed input)` for all
  four `c:` ingredients and `c:glass_blocks` (evidence:
  `ports/_shared/evidence/crystalix/recipe-tag-gate.log`)."
- **Why it fits the tier:** it is pure recipe data — no behaviour code, no
  client half — so it stays inside the ledger's `content`/`data` shape. A new
  SDK that admits `c:` tags should restore the jar's original bytes and make
  the recipe accept any mod's tag member, not just the five rewrite items.
- **Concrete assertion:** at the new pin, put `minecraft:glass` in grid cells
  100/102/106/108 and `minecraft:amethyst_shard` in 101/103/105/107, then
  `ctl click-slot 200` and read
  `ctl ui | jq '[.widgets[]|select(.id=="slot-200")|.stack.item][0]'`:
  it must be `crystalix:crystalix_glass` with count 4 while the rewrite version
  on this pin reads `empty` (counterfactual in `e2e-default.log`'s earlier
  runs). Also assert `ctl logs` has no `invalid ingredient` line for
  `crystalix`.
