#!/usr/bin/env python3
"""Ikon és indítókép a kábel-textúrákból: két keresztező kábel, a fejükön fém foglalattal.

Kimenet:
  icon.png (512), icon.ico (Windows), assets/splash.png,
  assets/android/icon_192.png, icon_fg_432.png, icon_bg_432.png (adaptív ikon)
Használat: python3 tools/make_icons.py
"""
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
BG = (14, 23, 28)
PANEL = (17, 29, 35)
GRID = (24, 40, 48)
METAL = (140, 151, 158)
METAL_L = (201, 210, 215)
METAL_D = (52, 61, 67)
SOCKET = (23, 33, 38)
CYAN = (79, 227, 214)

# (textúra, fény színe, fej, irány fokban) - a második van felül
CABLES = [
    ("cable_01.png", (63, 216, 224), (0.74, 0.22), 135),   # cián: jobb felső -> bal alsó
    ("cable_03.png", (255, 138, 61), (0.26, 0.22), 45),    # narancs: bal felső -> jobb alsó
]


def strip(tex_name, length, thick):
    tex = Image.open(ROOT / "textures" / tex_name).convert("RGBA")
    tex = tex.resize((max(1, round(tex.width * thick / tex.height)), thick), Image.LANCZOS)
    s = Image.new("RGBA", (length, thick))
    x = 0
    while x < length:
        s.paste(tex, (x, 0))
        x += tex.width
    mask = Image.new("L", (length, thick), 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle([0, 0, length - 1, thick - 1], radius=thick // 2, fill=255)
    s.putalpha(mask)
    return s


def place(canvas, img, head, angle_deg, length):
    rad = math.radians(angle_deg)
    cx = head[0] + math.cos(rad) * length / 2
    cy = head[1] + math.sin(rad) * length / 2
    rot = img.rotate(-angle_deg, resample=Image.BICUBIC, expand=True)
    canvas.alpha_composite(rot, (round(cx - rot.width / 2), round(cy - rot.height / 2)))


def socket(d, c, r, color):
    x, y = c
    for rr, col in [(r * 1.08, METAL_D), (r, METAL), (r * 0.66, SOCKET), (r * 0.46, color)]:
        d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=col)
    d.arc([x - r * 0.86, y - r * 0.86, x + r * 0.86, y + r * 0.86], 200, 290, fill=METAL_L, width=max(2, int(r * 0.08)))
    w = tuple(int(a + (255 - a) * 0.75) for a in color)
    rr = r * 0.2
    d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=w)


def cables_art(size, with_bg=True, scale=1.0):
    """Két kábel X alakban; scale < 1 a tartalmat középre húzza (adaptív ikon biztonsági zónája)."""
    S = size * 2   # dupla felbontás, a végén kicsinyítünk
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    if with_bg:
        bg = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        d = ImageDraw.Draw(bg)
        d.rounded_rectangle([0, 0, S - 1, S - 1], radius=S // 5, fill=BG + (255,))
        d.rounded_rectangle([S * 0.035, S * 0.035, S * 0.965, S * 0.965], radius=S // 6,
                            fill=PANEL + (255,), outline=METAL + (255,), width=max(2, S // 110))
        step = S // 8
        for k in range(1, 8):
            d.line([(k * step, S * 0.05), (k * step, S * 0.95)], fill=GRID + (255,), width=max(1, S // 400))
            d.line([(S * 0.05, k * step), (S * 0.95, k * step)], fill=GRID + (255,), width=max(1, S // 400))
        img.alpha_composite(bg)

    thick = round(S * 0.13 * scale)
    length = round(S * 1.1)
    off = (1 - scale) / 2
    heads = [((h[0] * scale + off) * S, (h[1] * scale + off) * S) for _, _, h, _ in CABLES]

    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    for k, (tex, col, _, ang) in enumerate(CABLES):
        st = strip(tex, length, thick)
        # fényudvar
        glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        g = Image.new("RGBA", st.size, col + (0,))
        g.putalpha(st.getchannel("A").point(lambda a: a * 0.55))
        place(glow, g.resize((length, thick * 2)), heads[k], ang, length)
        layer.alpha_composite(glow.filter(ImageFilter.GaussianBlur(S * 0.03)))
        if k > 0:
            # rés a felső kábel körül, hogy látsszon, melyik van felül
            gap = Image.new("RGBA", (length + thick // 3, thick + thick // 3), PANEL + (0,))
            m = Image.new("L", gap.size, 0)
            ImageDraw.Draw(m).rounded_rectangle([0, 0, gap.width - 1, gap.height - 1], radius=gap.height // 2, fill=255)
            gap.putalpha(m)
            place(layer, gap, (heads[k][0] - math.cos(math.radians(ang)) * thick / 6,
                               heads[k][1] - math.sin(math.radians(ang)) * thick / 6), ang, gap.width)
        place(layer, st, heads[k], ang, length)

    # a kábelek a panelen belül maradjanak
    clip = Image.new("L", (S, S), 0)
    if with_bg:
        ImageDraw.Draw(clip).rounded_rectangle([S * 0.035, S * 0.035, S * 0.965, S * 0.965], radius=S // 6, fill=255)
    else:
        # háttér nélkül a kábelek lefelé lágyan elhalványulnak
        grad = Image.linear_gradient("L").resize((S, S))      # fentről lefelé 0..255
        clip = grad.point(lambda v: 255 if v < 140 else max(0, int(255 * (235 - v) / 95)))
    layer.putalpha(Image.composite(layer.getchannel("A"), Image.new("L", (S, S), 0), clip))
    img.alpha_composite(layer)

    d = ImageDraw.Draw(img)
    for (_, col, _, _), h in zip(CABLES, heads):
        socket(d, h, thick * 0.95, col)
    return img.resize((size, size), Image.LANCZOS)


def main():
    (ROOT / "assets" / "android").mkdir(parents=True, exist_ok=True)
    icon = cables_art(512)
    icon.save(ROOT / "icon.png")
    icon.save(ROOT / "icon.ico", sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    cables_art(192).save(ROOT / "assets" / "android" / "icon_192.png")
    # adaptív ikon: a tartalom a középső ~66%-ban, a hátteret a rendszer vágja körre/négyzetre
    cables_art(432, with_bg=False, scale=0.62).save(ROOT / "assets" / "android" / "icon_fg_432.png")
    bg = Image.new("RGBA", (432, 432), PANEL + (255,))
    d = ImageDraw.Draw(bg)
    for k in range(1, 8):
        d.line([(k * 54, 0), (k * 54, 432)], fill=GRID + (255,), width=1)
        d.line([(0, k * 54), (432, k * 54)], fill=GRID + (255,), width=1)
    bg.save(ROOT / "assets" / "android" / "icon_bg_432.png")

    # indítókép: a két kábel háttér nélkül, alatta a cím
    W, H = 720, 900
    sp = Image.new("RGBA", (W, H), BG + (255,))
    art = cables_art(560, with_bg=False, scale=0.9)
    sp.alpha_composite(art, ((W - 560) // 2, 40))
    d = ImageDraw.Draw(sp)
    font_path = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
    try:
        f = ImageFont.truetype(font_path, 64)
        f2 = ImageFont.truetype(font_path.replace("-Bold", ""), 26)
    except OSError:
        f = f2 = ImageFont.load_default()
    title = "KÁBELBOGOZÓ"
    tw = d.textlength(title, font=f)
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(glow).text(((W - tw) / 2, 640), title, font=f, fill=CYAN + (160,))
    sp.alpha_composite(glow.filter(ImageFilter.GaussianBlur(10)))
    d.text(((W - tw) / 2, 640), title, font=f, fill=(230, 244, 243))
    sub = "[ betöltés ]"
    d.text(((W - d.textlength(sub, font=f2)) / 2, 740), sub, font=f2, fill=CYAN)
    sp.save(ROOT / "assets" / "splash.png")
    print("kész")


if __name__ == "__main__":
    main()
