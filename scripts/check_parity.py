#!/usr/bin/env python3
"""Fail if PARITY.md still lists a dashboard surface as missing."""

from pathlib import Path
import sys

path = Path(__file__).resolve().parents[1] / "PARITY.md"
rows = []
for line in path.read_text().splitlines():
    if not line.startswith("|"):
        continue
    cells = [cell.strip() for cell in line.strip().strip("|").split("|")]
    if len(cells) < 2:
        continue
    status = cells[-1].lower()
    if status in {"done", "partial", "missing"}:
        rows.append((cells[0], status))

if not rows:
    print("PARITY.md has no status rows")
    sys.exit(1)

counts = {name: sum(status == name for _, status in rows) for name in ("done", "partial", "missing")}
print(f"{counts['done']} done, {counts['partial']} partial, {counts['missing']} missing, {len(rows)} total")
missing = [name for name, status in rows if status == "missing"]
if missing:
    print("Still missing:")
    for name in missing:
        print(f"- {name}")
    sys.exit(1)
