#!/usr/bin/env python3
"""Put the LGPL notices inside the delivered `.hmod`.

A downloaded copy must carry the complete licence text and the provenance
notice; the repository's copies do not travel with the archive by themselves.
Deterministic: fixed timestamp and mode, build entry order kept, notices
appended in a fixed order.

    python3 tools/notice.py crystalix.hmod
"""
import hashlib
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
NOTICES = ("LICENSE", "LICENSE-NOTICE.md")
DATE = (2026, 1, 1, 0, 0, 0)


def inject(path: Path) -> dict:
    with zipfile.ZipFile(path) as archive:
        entries = [(info.filename, archive.read(info.filename)) for info in archive.infolist()]
    present = {name for name, _ in entries}
    added = []
    for notice in NOTICES:
        source = ROOT / notice
        if not source.is_file():
            raise SystemExit(f"missing notice for the package: {source}")
        if notice not in present:
            entries.append((notice, source.read_bytes()))
            added.append(notice)
    with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for name, content in entries:
            info = zipfile.ZipInfo(name, DATE)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o100644 << 16
            archive.writestr(info, content)
    return {
        "file": str(path),
        "size": path.stat().st_size,
        "entries": len(entries),
        "added": added,
        "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
    }


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("usage: tools/notice.py <mod>.hmod")
    r = inject(Path(sys.argv[1]))
    print(f"{r['file']} size={r['size']} sha256={r['sha256']} "
          f"entries={r['entries']} notices={'+'.join(r['added']) or 'already inside'}")
