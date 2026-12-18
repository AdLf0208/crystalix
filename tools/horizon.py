#!/usr/bin/env python3
"""The staging shim for a content-only port.

`build-slot.sh e2e` rebuilds a port's game in the same lease so the binary
matches the sources. A content/data port compiles no game: the pin-matched,
*unmodded* control game loads `content/` with `--dev-mod`. Accept `build` as a
no-op and refuse every other staged action, so an accidental native ladder
step cannot silently test a stale binary.
"""
import sys

ACTIONS = {"build", "stage", "check", "test", "ctl", "plan", "lint", "fmt"}
if len(sys.argv) < 2 or sys.argv[1] not in ACTIONS:
    print("usage: tools/horizon.py build   (all other actions are N/A for a content port)",
          file=sys.stderr)
    raise SystemExit(64)
if sys.argv[1] != "build":
    print(f"crystalix: {sys.argv[1]} is not applicable to a content-only port", file=sys.stderr)
    raise SystemExit(64)
print("crystalix: content-only port — no game build; e2e uses the unmodded pin-matched game")
