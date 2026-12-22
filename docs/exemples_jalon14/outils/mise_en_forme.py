#!/usr/bin/env python3
"""Range les JSON d'un pack : une valeur tient sur une ligne si elle y rentre."""
import json, sys
from pathlib import Path
W = 116
def one(v): return json.dumps(v, ensure_ascii=False, separators=(", ", ": "))
def fmt(v, col=0, depth=0, base=0):
    """`col` : colonne où commence la valeur ; `base` : retrait du parent."""
    s = one(v)
    if not isinstance(v, (dict, list)) or not v or (depth >= 2 and col + len(s) + 1 <= W): return s
    items = list(v.items()) if isinstance(v, dict) else [(None, x) for x in v]
    o, c = "{}" if isinstance(v, dict) else "[]"
    ind = base + 2
    if depth < 2:  # niveaux du fichier : une entrée par ligne
        parts = []
        for k, x in items:
            key = one(k) + ": " if k is not None else ""
            parts.append(" " * ind + key + fmt(x, ind + len(key), depth + 1 if k is not None or depth == 0 else 2, ind))
        return o + "\n" + ",\n".join(parts) + "\n" + " " * base + c
    out = o; cur = col + 1; first = True
    for k, x in items:  # une entrée : remplie comme un paragraphe
        key = one(k) + ": " if k is not None else ""
        flat = key + one(x)
        if not first: out += ","; cur += 1
        if not first and (cur + 1 + len(flat) + 2 > W):
            out += "\n" + " " * ind; cur = ind
        elif not first: out += " "; cur += 1
        t = key + fmt(x, cur + len(key), depth + 1, ind) if cur + len(flat) + 2 > W else flat
        out += t; cur = len(t.split("\n")[-1]) + (0 if "\n" in t else cur); first = False
    return out + c
for p in sorted(Path(sys.argv[1]).glob("*/*.json")):
    d = json.loads(p.read_text())
    if p.name == "pack.json": t = "{\n  " + ",\n  ".join(fmt({k: v for k, v in g}, 0, 2)[1:-1] for g in (list(d.items())[:5], list(d.items())[5:])) + "\n}\n"
    else: t = fmt(d) + "\n"
    assert json.loads(t) == d; p.write_text(t); print(p.parent.name, p.name, t.count("\n"), max(map(len, t.split("\n"))))
