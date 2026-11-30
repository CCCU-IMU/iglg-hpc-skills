#!/usr/bin/env python3
"""Strip cell outputs & execution counts from a Jupyter .ipynb before downloading.

Usage:
  python3 strip_nb.py input.ipynb [output.ipynb]
  (if output is omitted, writes <input>.stripped.ipynb)
"""
import json
import os
import sys


def strip_notebook(src: str, dst: str) -> None:
    with open(src, "r", encoding="utf-8") as f:
        nb = json.load(f)
    for cell in nb.get("cells", []):
        if cell.get("cell_type") == "code":
            cell["outputs"] = []
            cell["execution_count"] = None
    with open(dst, "w", encoding="utf-8") as f:
        json.dump(nb, f, ensure_ascii=False, indent=1)
    src_kb = os.path.getsize(src) / 1024.0
    dst_kb = os.path.getsize(dst) / 1024.0
    print(f"Stripped: {src} ({src_kb:.1f} KB) -> {dst} ({dst_kb:.1f} KB)")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python3 strip_nb.py <input.ipynb> [output.ipynb]", file=sys.stderr)
        sys.exit(1)
    inp = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) >= 3 else inp.replace(".ipynb", ".stripped.ipynb")
    strip_notebook(inp, out)
