#!/usr/bin/env python3
"""Report off-grid spacing, tiny text and radius drift in CSS/TSX/Dart files.

Usage: ui_audit.py PATH...            (exit 1 when there are findings)
       ui_audit.py --contrast FG BG   (exit 1 below 4.5:1)
"""
import re
import sys
from collections import Counter
from pathlib import Path

RADII = {0, 1, 2, 3, 4, 8, 12, 16, 24, 28, 40, 99, 100, 999, 9999}
SKIP = {"node_modules", ".next", "dist", "build", ".dart_tool", ".git", "vendor"}
CSS_RULE = re.compile(
    r"(?<![\w-])((?:row-|column-)?gap|padding(?:-[a-z]+)*|margin(?:-[a-z]+)*|font-size|border-radius)\s*:([^;}]+)"
)
TAILWIND = re.compile(r"\b(text|gap|p[xytblr]?|m[xytblr]?)-\[([\d.]+(?:px|rem))\]")
DART_SPACE = re.compile(
    r"EdgeInsets\.\w+\(([^()]*)\)|SizedBox\((?:height|width):\s*([\d.]+)\)|\b(?:runS|s)pacing:\s*([\d.]+)"
)


def luminance(color):
    h = color.lstrip("#")
    h = "".join(c * 2 for c in h) if len(h) == 3 else h[:6]
    channels = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    r, g, b = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels]
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    hi, lo = sorted((luminance(a), luminance(b)), reverse=True)
    return (hi + 0.05) / (lo + 0.05)


def on_grid(value):
    return value <= 2 or value % 4 == 0


def lengths(text):
    """CSS lengths in px; negative offsets are ignored."""
    for n, unit in re.findall(r"(?<![\w.-])(\d*\.?\d+)(px|rem)\b", text):
        yield float(n) * (16 if unit == "rem" else 1)


def findings(suffix, text):
    if suffix in {".css", ".scss"}:
        for m in CSS_RULE.finditer(text):
            prop, value = m.groups()
            if "(" in value:
                continue
            for px in lengths(value):
                if prop == "font-size":
                    kind = "text<12" if px < 12 else None
                elif prop == "border-radius":
                    kind = None if px in RADII else "radius"
                else:
                    kind = None if on_grid(px) else "spacing"
                if kind:
                    yield kind, m
                    break
    elif suffix in {".tsx", ".jsx"}:
        for m in TAILWIND.finditer(text):
            px = next(lengths(m.group(2)), 0)
            if m.group(1) == "text" and px < 12:
                yield "text<12", m
            elif m.group(1) != "text" and not on_grid(px):
                yield "spacing", m
    elif suffix == ".dart":
        for m in re.finditer(r"fontSize:\s*([\d.]+)", text):
            if float(m.group(1)) < 12:
                yield "text<12", m
        for m in re.finditer(r"Radius\.circular\(([\d.]+)\)", text):
            if float(m.group(1)) not in RADII:
                yield "radius", m
        for m in DART_SPACE.finditer(text):
            body = next(g for g in m.groups() if g is not None)
            if any(not on_grid(float(n)) for n in re.findall(r"(?<![\w.])\d+(?:\.\d+)?", body)):
                yield "spacing", m


def main(argv):
    if len(argv) == 3 and argv[0] == "--contrast":
        ratio = contrast(argv[1], argv[2])
        text = "PASS" if ratio >= 4.5 else "FAIL"
        large = "PASS" if ratio >= 3 else "FAIL"
        print(f"{ratio:.2f}:1  text {text}  large/UI {large}")
        return int(ratio < 4.5)
    if not argv:
        print(__doc__)
        return 2
    counts = Counter()
    for arg in argv:
        root = Path(arg)
        if not root.exists():
            print(f"not found: {root}", file=sys.stderr)
            return 2
        for path in [root] if root.is_file() else sorted(root.rglob("*")):
            if not path.is_file() or SKIP & set(path.parts):
                continue
            if path.suffix not in {".css", ".scss", ".tsx", ".jsx", ".dart"}:
                continue
            text = path.read_text(encoding="utf-8")
            for kind, m in findings(path.suffix, text):
                counts[kind] += 1
                line = text.count("\n", 0, m.start()) + 1
                print(f"{path}:{line}: {kind}: {' '.join(m.group(0).split())}")
    print("Total: " + (", ".join(f"{k} {v}" for k, v in sorted(counts.items())) or "no findings"))
    return int(bool(counts))


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main(sys.argv[1:]))
