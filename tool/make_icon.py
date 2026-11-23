"""Genera el icono de MoodyDo: un recorte de la esfera azul.

Claro: esfera con colores profundos sobre blanco. Oscuro: esfera luminosa sobre
negro. Es la misma geometría que lib/widgets/moody_orb.dart, en un instante
fijo. Uso: python tool/make_icon.py
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

RES = os.path.join(os.path.dirname(__file__), '..', 'android', 'app', 'src', 'main', 'res')


def points():
    seed = [7]

    def rnd():
        seed[0] = (seed[0] * 16807) % 2147483647
        return seed[0] / 2147483647

    pts = []
    for j in range(4):
        tx, tz = .5 + j * .7, j * 1.1
        for i in range(46):
            a, w = i / 46 * math.pi * 2, (rnd() - .5) * .16
            x, y, z = math.cos(a), math.sin(a), w
            y, z = y * math.cos(tx) - z * math.sin(tx), y * math.sin(tx) + z * math.cos(tx)
            x, y = x * math.cos(tz) - y * math.sin(tz), x * math.sin(tz) + y * math.cos(tz)
            pts.append((x, y, z, a, j, .6 + rnd() * .8, False))
    for _ in range(60):
        u, t = rnd() * 2 - 1, rnd() * math.pi * 2
        r = math.sqrt(1 - u * u)
        pts.append((r * math.cos(t), u, r * math.sin(t), t, 4, .4 + rnd() * .4, True))
    return pts


def hexrgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def render(size, dark, t=2.3, scale=1.0, background=True):
    s = size * 4  # sobremuestreo
    img = Image.new('RGBA', (s, s), ((5, 7, 11, 255) if dark else (255, 255, 255, 255)) if background else (0, 0, 0, 0))
    layer = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cx = cy = s / 2
    r = s * .34 * scale
    pal = ['#DCEBFF', '#6EA8FF', '#2F5BE0'] if dark else ['#1E55E0', '#4C8DFF', '#A9C3F5']
    # Halo
    halo = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    hd = ImageDraw.Draw(halo)
    hc = hexrgb('#6EA8FF')
    # El halo solo en oscuro: en claro, su azul difuminado volvía grisáceo el
    # fondo blanco del icono.
    if dark:
        hd.ellipse([cx - r * 1.1, cy - r * 1.1, cx + r * 1.1, cy + r * 1.1], fill=hc + (70,))
        halo = halo.filter(ImageFilter.GaussianBlur(r * .35))
        img = Image.alpha_composite(img, halo)
    out = []
    for (x, y, z, a, ring, ps, shell) in points():
        wv = 1 + .05 * math.sin(3 * a + t * 1.7 + ring)
        x, y, z = x * wv, y * wv, z * wv
        ry = t * .32 * (1 + ring * .18) + ring
        x, z = x * math.cos(ry) + z * math.sin(ry), -x * math.sin(ry) + z * math.cos(ry)
        tl = .42
        y, z = y * math.cos(tl) - z * math.sin(tl), y * math.sin(tl) + z * math.cos(tl)
        f = 2.8 / (2.8 - z)
        out.append((cx + x * r * f, cy + y * r * f, z, ps, shell))

    def dots(front):
        for (px, py, z, ps, shell) in out:
            if (z >= 0) != front:
                continue
            dd = (z + 1) / 2
            rad = max(.6, (s / 150) * (.7 + 1.5 * dd) * ps)
            c = pal[0] if dd > .6 else pal[1] if dd > .3 else pal[2]
            alpha = int(255 * min(1, (.35 if shell else .5) + .5 * dd))
            d.ellipse([px - rad, py - rad, px + rad, py + rad], fill=hexrgb(c) + (alpha,))

    dots(False)
    img = Image.alpha_composite(img, layer)
    # Hoja
    leaf = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    ld = ImageDraw.Draw(leaf)
    L = r * .46
    rot = -.35

    def tr(px, py):
        px, py = px * math.cos(rot) - py * math.sin(rot), px * math.sin(rot) + py * math.cos(rot)
        return (cx + px, cy + py)

    def bez(p0, p1, p2, p3, n=40):
        return [tuple((1 - k) ** 3 * p0[i] + 3 * (1 - k) ** 2 * k * p1[i] + 3 * (1 - k) * k * k * p2[i] + k ** 3 * p3[i] for i in range(2)) for k in [j / n for j in range(n + 1)]]

    shape = bez((0, L), (L * .95, L * .45), (L * .85, -L * .55), (L * .12, -L * 1.02)) + bez((L * .12, -L * 1.02), (-L * .55, -L * .7), (-L * .95, L * .2), (0, L))
    poly = [tr(*p) for p in shape]
    if dark:
        glow = Image.new('RGBA', (s, s), (0, 0, 0, 0))
        ImageDraw.Draw(glow).polygon(poly, fill=(80, 255, 180, 140))
        glow = glow.filter(ImageFilter.GaussianBlur(L * .35))
        img = Image.alpha_composite(img, glow)
    # Degradado de la hoja: de claro arriba a profundo abajo.
    grad = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    gp = grad.load()
    top, mid, bot = hexrgb('#D8FFE9'), hexrgb('#38D594'), hexrgb('#0A7A50')
    ys = [p[1] for p in poly]
    y0, y1 = min(ys), max(ys)
    mask = Image.new('L', (s, s), 0)
    ImageDraw.Draw(mask).polygon(poly, fill=255)
    for yy in range(int(y0), int(y1) + 1):
        k = (yy - y0) / max(1, y1 - y0)
        c = tuple(int(top[i] + (mid[i] - top[i]) * k / .45) for i in range(3)) if k < .45 else tuple(int(mid[i] + (bot[i] - mid[i]) * (k - .45) / .55) for i in range(3))
        for xx in range(int(cx - L * 1.3), int(cx + L * 1.3)):
            gp[xx, yy] = c + (255,)
    leaf.paste(grad, (0, 0), mask)
    ld = ImageDraw.Draw(leaf)
    vein = (255, 255, 255, 160)
    ld.line([tr(0, L * .95), tr(L * .15, 0), tr(L * .1, -L * .9)], fill=vein, width=max(2, int(L * .06)), joint='curve')
    ld.line([tr(0, L * .95), tr(-L * .1, L * 1.2), tr(-L * .22, L * 1.32)], fill=(10, 90, 60, 230), width=max(2, int(L * .07)), joint='curve')
    img = Image.alpha_composite(img, leaf)
    layer = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    dots(True)
    img = Image.alpha_composite(img, layer)
    return img.resize((size, size), Image.LANCZOS)


SIZES = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}

if __name__ == '__main__':
    for dpi, px in SIZES.items():
        for night in (False, True):
            folder = os.path.join(RES, f'mipmap-{"night-" if night else ""}{dpi}')
            os.makedirs(folder, exist_ok=True)
            # Icono clásico (cuadrado redondeado lo pone el lanzador).
            render(px, night, scale=1.15).save(os.path.join(folder, 'ic_launcher.png'))
            # Capa de primer plano del icono adaptable (108 dp, zona segura 66 dp).
            render(int(px * 108 / 48), night, scale=.78, background=False).save(os.path.join(folder, 'ic_launcher_foreground.png'))
    # Notificaciones: Android pide un icono pequeño blanco sobre transparente
    # (24 dp); el grande es la esfera a color.
    for dpi, px in {'mdpi': 24, 'hdpi': 36, 'xhdpi': 48, 'xxhdpi': 72, 'xxxhdpi': 96}.items():
        folder = os.path.join(RES, f'drawable-{dpi}')
        os.makedirs(folder, exist_ok=True)
        icon = render(px, False, scale=1.2, background=False)
        alpha = icon.getchannel('A').point(lambda v: 255 if v > 70 else int(v * 255 / 70))
        white = Image.new('RGBA', icon.size, (255, 255, 255, 0))
        white.putalpha(alpha)
        white.save(os.path.join(folder, 'ic_notification.png'))
    render(192, False, scale=1.15).save(os.path.join(RES, 'drawable-xxxhdpi', 'ic_notification_large.png'))
    render(512, False, scale=1.15).save(os.path.join(os.path.dirname(__file__), '..', 'docs', 'icono_claro.png'))
    render(512, True, scale=1.15).save(os.path.join(os.path.dirname(__file__), '..', 'docs', 'icono_oscuro.png'))
    # Web (Netlify): iconos del manifiesto, el de iPhone («Agregar a inicio»,
    # sin transparencia) y el favicon.
    web = os.path.join(os.path.dirname(__file__), '..', 'web')
    for px in (192, 512):
        render(px, False, scale=1.15).save(os.path.join(web, 'icons', f'Icon-{px}.png'))
        # Enmascarable: la esfera dentro de la zona segura (80 %).
        render(px, False, scale=.9).save(os.path.join(web, 'icons', f'Icon-maskable-{px}.png'))
    render(180, False, scale=1.15).convert('RGB').save(os.path.join(web, 'icons', 'apple-touch-icon.png'))
    render(64, False, scale=1.15).save(os.path.join(web, 'favicon.png'))
    print('ok')
