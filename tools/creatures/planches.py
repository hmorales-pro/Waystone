#!/usr/bin/env python3
"""Monte les planches des silhouettes (1600 points de large) :
  python3 tools/creatures/planches.py DOSSIER_DES_IMAGES DOSSIER_DE_SORTIE
Images de tools/silhouettes.gd, polices du jeu ; il faut Pillow. Écrit une page
HTML par créature, à photographier avec un navigateur (voir la fin)."""
import pathlib, sys
from PIL import Image

ici = pathlib.Path(__file__).resolve().parents[2]
src, out = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2]).resolve()
# (x, y, largeur, hauteur) dans l'image de 1280 x 720
COUPES = {
    "dragon": {"loin": (292, 105, 760, 437), "pres": (130, 90, 1000, 575)},
    "tortue": {"loin": (270, 100, 980, 563), "pres": (150, 40, 1130, 650)},
    "geant": {"loin": (210, 112, 800, 460), "pres": (60, 85, 1010, 581)},
}
CENT = (390, 285, 500, 150)
PLANCHES = {
    "dragon": ("Le dragon des cimes", "Près de 30 blocs de long, queue comprise. Le Passeur, en bas à gauche, fait 1,75 bloc.", [
        ("A", "L'éperon ailé", "Quatre pattes, un long cou, de larges ailes en ardoises qui se recouvrent. Il pose une aile au sol : c'est la passerelle pour monter."),
        ("B", "Le ruban des crêtes", "Pas de pattes : un long corps en arches et trois paires d'ailes en feuilles. Posé, on peut passer sous lui."),
        ("C", "Le grand toit", "Le corps et les ailes d'une seule pièce. Posé, il devient un toit d'ardoise : on s'abrite dessous, il baisse la tête vers toi."),
    ], "A", "On voit « dragon » tout de suite, de loin comme de près, et l'aile-passerelle dit sans un mot qu'il est gentil. "
       "C est le plus original, mais en vol il fait un peu raie. B, au loin, peut passer pour une libellule."),
    "tortue": ("La tortue-île", "Le dos fait 16 blocs sur 12. Le radeau donne l'échelle.", [
        ("A", "La barque retournée", "Une coque de bateau renversée, ses planches, sa quille au sommet, et un arbre penché comme un mât."),
        ("B", "L'anse", "Deux collines et, au milieu, un petit port d'eau calme. De loin, on dirait deux îlots reliés par un pont."),
        ("C", "La famille d'îlots", "Une mère large et basse comme un galet, et trois petits qui suivent, chacun avec son arbuste."),
    ], "C", "C'est la plus tendre, et la meilleure surprise : on croit voir quatre îlots, et ils se mettent à avancer ensemble. "
       "Elle demande un peu plus de travail (quatre corps au lieu d'un). A est la plus simple et reste une très bonne tortue."),
    "geant": ("Le géant de mousse", "Environ 13 blocs de haut, plus que les arbres. En bas, il s'est penché vers toi.", [
        ("A", "Le voûté", "Deux longues jambes, un gros dos rond où pousse un arbuste, et deux mains jointes qui se tendent."),
        ("B", "Le saule qui marche", "On croit voir un saule pleureur. Puis il fait un pas, et deux mains sortent des branches."),
        ("C", "L'arche", "Il marche sur ses jambes et ses très longs bras. On passe sous son dos comme sous un pont."),
    ], "A", "Son geste se comprend d'un coup : il se penche et il offre. C'est aussi le plus rassurant. "
       "B se cache le mieux dans la forêt, mais la nuit ses branches pendantes peuvent faire peur. C ressemble plus à une bête qu'à un géant."),
}
CSS = """
@font-face{font-family:T;src:url('%(p)s/bellota_bold.woff2')}
@font-face{font-family:C;src:url('%(p)s/alegreya_sans_medium.woff2')}
@font-face{font-family:C;font-weight:bold;src:url('%(p)s/alegreya_sans_bold.woff2')}
*{box-sizing:border-box;margin:0}body{width:1600px;background:#f4ead6;color:#3a2a1c;font:26px/1.28 C;padding:36px 32px}
h1{font:56px/1.1 T}.s{margin:6px 0 22px;color:#6b5540}.g{display:grid;grid-template-columns:repeat(3,1fr);gap:0 20px}
.c{padding:12px;border-radius:14px;border:4px solid transparent}.r{border-color:#b5642c;background:#fbf4e6}
h2{font:36px/1.15 T;margin-bottom:10px}h2 b{display:inline-block;width:50px;height:50px;line-height:50px;text-align:center;border-radius:25px;background:#3a2a1c;color:#f4ead6;margin-right:10px;font:32px/48px T}
.r h2 b{background:#b5642c}img{display:block;width:100%%;border-radius:8px}.l{font-size:22px;color:#6b5540;margin:5px 0 14px}
.d{min-height:135px}.q{margin-top:22px;padding:20px 26px;background:#fbf4e6;border-left:8px solid #b5642c;border-radius:8px}.q b{font-size:30px}
"""


def coupe(q, l, p, b):
    f = out / f"_{q}_{l}_{p}.png"
    Image.open(src / f"{q}_{l}_{p}.png").convert("RGB").crop((b[0], b[1], b[0] + b[2], b[1] + b[3])).save(f)
    return f.as_uri()


for q, (titre, taille, props, choix, raison) in PLANCHES.items():
    h = f"<meta charset=utf-8><style>{CSS % {'p': (ici / 'client/polices').as_uri()}}</style><h1>{titre}</h1><p class=s>{taille}</p><div class=g>"
    for l, nom, texte in props:
        h += f"<div class='c {'r' if l == choix else ''}'><h2><b>{l}</b>{nom}</h2><p class=d>{texte}</p>"
        for p, leg in (("loin", "De loin (image rapprochée)"), ("pres", "De près, avec le Passeur")):
            h += f"<img src='{coupe(q, l, p, COUPES[q][p])}'><p class=l>{leg}</p>"
        h += f"<img src='{coupe(q, l, 'cent', CENT)}'><p class=l>À 160 blocs, comme en jeu</p></div>"
    h += f"</div><div class=q><b>Mon conseil : {choix}.</b> {raison}</div>"
    (out / f"{q}.html").write_text(h, encoding="utf-8")
# Puis, pour chaque page : une capture de 1600 points de large, page entière.
