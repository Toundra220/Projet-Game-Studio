"""
Rôle    : fabrique les images plein écran du screamer (visage bouche entrouverte,
          puis bouche ouverte au maximum, même cadrage) à partir de la vue de face
          du sprite du monstre (docs/conception/sprite3D du monstre.jpg).
Origine : ÉCRIT (script Python/PIL écrit par Claude Code pour le projet)
Auteur  : Romain Lesur
Date    : 2026-11-28

Usage   : python -I jeux/01-horreur/assets/screamer/source/fabriquer_screamer.py
Besoins : Python 3, Pillow, numpy (rien d'autre).
Sorties : jeux/01-horreur/assets/screamer/screamer_visage.png, screamer_bouche.png,
          source/tete_detouree.png (détourage intermédiaire).

Principe :
  1. détourage du sprite (fond gris uni) par distance à la couleur du fond
     + remplissage depuis les bords ;
  2. projection de la tête dans l'image finale : agrandissement très serré,
     effet « grand-angle collé à la caméra » (le centre gonfle, les bords se
     tassent, ce qui garde le cône visible) et étirement du bas du visage
     pour faire de la place à la mâchoire ;
  3. dessin procédural de la bouche déchirée, des dents, de la bave et du
     rougeoiement des orbites ;
  4. finition « analog horror » : flou de bougé, aberration chromatique,
     étalonnage, vignettage, grain.
On travaille en 2048 px puis on réduit en 1024 px (anticrénelage).
"""

import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ICI = Path(__file__).resolve().parent
DEPOT = ICI.parents[4]  # source -> screamer -> assets -> 01-horreur -> jeux -> dépôt
SPRITE = DEPOT / "docs" / "conception" / "sprite3D du monstre.jpg"
SORTIE = ICI.parent

# ---------------------------------------------------------------- réglages
CROP = (150, 0, 630, 760)      # zone du sprite (vue de face) utilisée, en px réels
UP = 4                          # pré-agrandissement Lanczos de la zone
FOND_GRIS = np.array([147, 147, 147])
SEUIL_FOND = 8                  # écart max à la couleur du fond pour être « fond »

N = 2048                        # taille de travail (carré)
TAILLE_FINALE = 1024
CX_O, CY_O = 1024.0, 1000.0     # centre optique dans l'image de travail
CX_S, CY_S = 390.0, 448.0       # point du sprite placé au centre optique
S0 = 13.0                       # px de travail par px du sprite, au centre
K = 1.15                        # force du grand-angle (0 = aucun)
Y0 = 446.0                      # ligne du sprite sous laquelle on étire la mâchoire
L_RAMPE = 40.0                  # hauteur (px sprite) de la transition d'étirement

YEUX = [(364.0, 429.0), (415.0, 429.0)]   # centres des orbites dans le sprite
RAYON_OEIL = 12.0

ETATS = {
    # nom : étirement vertical (a), élargissement (b), géométrie de la bouche
    # (coins y, demi-largeur, montée du haut, descente du bas : px « étirés »)
    "visage": dict(a=0.30, b=0.05, yc=474.0, wm=38.0, hu=4.0, hl=17.0,
                   bave=3, bougé=0.30, lueur=0.8),
    "bouche": dict(a=0.95, b=0.16, yc=466.0, wm=52.0, hu=12.0, hl=78.0,
                   bave=9, bougé=0.45, lueur=1.0),
}


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- détourage
def detourer(img):
    """Renvoie la zone CROP du sprite en RGBA (fond gris rendu transparent)."""
    zone = img.crop(CROP).convert("RGB")
    a = np.asarray(zone).astype(np.int16)
    diff = np.abs(a - FOND_GRIS).max(axis=2)
    cand = Image.fromarray(((diff <= SEUIL_FOND) * 255).astype(np.uint8), "L").copy()  # copie : sinon floodfill ne modifie rien (Pillow 12)
    w, h = cand.size
    bords = [(x, 0) for x in range(0, w, 5)] + [(x, h - 1) for x in range(0, w, 5)]
    bords += [(0, y) for y in range(0, h, 5)] + [(w - 1, y) for y in range(0, h, 5)]
    for p in bords:
        if cand.getpixel(p) == 255:
            ImageDraw.floodfill(cand, p, 100)
    fond = np.asarray(cand) == 100
    # trous de fond enfermés par les mèches du cou : fond aussi, sauf dans le masque du visage
    yy, xx = np.mgrid[0:h, 0:w]
    dans_visage = ((xx + CROP[0] - 390) / 64.0) ** 2 + ((yy + CROP[1] - 440) / 78.0) ** 2 < 1
    fond |= (diff <= SEUIL_FOND) & ~dans_visage
    alpha = Image.fromarray(((~fond) * 255).astype(np.uint8), "L")
    alpha = alpha.filter(ImageFilter.MinFilter(3))       # retire le liseré gris JPEG
    alpha = alpha.filter(ImageFilter.GaussianBlur(0.7))
    zone.putalpha(alpha)
    return zone


# ---------------------------------------------------------------- projection
def carte_inverse(v, u, a, b):
    """Pour des px de sortie (u, v) : coordonnées dans le sprite (réel)."""
    du = (u - CX_O) / 1024.0
    dv = (v - CY_O) / 1024.0
    f = 1.0 + K * (du * du + dv * dv)
    xs = CX_S + (u - CX_O) * f / S0
    ys = CY_S + (v - CY_O) * f / S0
    dy = ys - Y0
    r = np.clip(dy / L_RAMPE, 0.0, 1.0)
    ysrc = np.where(dy > 0, Y0 + dy / (1.0 + a * r), ys)
    xsrc = CX_S + (xs - CX_S) / (1.0 + b * r)
    return xsrc, ysrc


def vers_sortie(x, y):
    """Sprite « étiré » -> sortie (inverse du grand-angle, par Newton)."""
    qx = (x - CX_S) * S0 / 1024.0
    qy = (y - CY_S) * S0 / 1024.0
    q = math.hypot(qx, qy)
    if q < 1e-9:
        return CX_O, CY_O
    p = q
    for _ in range(30):
        p -= (p * (1 + K * p * p) - q) / (1 + 3 * K * p * p)
    return CX_O + qx / q * p * 1024.0, CY_O + qy / q * p * 1024.0


def projeter(src_prem, a, b):
    """Rééchantillonne la tête (RGBA prémultiplié, float) dans l'image de travail."""
    h, w = src_prem.shape[:2]
    out = np.zeros((N, N, 4), np.float32)
    u = np.arange(N, dtype=np.float32)
    for y0 in range(0, N, 256):
        v, uu = np.meshgrid(np.arange(y0, y0 + 256, dtype=np.float32), u, indexing="ij")
        xs, ys = carte_inverse(v, uu, a, b)
        ax = (xs - CROP[0]) * UP + (UP - 1) / 2
        ay = (ys - CROP[1]) * UP + (UP - 1) / 2
        x0 = np.floor(ax).astype(np.int32)
        yy0 = np.floor(ay).astype(np.int32)
        fx = (ax - x0)[..., None]
        fy = (ay - yy0)[..., None]
        ok = (x0 >= 0) & (yy0 >= 0) & (x0 < w - 1) & (yy0 < h - 1)
        x0 = np.clip(x0, 0, w - 2)
        yy0 = np.clip(yy0, 0, h - 2)
        bloc = (src_prem[yy0, x0] * (1 - fx) * (1 - fy) + src_prem[yy0, x0 + 1] * fx * (1 - fy)
                + src_prem[yy0 + 1, x0] * (1 - fx) * fy + src_prem[yy0 + 1, x0 + 1] * fx * fy)
        bloc[~ok] = 0
        out[y0:y0 + 256] = bloc
    return out


# ---------------------------------------------------------------- outils de dessin
def bruit_basse_freq(rng, taille, echelle, aniso=(1, 1)):
    petit = rng.standard_normal((max(2, taille // (echelle * aniso[1])),
                                 max(2, taille // (echelle * aniso[0])))).astype(np.float32)
    im = Image.fromarray(((petit * 40) + 128).clip(0, 255).astype(np.uint8), "L")
    im = im.resize((taille, taille), Image.BICUBIC)
    return (np.asarray(im).astype(np.float32) - 128) / 40


def masque_poly(points, taille=N):
    m = Image.new("L", (taille, taille), 0)
    ImageDraw.Draw(m).polygon([tuple(p) for p in points], fill=255)
    return np.asarray(m).astype(np.float32) / 255


def composer(rgb, couleur, alpha):
    """rgb (N,N,3) float 0..1 ; couleur (3,) ou (N,N,3) ; alpha (N,N)."""
    a = alpha[..., None]
    return rgb * (1 - a) + np.asarray(couleur, np.float32) * a


def tracer_trait(draw, pts, l0, l1, fill):
    """Polyligne à épaisseur variable (l0 -> l1)."""
    n = len(pts)
    for i in range(n - 1):
        t = i / max(1, n - 2)
        l = l0 + (l1 - l0) * t
        draw.line([pts[i], pts[i + 1]], fill=fill, width=max(1, int(round(l))))
        r = l / 2
        draw.ellipse([pts[i + 1][0] - r, pts[i + 1][1] - r, pts[i + 1][0] + r, pts[i + 1][1] + r], fill=fill)


# ---------------------------------------------------------------- bouche
def contour_bouche(rng, e):
    """Bords haut et bas de la bouche (sprite étiré), du coin gauche au coin droit."""
    n = 60
    xs = np.linspace(-1, 1, n)
    hu = e["hu"] * (1 - xs ** 2) ** 0.7
    hl = e["hl"] * (1 - xs ** 2) ** 0.55
    # déchirure : bruit haute fréquence + quelques encoches
    bruit_h = rng.normal(0, 0.9, n) + 0.6 * np.sin(xs * 23 + 1.3)
    bruit_b = rng.normal(0, 1.1, n) + 0.7 * np.sin(xs * 17 + 0.4)
    for _ in range(4):
        i = rng.integers(5, n - 5)
        bruit_b[i - 1:i + 2] += rng.uniform(2, 4)
        j = rng.integers(5, n - 5)
        bruit_h[j - 1:j + 2] -= rng.uniform(1, 2.5)
    env = (1 - xs ** 2) ** 0.5
    haut = [(CX_S + x * e["wm"], e["yc"] - h + bh * env[i] * 0.6)
            for i, (x, h, bh) in enumerate(zip(xs, hu, bruit_h))]
    bas = [(CX_S + x * e["wm"], e["yc"] + h + bb * env[i])
           for i, (x, h, bb) in enumerate(zip(xs, hl, bruit_b))]
    haut = [vers_sortie(*p) for p in haut]
    bas = [vers_sortie(*p) for p in bas]
    return np.array(haut), np.array(bas)


def dessiner_dent(couche, alpha, base, direction, longueur, demi_larg, courbure, teinte, profondeur):
    """Croc courbe ombré, peint pixel par pixel dans sa boîte englobante."""
    d = direction / np.linalg.norm(direction)
    p = np.array([-d[1], d[0]])
    ts = np.linspace(0, 1, 16)
    gauche, droite = [], []
    for t in ts:
        c = base + d * longueur * t + p * courbure * longueur * t * t
        hw = demi_larg * (1 - t) ** 0.85
        gauche.append(c + p * hw)
        droite.append(c - p * hw)
    poly = gauche + droite[::-1]
    pts = np.array(poly)
    x0, y0 = np.floor(pts.min(0)).astype(int) - 4
    x1, y1 = np.ceil(pts.max(0)).astype(int) + 4
    x0, y0 = max(x0, 0), max(y0, 0)
    x1, y1 = min(x1, N - 1), min(y1, N - 1)
    if x1 <= x0 or y1 <= y0:
        return
    w, h = x1 - x0, y1 - y0
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).polygon([(q[0] - x0, q[1] - y0) for q in poly], fill=255)
    ombre = m.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(2))
    m = np.asarray(m).astype(np.float32) / 255
    ombre = np.asarray(ombre).astype(np.float32) / 255
    yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
    rx, ry = xx - base[0], yy - base[1]
    t = np.clip((rx * d[0] + ry * d[1]) / longueur, 0, 1)
    off = courbure * longueur * t * t
    s = ((rx - p[0] * off) * p[0] + (ry - p[1] * off) * p[1]) / (demi_larg * (1 - t) ** 0.85 + 1e-3)
    s = np.clip(s, -1, 1)
    tache = np.array([88, 70, 48], np.float32) / 255
    ivoire = np.array([196, 186, 160], np.float32) / 255
    pointe = np.array([222, 216, 198], np.float32) / 255
    k1 = smoothstep(0.0, 0.35, t)[..., None]
    k2 = smoothstep(0.35, 1.0, t)[..., None]
    col = tache * (1 - k1) + ivoire * k1
    col = col * (1 - k2) + pointe * k2
    lum = 0.55 + 0.45 * (1 - (s + 1) / 2) ** 0.9            # lumière venant d'un côté
    lum += 0.28 * np.exp(-((s + 0.35) / 0.17) ** 2)           # arête brillante
    lum *= 1 - 0.55 * np.abs(s) ** 4                          # bords qui tournent
    lum *= 0.55 + 0.45 * smoothstep(0.0, 0.3, t)              # ombre de la gencive
    col = col * (lum * teinte * profondeur)[..., None]
    zone = couche[y0:y1, x0:x1]
    za = alpha[y0:y1, x0:x1]
    zone[:] = zone * (1 - 0.75 * ombre[..., None]) + np.array([0.08, 0.03, 0.02]) * 0.75 * ombre[..., None]
    za[:] = np.maximum(za, 0.75 * ombre)
    zone[:] = zone * (1 - m[..., None]) + col * m[..., None]
    za[:] = np.maximum(za, m)


def rangee_dents(rng, couche, alpha, bord, oppose, vers_bas, nb, rapport, profondeur, decal):
    long_bord = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(bord, axis=0), axis=1))])
    total = long_bord[-1]
    pas = total / nb
    for i in range(nb):
        f = (i + 0.5 + rng.uniform(-0.3, 0.3)) / nb
        f = 0.05 + 0.9 * f
        sl = f * total
        j = min(np.searchsorted(long_bord, sl), len(bord) - 2)
        j = max(j, 1)
        base = bord[j].astype(np.float64)
        tang = bord[j + 1] - bord[j - 1]
        tang = tang / (np.linalg.norm(tang) + 1e-9)
        normale = np.array([-tang[1], tang[0]])
        if (normale[1] > 0) != vers_bas:
            normale = -normale
        verticale = np.array([0.0, 1.0 if vers_bas else -1.0])
        direction = normale * 0.55 + verticale * 0.45
        ang = rng.uniform(-0.28, 0.28)
        ca, sa = math.cos(ang), math.sin(ang)
        direction = np.array([direction[0] * ca - direction[1] * sa, direction[0] * sa + direction[1] * ca])
        ouverture = abs(oppose[j][1] - bord[j][1])
        longueur = ouverture * rapport * rng.uniform(0.7, 1.25)
        if rng.random() < 0.15:
            longueur *= 1.45                                   # crocs plus longs, au hasard
        longueur = max(longueur, 18)
        demi = pas * rng.uniform(0.42, 0.62)
        demi = min(demi, longueur * 0.3)
        base = base + direction / np.linalg.norm(direction) * (decal * ouverture - 3)
        teinte = rng.uniform(0.78, 1.05)
        if rng.random() < 0.12:
            teinte *= 0.6                                      # dent pourrie
        dessiner_dent(couche, alpha, base, direction, longueur, demi,
                      rng.uniform(-0.18, 0.18), teinte, profondeur)


def dessiner_bouche(rgb, rng, e, nom, alpha_tete):
    haut, bas = contour_bouche(rng, e)
    poly = list(haut) + list(bas[::-1])
    masque = masque_poly(poly)
    masque_img = Image.fromarray((masque * 255).astype(np.uint8))

    # peau autour : chair à vif rougeâtre et ombre portée
    halo = np.asarray(masque_img.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(28))) / 255.0
    rgb = rgb * (1 - 0.55 * halo[..., None]) + np.array([0.30, 0.06, 0.06]) * 0.45 * halo[..., None]
    halo2 = np.asarray(masque_img.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(6))) / 255.0
    rgb = composer(rgb, [0.22, 0.04, 0.04], 0.6 * halo2)

    # fissures qui partent des coins vers les joues
    fiss = Image.new("L", (N, N), 0)
    dfi = ImageDraw.Draw(fiss)
    for coin, sens in ((haut[0], -1), (haut[-1], 1)):
        for _ in range(3 if nom == "bouche" else 2):
            pts = [tuple(coin)]
            ang = math.radians(rng.uniform(-55, -10))
            x, y = coin
            pas = rng.uniform(10, 15)
            for _ in range(rng.integers(5, 10)):
                ang += rng.uniform(-0.45, 0.45)
                x += sens * math.cos(ang) * pas
                y += math.sin(ang) * pas
                pts.append((x, y))
            tracer_trait(dfi, pts, 9 if nom == "bouche" else 6, 1, 255)
    sur_tete = smoothstep(0.6, 0.95, alpha_tete)          # les fissures restent sur le masque
    fiss_np = np.asarray(fiss) / 255.0 * sur_tete
    fiss_halo = np.asarray(fiss.filter(ImageFilter.GaussianBlur(7))) / 255.0 * sur_tete
    rgb = composer(rgb, [0.35, 0.05, 0.05], 0.5 * fiss_halo)
    rgb = composer(rgb, [0.05, 0.01, 0.01], 0.9 * fiss_np)

    # intérieur : rouge sombre sur les bords, noir au fond de la gorge
    prof = np.asarray(masque_img.filter(ImageFilter.GaussianBlur(60 if nom == "bouche" else 18))) / 255.0
    prof = smoothstep(0.45, 0.95, prof)
    bord_c = np.array([0.30, 0.04, 0.05])
    gorge = np.array([0.01, 0.0, 0.0])
    interieur = bord_c * (1 - prof[..., None]) + gorge * prof[..., None]
    var = bruit_basse_freq(np.random.default_rng(7), N, 24)
    interieur = interieur * (1 + 0.25 * var[..., None]).clip(0.5, 1.5)
    if nom == "bouche":
        # langue sombre au fond, en bas
        cxl = (haut[len(haut) // 2][0] + bas[len(bas) // 2][0]) / 2
        cyl = bas[len(bas) // 2][1] - 0.22 * (bas[len(bas) // 2][1] - haut[len(haut) // 2][1])
        lang = Image.new("L", (N, N), 0)
        ImageDraw.Draw(lang).ellipse([cxl - 230, cyl - 110, cxl + 230, cyl + 150], fill=255)
        lang = np.asarray(lang.filter(ImageFilter.GaussianBlur(40))) / 255.0
        interieur = composer(interieur, [0.22, 0.03, 0.04], 0.55 * lang)
    rgb = composer(rgb, interieur, masque)

    # gencives
    genc = Image.new("L", (N, N), 0)
    dg = ImageDraw.Draw(genc)
    ep = 26 if nom == "bouche" else 12
    dg.line([tuple(p) for p in haut], fill=255, width=ep)
    dg.line([tuple(p) for p in bas], fill=255, width=ep)
    genc = np.asarray(genc.filter(ImageFilter.GaussianBlur(ep / 3))) / 255.0
    rgb = composer(rgb, [0.36, 0.07, 0.08], 0.85 * genc * masque)

    # dents : rangée du fond (sombre) puis rangée de devant
    couche = np.zeros((N, N, 3), np.float32)
    alpha = np.zeros((N, N), np.float32)
    rd = np.random.default_rng(123)       # même graine : mêmes dents dans les deux images
    if nom == "bouche":
        rangee_dents(rd, couche, alpha, haut, bas, True, 15, 0.30, 0.45, 0.10)
        rangee_dents(rd, couche, alpha, bas, haut, False, 13, 0.24, 0.45, 0.10)
        rangee_dents(rd, couche, alpha, haut, bas, True, 21, 0.42, 1.0, 0.0)
        rangee_dents(rd, couche, alpha, bas, haut, False, 18, 0.34, 0.95, 0.0)
    else:
        rangee_dents(rd, couche, alpha, haut, bas, True, 15, 0.70, 1.0, 0.0)
        rangee_dents(rd, couche, alpha, bas, haut, False, 13, 0.62, 0.9, 0.0)
    clip = np.asarray(masque_img.filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.GaussianBlur(1.5))) / 255.0
    rgb = composer(rgb, couche, alpha * clip)

    # bave sombre : filets entre les mâchoires et coulures sur le menton
    bave = Image.new("L", (N, N), 0)
    reflet = Image.new("L", (N, N), 0)
    db, dr = ImageDraw.Draw(bave), ImageDraw.Draw(reflet)
    for _ in range(e["bave"]):
        i = rng.integers(8, len(haut) - 8)
        jdx = int(np.clip(i + rng.integers(-6, 7), 4, len(bas) - 5))
        a_ = haut[i] + np.array([0, (bas[i][1] - haut[i][1]) * rng.uniform(0.05, 0.3)])
        b_ = bas[jdx] - np.array([0, (bas[jdx][1] - haut[jdx][1]) * rng.uniform(0.05, 0.25)])
        ctrl = (a_ + b_) / 2 + np.array([rng.uniform(-60, 60), rng.uniform(20, 80)])
        pts = []
        for t in np.linspace(0, 1, 24):
            q = (1 - t) ** 2 * a_ + 2 * (1 - t) * t * ctrl + t * t * b_
            pts.append((q[0], q[1]))
        l = rng.uniform(3, 7)
        tracer_trait(db, pts, l, l * 0.6, 255)
        tracer_trait(dr, [(x - l * 0.3, y) for x, y in pts], 1.5, 1, 255)
        m = pts[len(pts) // 2 + rng.integers(-4, 5)]
        r = l * rng.uniform(1.2, 2.2)
        db.ellipse([m[0] - r, m[1] - r * 0.8, m[0] + r, m[1] + r * 1.4], fill=255)
    for _ in range(4 if nom == "bouche" else 2):
        i = rng.integers(12, len(bas) - 12)
        x, y = bas[i]
        lg = rng.uniform(60, 220 if nom == "bouche" else 110)
        pts = [(x + math.sin(t * 3) * 6, y - 6 + t * lg) for t in np.linspace(0, 1, 20)]
        l = rng.uniform(8, 14)
        tracer_trait(db, pts, l, l * 0.55, 255)
        fx, fy = pts[-1]
        r = l * 0.8
        db.ellipse([fx - r, fy - r, fx + r, fy + r * 1.5], fill=255)
        tracer_trait(dr, [(px - l * 0.25, py) for px, py in pts[2:]], 2, 1, 255)
    bave = np.asarray(bave.filter(ImageFilter.GaussianBlur(1.2))) / 255.0
    reflet = np.asarray(reflet.filter(ImageFilter.GaussianBlur(0.8))) / 255.0
    rgb = composer(rgb, [0.10, 0.015, 0.012], 0.92 * bave)
    rgb = composer(rgb, [0.55, 0.40, 0.36], 0.35 * reflet * bave)

    # lèvre du bas : liseré de chair qui accroche la lumière
    liser = Image.new("L", (N, N), 0)
    ImageDraw.Draw(liser).line([tuple(p + np.array([0, 4])) for p in bas[3:-3]], fill=255, width=4)
    liser = np.asarray(liser.filter(ImageFilter.GaussianBlur(2))) / 255.0
    rgb = composer(rgb, [0.55, 0.30, 0.28], 0.35 * liser)
    return rgb


def lueur_yeux(rgb, force):
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    for (x, y) in YEUX:
        cx, cy = vers_sortie(x, y)
        bx, _ = vers_sortie(x + RAYON_OEIL, y)
        R = abs(bx - cx)
        d2 = (xx - cx) ** 2 + (yy - cy) ** 2
        creux = np.exp(-d2 / (2 * (R * 0.75) ** 2))          # orbites plus profondes
        rgb = rgb * (1 - 0.6 * creux[..., None])
        g1 = np.exp(-d2 / (2 * (R * 0.22) ** 2)) * 0.55 * force
        g2 = np.exp(-d2 / (2 * (R * 0.05) ** 2)) * 0.85 * force
        sp = np.exp(-((xx - cx + 0.22 * R) ** 2 + (yy - cy + 0.26 * R) ** 2) / (2 * (R * 0.035) ** 2)) * 0.5
        rgb = composer(rgb, [0.45, 0.02, 0.01], g1)
        rgb = composer(rgb, [1.0, 0.25, 0.12], g2)
        rgb = composer(rgb, [0.95, 0.9, 0.85], sp)
    return rgb


# ---------------------------------------------------------------- finition
def finition(img, rng, bouge):
    a = np.asarray(img).astype(np.float32) / 255
    T = a.shape[0]
    # flou de bougé (diagonale légère) + image fantôme décalée
    acc = np.zeros_like(a)
    pas = 9
    for i in range(pas):
        dx, dy = int(round((i - pas // 2) * 1.6)), int(round((i - pas // 2) * 0.5))
        acc += np.roll(np.roll(a, dx, axis=1), dy, axis=0)
    acc /= pas
    a = a * (1 - bouge) + acc * bouge
    fantome = np.roll(np.roll(a, 14, axis=1), -4, axis=0)
    a = a * 0.86 + fantome * 0.14
    # aberration chromatique radiale
    im = Image.fromarray((a.clip(0, 1) * 255).astype(np.uint8))
    r, g, b = im.split()
    def echelle(c, s):
        o = T / 2 * (1 - 1 / s)
        return c.transform(c.size, Image.AFFINE, (1 / s, 0, o, 0, 1 / s, o), Image.BILINEAR)
    im = Image.merge("RGB", (echelle(r, 1.014), echelle(g, 1.007), b))  # échelles >= 1 : pas de bord vide
    a = np.asarray(im).astype(np.float32) / 255
    # étalonnage : courbe en S, ombres vers le bordeaux, hautes lumières ternes
    lum = a.mean(axis=2, keepdims=True)
    a = a * 0.85 + lum * 0.15                         # un peu désaturé
    a = a * np.array([1.03, 0.96, 0.92])
    a = np.clip(a, 0, 1)
    a = a * a * (3 - 2 * a) * 0.55 + a * 0.45         # contraste
    a += np.array([0.035, 0.0, 0.008]) * (1 - lum) ** 3
    # vignettage
    yy, xx = np.mgrid[0:T, 0:T].astype(np.float32)
    rr = np.hypot((xx - T / 2) / (T / 2), (yy - T * 0.42) / (T * 0.6))
    vig = 1 - 0.92 * smoothstep(0.55, 1.18, rr)
    a *= vig[..., None]
    # grain de film (mono, un peu en grappes) + léger grain couleur
    g = rng.standard_normal((T, T)).astype(np.float32)
    gb = np.asarray(Image.fromarray(((g * 40) + 128).clip(0, 255).astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(0.9))).astype(np.float32)
    gb = (gb - 128) / 40 * 2.2
    grain = (0.6 * g + 0.4 * gb) * 0.045
    a += grain[..., None] * (0.6 + 0.4 * (1 - lum))
    a += rng.standard_normal((T, T, 3)).astype(np.float32) * 0.012
    # bandes horizontales façon VHS, très discrètes
    lignes = 1 - 0.035 * (np.arange(T) % 3 == 0)
    a *= lignes[:, None, None]
    return Image.fromarray((a.clip(0, 1) * 255).astype(np.uint8))


# ---------------------------------------------------------------- principal
def fabriquer():
    sprite = Image.open(SPRITE).convert("RGB")
    zone = detourer(sprite)
    # détourage intermédiaire : la tête seule (cône, masque, début du cou)
    zone.crop((300 - CROP[0], 40, 480 - CROP[0], 560)).save(ICI / "tete_detouree.png", optimize=True)

    grand = zone.resize((zone.width * UP, zone.height * UP), Image.LANCZOS)
    g = np.asarray(grand).astype(np.float32) / 255
    prem = np.concatenate([g[..., :3] * g[..., 3:4], g[..., 3:4]], axis=2)

    for nom, e in ETATS.items():
        rng = np.random.default_rng(2026)
        tete = projeter(prem, e["a"], e["b"])
        # fond : noir granuleux tirant sur le bordeaux, avec une lueur sourde derrière
        # la tête pour que la silhouette noire du cône se lise
        yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
        lueur = np.exp(-(((xx - 1024) / 900) ** 2 + ((yy - 520) / 820) ** 2))
        tache = np.clip(1 + 0.22 * bruit_basse_freq(np.random.default_rng(3), N, 64), 0.4, 1.8)
        fond = (np.array([0.03, 0.012, 0.016]) + np.array([0.30, 0.095, 0.105]) * lueur[..., None]) * tache[..., None]
        rgb = tete[..., :3] + fond * (1 - tete[..., 3:4])
        # texture de peau sur le masque pâle (fibres verticales comme le sprite)
        lum = rgb.mean(axis=2)
        peau = smoothstep(0.30, 0.65, lum)
        fib = bruit_basse_freq(np.random.default_rng(11), N, 6, aniso=(1, 5)) * 0.6 + \
            bruit_basse_freq(np.random.default_rng(12), N, 3) * 0.4
        rgb = rgb * (1 + 0.09 * fib * peau)[..., None]
        rgb = lueur_yeux(rgb, e["lueur"])
        rgb = dessiner_bouche(rgb, rng, e, nom, tete[..., 3])
        img = Image.fromarray((rgb.clip(0, 1) * 255).astype(np.uint8))
        img = img.resize((TAILLE_FINALE, TAILLE_FINALE), Image.LANCZOS)
        img = img.filter(ImageFilter.UnsharpMask(radius=2, percent=70, threshold=2))
        img = finition(img, np.random.default_rng(99 if nom == "visage" else 98), e["bougé"])
        chemin = SORTIE / f"screamer_{nom}.png"
        # palette 256 couleurs (MAXCOVERAGE garde mieux les rouges que MEDIANCUT) :
        # environ 400 Ko au lieu de 2 Mo, le grain masque le tramage
        img = img.quantize(256, method=Image.Quantize.MAXCOVERAGE, dither=Image.Dither.FLOYDSTEINBERG)
        img.save(chemin, optimize=True)
        print(chemin, img.size, chemin.stat().st_size // 1024, "Ko")


if __name__ == "__main__":
    fabriquer()
