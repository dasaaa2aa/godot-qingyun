#!/usr/bin/env python3
"""程序化树木贴图: 树皮 + 各树种叶簇(alpha) + 远景billboard剪影。PIL绘制。"""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "models", "trees", "tex")
os.makedirs(OUT, exist_ok=True)
rng = random.Random(20261223)

def save(img, name):
    img.save(os.path.join(OUT, name), optimize=True)
    print(name, img.size)

# ---------- 树皮: 竖纹裂纹 ----------
def bark(name, base, dark, light):
    S = 256
    img = Image.new("RGB", (S, S), base)
    d = ImageDraw.Draw(img)
    for _ in range(2600):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        ln, w = rng.uniform(14, 60), rng.uniform(1, 3.2)
        c = dark if rng.random() < 0.55 else light
        d.line([(x, y), (x + rng.uniform(-3, 3), y + ln)], fill=c, width=int(w))
    for _ in range(46):  # 深裂缝
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        pts = [(x + rng.uniform(-4, 4), y + i * rng.uniform(8, 16)) for i in range(6)]
        d.line(pts, fill=tuple(max(0, v - 38) for v in dark), width=3)
    save(img.filter(ImageFilter.GaussianBlur(0.6)), name)

bark("bark.png", (96, 70, 50), (66, 46, 32), (128, 98, 70))
bark("bark_dark.png", (74, 56, 44), (48, 36, 28), (102, 80, 62))
bark("bark_pale.png", (150, 128, 104), (112, 92, 70), (184, 162, 132))

# ---------- 叶簇 alpha 贴图 ----------
def leaf_cluster(name, palette, shape="oval", n=340, size=(7, 15), accent=None, accent_ratio=0.0):
    S = 256
    bg = tuple(int(v*0.55) for v in palette[0]) + (0,)
    img = Image.new("RGBA", (S, S), bg)
    d = ImageDraw.Draw(img)
    # 枝条骨架(深色细线从中心向外)
    cx = cy = S / 2
    for _ in range(16):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(70, 122)
        d.line([(cx, cy), (cx + math.cos(a) * r, cy + math.sin(a) * r)],
               fill=(52, 40, 30, 255), width=3)
    for _ in range(n):
        # 圆盘分布, 边缘渐疏
        a = rng.uniform(0, math.tau)
        r = 118 * math.sqrt(rng.random()) * rng.uniform(0.55, 1.0)
        x, y = cx + math.cos(a) * r, cy + math.sin(a) * r * 0.92
        ln = rng.uniform(*size)
        ang = rng.uniform(0, math.tau)
        col = accent if (accent and rng.random() < accent_ratio) else rng.choice(palette)
        shade = rng.uniform(0.72, 1.18)
        col = tuple(min(255, int(v * shade)) for v in col) + (255,)
        if shape == "oval":
            wdt = ln * rng.uniform(0.42, 0.6)
            pts = []
            for t in [i / 10 * math.tau for i in range(10)]:
                px, py = math.cos(t) * ln / 2, math.sin(t) * wdt / 2
                pts.append((x + px * math.cos(ang) - py * math.sin(ang),
                            y + px * math.sin(ang) + py * math.cos(ang)))
            d.polygon(pts, fill=col)
        elif shape == "needle":  # 松针束: 细长线
            for _ in range(5):
                aa = ang + rng.uniform(-0.5, 0.5)
                d.line([(x, y), (x + math.cos(aa) * ln * 1.7, y + math.sin(aa) * ln * 1.7)],
                       fill=col, width=2)
        elif shape == "bamboo":  # 竹叶: 狭长尖叶
            wdt = ln * 0.16
            tip = (x + math.cos(ang) * ln, y + math.sin(ang) * ln)
            lft = (x + math.cos(ang + 1.57) * wdt, y + math.sin(ang + 1.57) * wdt)
            rgt = (x + math.cos(ang - 1.57) * wdt, y + math.sin(ang - 1.57) * wdt)
            d.polygon([tip, lft, (x, y), rgt], fill=col)
        elif shape == "blossom":  # 桃花: 五瓣小花
            pr = ln * 0.34
            for k in range(5):
                aa = ang + k * math.tau / 5
                px, py = x + math.cos(aa) * pr, y + math.sin(aa) * pr
                d.ellipse([px - pr, py - pr, px + pr, py + pr], fill=col)
            d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(255, 214, 120, 255))
        elif shape == "maple":  # 枫叶: 星形
            pts = []
            for k in range(10):
                aa = ang + k * math.tau / 10
                rr = ln * (0.62 if k % 2 == 0 else 0.28)
                pts.append((x + math.cos(aa) * rr, y + math.sin(aa) * rr))
            d.polygon(pts, fill=col)
    save(img, name)

leaf_cluster("leaf_green.png", [(62, 118, 52), (84, 148, 62), (48, 96, 44), (112, 172, 78)], "oval", 380)
leaf_cluster("leaf_pine.png", [(34, 84, 54), (46, 108, 64), (28, 68, 46), (66, 132, 80)], "needle", 300, (8, 15))
leaf_cluster("leaf_peach.png", [(248, 168, 188), (252, 196, 210), (240, 140, 168), (255, 220, 228)],
             "blossom", 300, (9, 16), accent=(86, 138, 70), accent_ratio=0.08)
leaf_cluster("leaf_maple.png", [(196, 62, 36), (222, 96, 40), (172, 44, 30), (238, 140, 52)], "maple", 330, (10, 18))
leaf_cluster("leaf_bamboo.png", [(46, 116, 54), (62, 142, 66), (36, 96, 46), (88, 164, 84)], "bamboo", 300, (16, 30))
leaf_cluster("leaf_ling.png", [(52, 168, 152), (76, 200, 176), (40, 140, 132), (140, 232, 204)],
             "oval", 340, (7, 14), accent=(255, 224, 150), accent_ratio=0.10)

# ---------- 远景 billboard 剪影(整棵树) ----------
def billboard(name, trunk_c, leaf_palette):
    W, H = 256, 384
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # 树干+主枝
    d.polygon([(122, H), (134, H), (130, 190), (126, 190)], fill=trunk_c + (255,))
    for (x2, y2, w) in [(70, 130, 7), (186, 120, 7), (96, 84, 5), (164, 76, 5), (128, 56, 6)]:
        d.line([(128, 210), (x2, y2)], fill=trunk_c + (255,), width=w)
    for _ in range(1500):
        a = rng.uniform(0, math.tau)
        r = math.sqrt(rng.random())
        x = 128 + math.cos(a) * r * 112
        y = 118 + math.sin(a) * r * 104
        ln = rng.uniform(8, 18)
        col = rng.choice(leaf_palette)
        shade = rng.uniform(0.7, 1.15)
        col = tuple(min(255, int(v * shade)) for v in col) + (255,)
        d.ellipse([x - ln / 2, y - ln / 3, x + ln / 2, y + ln / 3], fill=col)
    save(img, name)

billboard("billboard_pine.png", (70, 52, 38), [(38, 92, 56), (52, 116, 68), (30, 74, 48)])
billboard("billboard_green.png", (84, 62, 44), [(66, 124, 54), (88, 152, 66), (50, 100, 46)])
billboard("billboard_maple.png", (80, 58, 42), [(198, 66, 38), (224, 100, 42), (174, 46, 32)])
print("done ->", OUT)
