#!/usr/bin/env python3
"""Prototype du vérificateur de packs du jalon 14 : sert à contrôler le pack
d'exemple et les règles du plan. Le vrai sera core/pack_check.gd."""
import hashlib, json, re, struct, sys
from pathlib import Path

MB = 1 << 20
PACK_BYTES = 4 * MB; JSON_BYTES = 256 * 1024; IMG_BYTES = 64 * 1024; FILES = 600; DEPTH = 12
ID = re.compile(r"[a-z][a-z0-9_]{2,23}"); KEY = re.compile(r"([a-z][a-z0-9_]{2,23}):([a-z0-9_]{1,40}(?:\.[a-z0-9_]{1,24}){0,2})")
PATHS = re.compile(r"(?:pack|blocks|items|recipes|animals|carnet|features)\.json|textures/[a-z0-9_]{1,40}\.png|LICENSE|LISEZMOI\.txt")
COLOR = re.compile(r"#[0-9a-f]{6}")
RESERVED = {"waystone", "minecraft", "core", "game", "res", "user"}
BASE_BLOCKS = set(re.findall(r'^\t\{"key": "([a-z_]+)"', Path(sys.argv[2]).read_text(), re.M)) | {"feather_cushion", "felt", "shell_mosaic"}
NOT_ITEMS = {"air", "water", "totem", "unknown", "waystone_foot", "waystone_dormant", "waystone_lit", "mother_dormant", "mother_lit"}
BASE_ITEMS = {"berries", "mushroom", "seeds", "egg", "baked_egg", "berry_tart", "seed_cake", "shed_antler", "feather", "fleece", "crab_shell", "axe", "pickaxe"}
BLOCK_FIELDS = {"name", "look", "color", "alpha", "top_color", "frame", "speckle", "pattern", "kind", "faces", "emissive", "light", "icon", "station", "cushion", "family", "glean"}
FORBIDDEN = {"unbreakable", "dress", "dress_base", "beam", "mark", "mark_color", "solid", "transparent"}

def depth_ok(b):
    d = 0; s = False; e = False
    for c in b:
        if s:
            if e: e = False
            elif c == 92: e = True
            elif c == 34: s = False
        elif c == 34: s = True
        elif c in b"[{":
            d += 1
            if d > DEPTH: return False
        elif c in b"]}": d -= 1
    return True

def png_ok(b):
    if b[:8] != b"\x89PNG\r\n\x1a\n": return "signature"
    p = 8; n = 0; seen = []
    while p + 12 <= len(b):
        size, tag = struct.unpack(">I4s", b[p:p + 8])
        if size > len(b) - p - 12: return "bloc coupé"
        if tag not in (b"IHDR", b"PLTE", b"tRNS", b"IDAT", b"IEND", b"sRGB", b"gAMA", b"pHYs"): return "bloc %r" % tag
        if not seen:
            if tag != b"IHDR" or size != 13: return "IHDR"
            w, h, bits, ct, _, _, inter = struct.unpack(">IIBBBBB", b[p + 8:p + 21])
            if w != h or w not in (16, 32, 64): return "taille %d x %d" % (w, h)
            if bits != 8 or ct not in (2, 3, 6) or inter: return "format"
        seen.append(tag); p += 12 + size
        if tag == b"IEND": break
    return "" if seen and seen[-1] == b"IEND" and p == len(b) and b"IDAT" in seen else "fin"

def check(files):
    errs = []
    if len(files) > FILES: return ["trop de fichiers"]
    if sum(map(len, files.values())) > PACK_BYTES: return ["trop lourd"]
    data = {}
    for path, b in sorted(files.items()):
        if not PATHS.fullmatch(path): errs.append("chemin refusé : " + path); continue
        if path.endswith(".json"):
            if len(b) > JSON_BYTES or not depth_ok(b): errs.append("json trop gros ou trop profond : " + path); continue
            try: data[path] = json.loads(b.decode("utf-8"))
            except Exception as e: errs.append("%s illisible (%s)" % (path, e)); continue
            if not isinstance(data[path], dict): errs.append("%s : dictionnaire attendu" % path)
        elif path.endswith(".png"):
            r = png_ok(b) if len(b) <= IMG_BYTES else "trop lourde"
            if r: errs.append("%s : %s" % (path, r))
    if errs: return errs
    m = data.get("pack.json", {}); pid = m.get("id", "")
    if m.get("format") != 1: return ["format inconnu"]
    if not ID.fullmatch(str(pid)) or pid in RESERVED: return ["id refusé"]
    if m.get("kind") not in ("content", "world"): errs.append("kind")
    if "features.json" in data and m.get("kind") != "world": errs.append("features.json : pack « world » seulement")
    blocks = data.get("blocks.json", {}).get("blocks", {}); items = data.get("items.json", {}).get("items", {})
    recipes = data.get("recipes.json", {}).get("recipes", []); species = data.get("animals.json", {}).get("species", {})
    stations = {"", "waystone:bench", "waystone:fire"} | {b["station"]["key"] for b in blocks.values() if "station" in b}
    own = set(blocks) | set(items)
    known = own | {"waystone:" + k for k in (BASE_BLOCKS - NOT_ITEMS) | BASE_ITEMS}
    for k in list(blocks) + list(items) + [r["key"] for r in recipes] + list(species):
        mk = KEY.fullmatch(k)
        if not mk or mk.group(1) != pid: errs.append("clé hors du pack : " + k)
    if set(blocks) & set(items): errs.append("même clé pour un bloc et un objet")
    used = set()
    for k, b in blocks.items():
        for f in b:
            if f in FORBIDDEN: errs.append("%s : réglage interdit %s" % (k, f))
            elif f not in BLOCK_FIELDS: errs.append("%s : réglage inconnu %s" % (k, f))
        for c in ("color", "top_color", "frame", "speckle"):
            if c in b and not COLOR.fullmatch(b[c]): errs.append("%s : couleur" % k)
        used |= {"textures/" + f for f in b.get("faces", {}).values()}
    for k, i in items.items():
        if "image" in i.get("icon", {}): used.add("textures/" + i["icon"]["image"])
        if i.get("kind") not in ("food", "material"): errs.append("%s : sorte" % k)
    for f in used - set(files): errs.append("image absente : " + f)
    for r in recipes:
        for e in list(r["in"]) + [r["out"]]:
            if e not in known: errs.append("%s : %s inconnu" % (r["key"], e))
        if r["out"] not in own: errs.append("%s : le résultat doit être du pack" % r["key"])
        if r["station"] not in stations: errs.append("%s : poste %s" % (r["key"], r["station"]))
    for k, s in species.items():
        for e in s.get("likes", []) + ([s["gift"]["item"]] if s.get("gift") else []):
            if e not in known: errs.append("%s : %s inconnu" % (k, e))
    for f in data.get("features.json", {}).get("features", []):
        for e in [f.get("block"), f.get("trunk"), f.get("leaves")]:
            if e and e not in blocks: errs.append("%s : %s doit être un bloc du pack" % (f["key"], e))
    return errs

def fingerprint(files):
    c = hashlib.sha256(b"WSPK1\n")
    for p in sorted(files):
        c.update(p.encode() + b"\0" + struct.pack("<I", len(files[p])) + hashlib.sha256(files[p]).digest())
    return c.hexdigest()

def load(d):
    return {str(p.relative_to(d)): p.read_bytes() for p in Path(d).rglob("*") if p.is_file()}

if __name__ == "__main__":
    root = Path(sys.argv[1])
    for pack in ("embruns", "ambrine"):
        f = load(root / pack)
        print(pack, len(f), "fichiers,", sum(map(len, f.values())), "octets,", check(f) or "valide,", fingerprint(f)[:16])
    good = load(root / "embruns")
    def bad(name, **ch):
        f = dict(good); f.update({k.replace("__", "/"): v for k, v in ch.items()}); print("%-22s" % name, check(f)[:1])
    f = dict(good); f["../x.json"] = b"{}"; print("chemin                ", check(f)[:1])
    f = dict(good); f["textures/a.tres"] = b"x"; print("ressource Godot       ", check(f)[:1])
    f = dict(good); f["blocks.json"] = b"[" * 5000; print("profondeur            ", check(f)[:1])
    f = dict(good); g = bytearray(good["textures/galets.png"]); g[16:20] = struct.pack(">I", 60000); f["textures/galets.png"] = bytes(g); print("image géante          ", check(f)[:1])
    f = dict(good); f["textures/galets.png"] += b"PK\x03\x04"; print("fin d'image prolongée ", check(f)[:1])
    b = json.loads(good["blocks.json"]); b["blocks"]["waystone:stone"] = {"name": "x"}; f = dict(good); f["blocks.json"] = json.dumps(b).encode(); print("clé du jeu            ", check(f)[:1])
    b = json.loads(good["blocks.json"]); b["blocks"]["embruns:four"]["unbreakable"] = True; f = dict(good); f["blocks.json"] = json.dumps(b).encode(); print("incassable            ", check(f)[:1])
