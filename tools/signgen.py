#!/usr/bin/env python3
## v57: regenerates all 236 shop sign artworks procedurally.
## Real Arabic shaping via libraqm, per-trade palettes, several layout
## archetypes, ornaments and trade emblems. Output overwrites assets/signs.
import math, os, re, sys, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from signgen_names import NAMES

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTS = os.path.join(ROOT, "assets", "fonts")
OUT = os.path.join(ROOT, "assets", "signs")
W = 512

def font(name, size):
    return ImageFont.truetype(os.path.join(FONTS, name), size, layout_engine=ImageFont.Layout.RAQM)

F_DISPLAY = "Lalezar-Regular.ttf"
F_AR = "Almarai-Bold.ttf"
F_LAT = "Rajdhani-Bold.ttf"
F_LAT2 = "BarlowCondensed-SemiBold.ttf"

PALETTES = {  # per trade: list of (bg1, bg2, frame, text, accent)
"pharmacy": [((8,90,50),(20,130,74),(212,175,55),(255,255,255),(120,220,160)), ((6,60,90),(10,100,140),(230,230,230),(255,255,255),(120,200,255)), ((90,10,20),(150,25,35),(240,220,180),(255,255,255),(255,180,120))],
"ahwa": [((46,26,14),(84,52,26),(200,160,90),(250,240,220),(220,180,110)), ((30,20,40),(60,35,70),(210,180,120),(250,240,225),(200,150,90)), ((15,45,30),(30,80,50),(215,180,100),(250,245,230),(190,160,90))],
"bakery": [((120,60,15),(170,95,25),(255,230,170),(255,250,235),(255,210,120)), ((80,40,10),(130,75,20),(240,215,160),(255,248,230),(230,180,90))],
"resto": [((60,10,10),(110,20,15),(215,175,55),(255,245,225),(240,150,80)), ((20,35,60),(35,65,100),(220,190,120),(255,245,230),(140,190,240)), ((45,25,55),(80,45,95),(230,200,140),(255,245,230),(200,140,220))],
"fastfood": [((140,20,20),(190,40,25),(255,210,60),(255,255,255),(255,180,60)), ((15,80,45),(25,120,65),(255,200,70),(255,255,250),(255,220,100))],
"grill": [((35,20,12),(70,35,18),(255,140,40),(255,240,220),(255,100,30)), ((15,15,18),(35,35,40),(230,120,40),(250,245,235),(255,140,50))],
"juice": [((180,80,10),(230,130,20),(255,255,200),(255,255,255),(120,220,80)), ((10,90,90),(20,140,140),(255,230,150),(255,255,255),(255,190,80))],
"sweets": [((90,25,60),(140,45,90),(255,215,150),(255,250,245),(255,170,200)), ((140,60,20),(190,100,35),(255,235,190),(255,250,240),(255,200,120))],
"market": [((10,60,110),(20,100,170),(255,200,50),(255,255,255),(255,220,90)), ((150,25,25),(200,45,40),(255,240,180),(255,255,255),(255,215,90)), ((15,90,60),(30,130,85),(255,225,140),(255,255,250),(255,210,100))],
"fashion": [((25,25,30),(50,50,60),(220,190,140),(245,240,235),(210,170,120)), ((70,15,45),(110,30,75),(240,210,160),(255,248,245),(230,160,200))],
"fabric": [((80,30,60),(120,50,90),(240,215,170),(255,248,240),(220,160,200)), ((40,60,90),(65,95,135),(235,215,175),(255,250,245),(150,190,235))],
"shoes": [((45,30,20),(75,50,32),(225,195,150),(250,245,235),(200,160,110))],
"perfume": [((30,20,50),(55,40,90),(230,200,140),(250,245,240),(200,160,240))],
"jewel": [((20,20,25),(40,40,50),(235,200,110),(250,245,230),(255,215,120))],
"tech": [((10,25,45),(20,50,85),(90,200,255),(240,250,255),(120,220,255)), ((15,15,20),(30,32,40),(0,220,180),(240,250,250),(80,255,220))],
"gaming": [((18,12,35),(35,22,65),(150,90,255),(245,240,255),(90,255,200))],
"books": [((50,35,20),(85,60,35),(235,215,170),(255,248,235),(210,175,120))],
"gym": [((15,15,18),(30,32,38),(255,70,40),(245,245,245),(255,120,60))],
"barber": [((20,25,35),(35,45,60),(230,230,235),(255,255,255),(255,80,80)), ((12,50,60),(20,85,100),(240,240,240),(255,255,255),(120,230,240))],
"salon": [((70,20,50),(110,35,80),(255,200,220),(255,250,252),(255,160,200))],
"auto": [((25,28,32),(45,50,58),(255,170,40),(245,248,250),(255,200,80))],
"laundry": [((15,70,110),(25,110,160),(220,240,255),(255,255,255),(150,220,255))],
"tailor": [((40,30,25),(70,52,42),(230,205,160),(255,248,240),(200,170,120))],
"office": [((30,35,50),(50,60,85),(215,190,130),(245,245,250),(170,190,240))],
"attara": [((60,35,15),(100,60,25),(245,220,160),(255,248,235),(230,180,90))],
"flowers": [((20,70,40),(35,110,60),(255,180,200),(255,255,250),(255,150,180))],
"electric": [((90,70,10),(140,110,20),(255,240,150),(255,255,240),(255,230,90))],
}

def trade_of(tag, arche):
    return arche if arche in PALETTES else "market"

def vgrad(w, h, c1, c2):
    img = Image.new("RGB", (w, h))
    px = img.load()
    for y in range(h):
        t = y / max(h - 1, 1)
        for x in range(w):
            px[x, y] = tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3))
    return img

def rrect(d, box, r, **kw):
    d.rounded_rectangle(box, radius=r, **kw)

def text_c(d, cx, y, s, f, fill, rtl=True, stroke=0, stroke_fill=None):
    d.text((cx, y), s, font=f, anchor="mm", fill=fill,
           direction="rtl" if rtl else "ltr", language="ar" if rtl else None,
           stroke_width=stroke, stroke_fill=stroke_fill or fill)

def tw(d, s, f, rtl=True):
    box = d.textbbox((0, 0), s, font=f, direction="rtl" if rtl else "ltr", language="ar" if rtl else None)
    return box[2] - box[0], box[3] - box[1]

def emblem(d, kind, cx, cy, r, col, acc):
    """small flat trade emblem drawn with primitives"""
    if kind == "pharmacy":  # mortar & pestle
        d.pieslice([cx-r, cy-r*0.35, cx+r, cy+r*1.1], 0, 180, fill=col)
        d.rectangle([cx-r, cy-r*0.42, cx+r, cy-r*0.18], fill=col)
        d.line([cx+r*0.15, cy-r*0.5, cx+r*0.75, cy-r*1.15], fill=acc, width=max(2,int(r*0.28)))
        d.ellipse([cx+r*0.55, cy-r*1.35, cx+r*0.95, cy-r*0.95], fill=acc)
    elif kind == "ahwa":  # tea glass
        d.polygon([(cx-r*0.7, cy-r*0.7), (cx+r*0.7, cy-r*0.7), (cx+r*0.45, cy+r*0.7), (cx-r*0.45, cy+r*0.7)], outline=col, width=max(2,int(r*0.16)))
        d.polygon([(cx-r*0.55, cy-r*0.25), (cx+r*0.55, cy-r*0.25), (cx+r*0.42, cy+r*0.55), (cx-r*0.42, cy+r*0.55)], fill=acc)
    elif kind == "bakery":  # bread loaf
        d.ellipse([cx-r, cy-r*0.6, cx+r, cy+r*0.6], fill=col)
        for i in (-0.5, 0.0, 0.5):
            d.arc([cx-r+i*r*0.5, cy-r*0.45, cx+i*r*0.5, cy+r*0.45], 300, 60, fill=acc, width=max(2,int(r*0.14)))
    elif kind in ("resto", "fastfood", "grill"):  # cloche
        d.pieslice([cx-r, cy-r*0.9, cx+r, cy+r*0.7], 180, 360, fill=col)
        d.ellipse([cx-r*0.12, cy-r*1.15, cx+r*0.12, cy-r*0.9], fill=col)
        d.rectangle([cx-r*1.05, cy+r*0.55, cx+r*1.05, cy+r*0.8], fill=acc)
    elif kind == "juice":  # juice cup + straw
        d.polygon([(cx-r*0.6, cy-r*0.6), (cx+r*0.6, cy-r*0.6), (cx+r*0.4, cy+r*0.7), (cx-r*0.4, cy+r*0.7)], fill=col)
        d.line([cx+r*0.25, cy-r*0.6, cx+r*0.6, cy-r*1.2], fill=acc, width=max(2,int(r*0.18)))
    elif kind == "sweets":  # kunafa slice
        d.pieslice([cx-r, cy-r, cx+r, cy+r], 200, 340, fill=col)
        d.pieslice([cx-r*0.55, cy-r*0.55, cx+r*0.55, cy+r*0.55], 200, 340, fill=acc)
    elif kind == "market":  # shopping basket
        d.polygon([(cx-r*0.8, cy-r*0.2), (cx+r*0.8, cy-r*0.2), (cx+r*0.55, cy+r*0.7), (cx-r*0.55, cy+r*0.7)], fill=col)
        d.arc([cx-r*0.5, cy-r*1.1, cx+r*0.5, cy+r*0.1], 180, 360, fill=acc, width=max(2,int(r*0.18)))
    elif kind == "tech":  # phone
        rrect(d, [cx-r*0.45, cy-r*0.8, cx+r*0.45, cy+r*0.8], r*0.15, outline=col, width=max(2,int(r*0.14)))
        d.ellipse([cx-r*0.1, cy+r*0.45, cx+r*0.1, cy+r*0.65], fill=acc)
    elif kind in ("barber", "salon"):  # scissors
        d.line([cx-r*0.7, cy-r*0.7, cx+r*0.6, cy+r*0.6], fill=col, width=max(2,int(r*0.16)))
        d.line([cx+r*0.7, cy-r*0.7, cx-r*0.6, cy+r*0.6], fill=col, width=max(2,int(r*0.16)))
        d.ellipse([cx-r*1.0, cy+r*0.4, cx-r*0.4, cy+r*1.0], outline=acc, width=max(2,int(r*0.14)))
        d.ellipse([cx+r*0.4, cy+r*0.4, cx+r*1.0, cy+r*1.0], outline=acc, width=max(2,int(r*0.14)))
    elif kind == "gym":  # dumbbell
        d.rectangle([cx-r*0.7, cy-r*0.12, cx+r*0.7, cy+r*0.12], fill=col)
        for sx in (-1, 1):
            d.rectangle([cx+sx*r*0.6-r*0.12, cy-r*0.5, cx+sx*r*0.6+r*0.12, cy+r*0.5], fill=col)
            d.rectangle([cx+sx*r*0.85-r*0.12, cy-r*0.35, cx+sx*r*0.85+r*0.12, cy+r*0.35], fill=acc)
    elif kind == "auto":  # wheel
        d.ellipse([cx-r*0.8, cy-r*0.8, cx+r*0.8, cy+r*0.8], outline=col, width=max(2,int(r*0.2)))
        d.ellipse([cx-r*0.2, cy-r*0.2, cx+r*0.2, cy+r*0.2], fill=acc)
        for i in range(5):
            a = i * 2 * math.pi / 5
            d.line([cx, cy, cx+math.cos(a)*r*0.6, cy+math.sin(a)*r*0.6], fill=col, width=max(2,int(r*0.12)))
    elif kind == "flowers":  # flower
        for i in range(6):
            a = i * math.pi / 3
            d.ellipse([cx+math.cos(a)*r*0.45-r*0.28, cy+math.sin(a)*r*0.45-r*0.28, cx+math.cos(a)*r*0.45+r*0.28, cy+math.sin(a)*r*0.45+r*0.28], fill=col)
        d.ellipse([cx-r*0.22, cy-r*0.22, cx+r*0.22, cy+r*0.22], fill=acc)
    else:  # generic diamond star
        d.polygon([(cx, cy-r*0.8), (cx+r*0.22, cy-r*0.22), (cx+r*0.8, cy), (cx+r*0.22, cy+r*0.22), (cx, cy+r*0.8), (cx-r*0.22, cy+r*0.22), (cx-r*0.8, cy), (cx-r*0.22, cy-r*0.22)], fill=col)

def divider(d, cx, y, half, col, acc):
    d.line([cx-half, y, cx-half*0.28, y], fill=col, width=2)
    d.line([cx+half*0.28, y, cx+half, y], fill=col, width=2)
    r = max(3, int(half*0.06))
    d.polygon([(cx, y-r), (cx+r, y), (cx, y+r), (cx-r, y)], fill=acc)
    for sx in (-1, 1):
        d.ellipse([cx+sx*half*0.22-r*0.5, y-r*0.5, cx+sx*half*0.22+r*0.5, y+r*0.5], fill=col)

def corner_flourish(d, x, y, sx, sy, col, w=3):
    # L-shaped bracket + small arc, mirrored by sx/sy
    d.line([x, y, x+sx*22, y], fill=col, width=w)
    d.line([x, y, x, y+sy*22], fill=col, width=w)
    d.line([x+sx*5, y+sy*5, x+sx*17, y+sy*5], fill=col, width=max(1, w-1))
    d.line([x+sx*5, y+sy*5, x+sx*5, y+sy*17], fill=col, width=max(1, w-1))
    r = 2.5
    d.ellipse([x+sx*22-r, y-r, x+sx*22+r, y+r], fill=col)
    d.ellipse([x-r, y+sy*22-r, x+r, y+sy*22+r], fill=col)

def render(tag, arche, aspect):
    global W
    W = 512 if aspect <= 6.0 else 1024     # wide signs render double-width
    ar, lat = NAMES[tag]
    h = max(64, round(W / aspect))
    h = min(h, 220)
    rng = random.Random(tag)
    pals = PALETTES[trade_of(tag, arche)]
    bg1, bg2, frame_c, text_c_, acc = pals[rng.randrange(len(pals))]
    img = vgrad(W, h, bg1, bg2)
    d = ImageDraw.Draw(img)
    m = max(6, h // 22)
    layout = rng.randrange(4)
    # base frame
    d.rectangle([m*0.7, m*0.7, W-m*0.7, h-m*0.7], outline=frame_c, width=max(2, m//3))
    if layout in (0, 2):
        corner_flourish(d, m, m, 1, 1, acc); corner_flourish(d, W-m, m, -1, 1, acc)
        corner_flourish(d, m, h-m, 1, -1, acc); corner_flourish(d, W-m, h-m, -1, -1, acc)
    name_f = font(F_DISPLAY, int(h*0.42))
    nw, nh = tw(d, ar, name_f)
    if nw > W - m*6:
        name_f = font(F_DISPLAY, max(24, int(h*0.42*(W-m*6)/nw)))
        nw, nh = tw(d, ar, name_f)
    sub_f = font(F_LAT2, int(h*0.2))
    if layout == 0:      # centered, emblem above/beside + divider
        cy = h*0.40 if lat else h*0.5
        text_c(d, W/2, cy, ar, name_f, text_c_, stroke=1, stroke_fill=bg1)
        if lat:
            divider(d, W/2, h*0.68, nw*0.55, frame_c, acc)
            text_c(d, W/2, h*0.82, lat, sub_f, frame_c, rtl=False)
        emblem(d, arche, m+28, h/2, min(h*0.26, 26), frame_c, acc)
        emblem(d, arche, W-m-28, h/2, min(h*0.26, 26), frame_c, acc)
    elif layout == 1:    # big name right-ish, emblem left in roundel
        r = min(h*0.34, 34)
        d.ellipse([m*2, h/2-r, m*2+r*2, h/2+r], outline=frame_c, width=3)
        emblem(d, arche, m*2+r, h/2, r*0.62, frame_c, acc)
        cx = (W + m*2+r*2)/2
        if lat:
            text_c(d, cx, h*0.38, ar, name_f, text_c_, stroke=1, stroke_fill=bg1)
            divider(d, cx, h*0.64, nw*0.5, frame_c, acc)
            text_c(d, cx, h*0.80, lat, sub_f, frame_c, rtl=False)
        else:
            text_c(d, cx, h*0.5, ar, name_f, text_c_, stroke=1, stroke_fill=bg1)
    elif layout == 2:    # double band: name band + sub band
        d.rectangle([m*0.7, h-m*0.7-h*0.24, W-m*0.7, h-m*0.7], fill=tuple(int(c*0.75) for c in bg1), outline=frame_c, width=2)
        text_c(d, W/2, h*0.38, ar, name_f, text_c_, stroke=1, stroke_fill=bg1)
        if lat:
            text_c(d, W/2, h-m*0.7-h*0.12, lat, sub_f, frame_c, rtl=False)
        emblem(d, arche, m+26, h*0.38, min(h*0.22, 24), frame_c, acc)
        emblem(d, arche, W-m-26, h*0.38, min(h*0.22, 24), frame_c, acc)
    else:                # neon-ish: no frame, glow text on dark
        glow = Image.new("RGB", (W, h), (0, 0, 0))
        gd = ImageDraw.Draw(glow)
        text_c(gd, W/2, h*0.42 if lat else h*0.5, ar, name_f, acc)
        glow = glow.filter(ImageFilter.GaussianBlur(4))
        img = Image.blend(img, Image.new("RGB", (W, h), (10, 10, 14)), 0.55)
        img = Image.blend(img, glow, 0.5)
        d = ImageDraw.Draw(img)
        text_c(d, W/2, h*0.42 if lat else h*0.5, ar, name_f, (255, 255, 255))
        if lat:
            text_c(d, W/2, h*0.78, lat, sub_f, acc, rtl=False)
        d.rectangle([m*0.5, m*0.5, W-m*0.5, h-m*0.5], outline=acc, width=2)
    return img

def main():
    only = sys.argv[1] if len(sys.argv) > 1 else None
    s = open(os.path.join(ROOT, "scripts", "shop_catalog.gd")).read()
    rows = re.findall(r'\["(\w+)", "(\w+)", "(\w+)", ([\d.]+)\]', s)
    tiles = []
    for fname, arche, tag, aspect in rows:
        if only and tag != only: continue
        img = render(tag, arche, float(aspect))
        img.save(os.path.join(OUT, fname + ".webp"), "WEBP", quality=88)
        tiles.append((tag, img))
        print("sign", tag, img.size)
    # contact sheets for review (24 per sheet)
    if tiles:
        th = max(i.size[1] for _, i in tiles)
        for chunk_i in range(0, len(tiles), 24):
            chunk = tiles[chunk_i:chunk_i+24]
            cols = 2
            rows_n = math.ceil(len(chunk)/cols)
            sheet = Image.new("RGB", (W*cols, th*rows_n), (24, 24, 28))
            for i, (t, im) in enumerate(chunk):
                sheet.paste(im, ((i%cols)*W, (i//cols)*th))
            path = "/tmp/shots/signs_sheet_%02d.png" % (chunk_i//24)
            sheet.save(path)
            print("sheet", path)

if __name__ == "__main__":
    main()
