# Crystalix — validation ladder

| Step | Command (all builds through `build-slot.sh`) | Result |
|---|---|---|
| Carry | `python3 tools/carry.py --check` | 92 files byte-identical to the jar + declarations |
| Package | `build-slot.sh run --job W1-crystalix --port ports/crystalix --step check -- env CARGO_INCREMENTAL=0 …/tools/package.sh` | `Built … crystalix.hmod`; `check` exit 0 |
| SDK check | `cargo horizon-mod check crystalix.hmod` | `crystalix 0.1.0 (mod, API 0.2, both)`, 56,218 B, `no code: content only`, exit 0 |
| Fits pin | `cargo horizon-mod fits crystalix.hmod --build 0a875da91dbb0fdcb7ba8c42c11341aa229af51a` | content mod: "`fits` doesn't apply", `FITS_PIN_EXIT:2` |
| Fits other | `cargo horizon-mod fits crystalix.hmod --build 0b14f8acfd97fa2c750e42795249dcc981178ca4` | content mod: "`fits` doesn't apply", `FITS_OTHER_EXIT:2` |
| Game — default | `build-slot.sh e2e … -- tools/e2e.sh` | PASS + `EXIT:0`; `e2e-default.log` |
| Game — control | `NO_MOD=1 … tools/e2e.sh` | FAIL (expected) + `EXIT:1`; `e2e-control.log` |
| Game — counterfactual | `SELFTEST=1 … tools/e2e.sh` | FAIL (expected) + `EXIT:1`; `e2e-selftest.log` |
| Strict log audit | `python3 ports/tools/check-e2e-logs.py crystalix-e2e --strict` | `logs=3 ok=3 missing-exit=0 bad-exit=0` |
| Package gate | `python3 ports/tools/verify-sdk-package.py crystalix` | **1/1**, sha `22588cd6…bed6a7b3d`, 56,218 B, 95 entries |

Logs: `ports/_shared/evidence/crystalix/{sdk-check.log,sdk-fits-0a875da.log,
sdk-fits-0b14f8a.log,recipe-tag-gate.log}` and
`ports/_shared/evidence/crystalix-e2e/{e2e-default,e2e-control,e2e-selftest}.log`.

Rust unit/clippy/fmt steps do not apply: the package authors no Rust (verified
by `verify-sdk-package.py`'s "content-only package" row), and the ledger tier
is `data`.
