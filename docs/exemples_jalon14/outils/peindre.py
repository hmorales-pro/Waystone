#!/usr/bin/env python3
"""Peint les images du pack d'exemple « embruns » (aucune image venue d'ailleurs).
PNG minimal : IHDR, IDAT, IEND seulement (la liste que le jeu accepte)."""
import struct, sys, zlib
from pathlib import Path

T = 32

def h(x, y, s):
    v = (s ^ (x * 0x1F1F1F1F) ^ (y * 0x5BD1E995)) & 0xFFFFFFFF
    v = ((v ^ (v >> 15)) * 0x2C1B3C6D) & 0xFFFFFFFF
    v = ((v ^ (v >> 12)) * 0x297A2D39) & 0xFFFFFFFF
    return ((v ^ (v >> 15)) & 0xFFFF) / 0xFFFF

def rgb(s, a=255):
    return [int(s[i:i + 2], 16) for i in (1, 3, 5)] + [a]

def tone(c, k):
    return [max(0, min(255, round(v * (1 + k)))) for v in c[:3]] + [c[3]]

def image(c, n=T):
    return [[list(c) for _ in range(n)] for _ in range(n)]

def rect(im, x, y, w, hh, c):
    for j in range(max(y, 0), min(y + hh, len(im))):
        for i in range(max(x, 0), min(x + w, len(im))):
            im[j][i] = list(c)

def png(path, im):
    n = len(im)
    raw = b"".join(b"\0" + bytes(v for px in row for v in px) for row in im)
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", n, n, 8, 6, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))

def briques(joint, teinte, s):
    """Assises de 8 px, briques de 16 décalées : calepinage du four."""
    im = image(rgb(joint))
    for r in range(4):
        dec = 8 if r % 2 else 0
        for k in range(-1, 3):
            c = tone(rgb(teinte), (h(k, r, s) - 0.5) * 0.18)
            rect(im, k * 16 + dec + 1, r * 8 + 1, 14, 6, c)
            rect(im, k * 16 + dec + 1, r * 8 + 1, 14, 1, tone(c, 0.12))
    return im

def four_cote():
    im = briques("#51463d", "#9a8674", 3)
    for j in range(T):  # bouche en arc, braise au fond
        for i in range(T):
            dx, dy = i - 15.5, j - 21
            if j >= 12 and abs(dx) <= 8 and (j >= 20 or dx * dx + dy * dy * 1.1 <= 78) and j < 29:
                im[j][i] = rgb("#241a15")
    rect(im, 9, 25, 14, 4, rgb("#c4552a")); rect(im, 11, 23, 10, 3, rgb("#f08a3c")); rect(im, 14, 21, 4, 3, rgb("#ffd08a"))
    rect(im, 0, 0, T, 2, rgb("#51463d")); rect(im, 0, 30, T, 2, rgb("#51463d"))
    return im

def four_dessus():
    im = briques("#4a4038", "#7b6c60", 5)
    for j in range(T):
        for i in range(T):
            d = ((i - 15.5) ** 2 + (j - 15.5) ** 2) ** 0.5
            if d < 9: im[j][i] = rgb("#5b5048")
            if d < 6.5: im[j][i] = rgb("#1f1814")
    return im

def sel():
    im = image(rgb("#e9e4dc"))
    for j in range(8):
        for i in range(8):  # gros cristaux de 4 px, trois tons
            rect(im, i * 4, j * 4, 4, 4, tone(rgb("#e9e4dc"), [-0.06, 0.0, 0.05][int(h(i, j, 11) * 2.99)]))
    for k in range(T):
        for a, b in ((k, 0), (k, T - 1), (0, k), (T - 1, k)): im[b][a] = rgb("#c9c0b4")
    return im

def verre():
    im = image(rgb("#8fd0bd", 105))
    for j in range(T):
        for i in range(T):  # vagues lentes, raccord bord à bord
            import math
            v = math.sin(2 * math.pi * (j / T * 2 + 0.12 * math.sin(2 * math.pi * i / T)))
            if v > 0.8: im[j][i] = rgb("#c4ece0", 150)
    for k in range(T):
        for a, b in ((k, 0), (k, T - 1), (0, k), (T - 1, k)): im[b][a] = rgb("#d6f2e8", 200)
    return im

def galets():
    im = image(rgb("#c6bda9"))
    centres = [(4, 4, 5), (14, 3, 4), (24, 5, 6), (8, 13, 5), (19, 13, 5), (29, 15, 4), (3, 22, 4), (13, 23, 6), (24, 24, 5), (30, 29, 4), (5, 30, 4)]
    for j in range(T):
        for i in range(T):
            for n, (x, y, r) in enumerate(centres):
                dx = (i - x + 16) % 32 - 16; dy = (j - y + 16) % 32 - 16
                d = (dx * dx + 1.5 * dy * dy) ** 0.5
                if d < r:
                    im[j][i] = tone(rgb("#93979a"), (h(n, 1, 7) - 0.5) * 0.3 + (0.12 if dy < -r * 0.3 else 0.0))
                    break
    return im

def icone_varech():
    im = image([0, 0, 0, 0])
    for t in range(3):
        for j in range(4, 28):
            x = 8 + t * 7 + round(2.2 * __import__("math").sin(j / 3.2 + t * 1.7))
            rect(im, x, j, 3, 1, tone(rgb("#5d6b34"), 0.1 * (t - 1)))
            if j % 6 == t: rect(im, x + (3 if t % 2 else -2), j, 2, 2, rgb("#8a9a4a"))
    rect(im, 7, 26, 18, 2, rgb("#434d26"))
    return im

def icone_sel():
    im = image([0, 0, 0, 0])
    for n, (x, y, c) in enumerate([(6, 19, 8), (15, 17, 10), (11, 11, 8), (22, 21, 5), (19, 10, 5)]):
        rect(im, x, y, c, c, tone(rgb("#efeae0"), -0.04 * (n % 3))); rect(im, x, y, c, 2, rgb("#ffffff"))
        rect(im, x + c - 2, y + 2, 2, c - 2, rgb("#cfc6b8"))
    return im

if __name__ == "__main__":
    out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
    for nom, im in {"four_cote": four_cote(), "four_dessus": four_dessus(), "sel_tasse": sel(), "verre_de_mer": verre(),
            "galets": galets(), "icone_varech": icone_varech(), "icone_gros_sel": icone_sel()}.items():
        png(out / (nom + ".png"), im)
        print(nom, (out / (nom + ".png")).stat().st_size, "octets")
