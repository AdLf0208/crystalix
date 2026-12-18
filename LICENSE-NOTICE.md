# Licence notice

Crystalix by **Satherov** — <https://github.com/Satherov/Crystalix>.

The artefact's own `META-INF/neoforge.mods.toml` declares
`license = "LGPLv3"` and `authors = "Satherov"`; the upstream repository ships
the complete **GNU Lesser General Public License, version 3** text (read from
`Satherov/Crystalix` at commit `d9aaaf1bd4b9047762ae503a67c2c2892bb565be`,
file `LICENCE`, 7,670 B). That text is carried verbatim as `LICENSE` in this
port and inside the delivered `.hmod`.

This port is a clean-room Rust/data rewrite of the artefact's **data-tier**
families. Rank 1 (LGPL): publishable under the same licence with the complete
corresponding source; the maintainer's approval (`ARCHITECTURE.md` §8) is
still required. No upstream art was altered — the carried textures, models,
lang and data are the jar's own LGPL files.

Evidence for the reading: `ports/_shared/evidence/crystalix/SOURCE.md` and
`python3 ports/tools/precheck-mod.py crystalix` (LGPL, rank 1).
