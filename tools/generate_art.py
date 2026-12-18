#!/usr/bin/env python3
"""Generates every pixel-art asset for Mosslight.

Pure standard library (no Pillow needed). Run from the project root:

    python tools/generate_art.py

Outputs:
    assets/sprites/player.png   10 x 16x24 frames: idle(2) run(6) jump(1) fall(1)
    assets/sprites/gem.png       6 x 16x16 spin frames
    assets/sprites/enemy.png     5 x 16x16 frames: walk(4) squashed(1)
    assets/sprites/goal.png      24x48 flag
    assets/sprites/dust.png      4x4 particle
    assets/sprites/spark.png     7x7 particle
    assets/tiles/tileset.png     8 x 16x16 tiles (see TILE_* below)
    assets/bg/sky.png            1x270 banded gradient
    assets/bg/hills_far.png      480x160 tileable
    assets/bg/hills_near.png     480x96  tileable
    assets/bg/cloud_a.png        48x18
    assets/bg/cloud_b.png        64x22
    tools/preview.png            upscaled contact sheet (for eyeballing art)
"""
import math
import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "assets")
TRANSPARENT = (0, 0, 0, 0)


# --------------------------------------------------------------------------- png
def write_png(path, pixels):
    """pixels: list of rows, each a list of (r,g,b,a)."""
    h = len(pixels)
    w = len(pixels[0])
    raw = bytearray()
    for row in pixels:
        raw.append(0)
        for px in row:
            raw.extend(px)
    os.makedirs(os.path.dirname(path), exist_ok=True)

    def chunk(tag, data):
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    png += chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def hexc(s, a=255):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


def blank(w, h):
    return [[TRANSPARENT for _ in range(w)] for _ in range(h)]


def canvas(w, h, color=TRANSPARENT):
    return [[color for _ in range(w)] for _ in range(h)]


def px(c, x, y, col):
    if 0 <= y < len(c) and 0 <= x < len(c[0]):
        c[y][x] = col


def rect(c, x0, y0, x1, y1, col):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            px(c, x, y, col)


def stamp(c, rows, pal, ox=0, oy=0):
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch == "." or ch == " ":
                continue
            px(c, ox + i, oy + j, pal[ch])


def hstack(frames):
    w = sum(len(f[0]) for f in frames)
    h = len(frames[0])
    out = blank(w, h)
    x = 0
    for f in frames:
        for y in range(h):
            for i, col in enumerate(f[y]):
                out[y][x + i] = col
        x += len(f[0])
    return out


def scale(c, k):
    out = []
    for row in c:
        nr = []
        for col in row:
            nr.extend([col] * k)
        for _ in range(k):
            out.append(list(nr))
    return out


# --------------------------------------------------------------------------- palette
P = {
    "O": hexc("1a1428"),  # outline
    "H": hexc("e8544a"),  # hood red
    "h": hexc("a8323c"),  # hood shade
    "L": hexc("ff8a6b"),  # hood highlight
    "S": hexc("f6c99a"),  # skin
    "s": hexc("cf8f6a"),  # skin shade
    "E": hexc("1a1428"),  # eye
    "T": hexc("3b7dd8"),  # tunic
    "t": hexc("28539b"),  # tunic shade
    "l": hexc("6fb3ff"),  # tunic highlight
    "W": hexc("fbf3df"),  # scarf
    "w": hexc("cdbfa6"),  # scarf shade
    "B": hexc("7a4a2b"),  # leather
    "Y": hexc("f2b33d"),  # gold
    "P": hexc("3d3f5c"),  # pants
    "p": hexc("2a2b42"),  # pants shade
    "F": hexc("8a5630"),  # boots
    "f": hexc("b87a45"),  # boot highlight
}


# --------------------------------------------------------------------------- player
# 16 x 24, facing right. Rows 1..17 are the upper body ("torso"), rows 18..23 legs.
PLAYER_TOP_IDLE = [
    "................",
    ".....OOOOOO.....",
    "....OLLLLHHO....",
    "...OLLLHHHHhO...",
    "..OOLLHHHHHhhO..",
    "..OLLHHHHHHhhO..",
    "..OHHSSSSSSShO..",
    "..OHHSSESSEShO..",
    "..OHHSSESSEShO..",
    "..OHHSSSSSSShO..",
    "...OHHSSSSSShO..",
    "....OsssssssO...",
    "...OWWWWWWWWWO..",
    "..OTlTTTTTTTtO..",
    "..OTlTTTTTTTtO..",
    "..OTlTTTTTTtTO..",
    "..OTtTTTTTTtTO..",
    "..OTtTTTTTTtTO..",
    "..OBYYYYYYYBO...",
]

# leg blocks: 5 rows (y = 19..23), 16 wide
LEGS = {
    "idle": [
        "...OPPPOPPPO....",
        "...OPPO.OPPO....",
        "...OFfO.OFfO....",
        "...OFFO.OFFO....",
        "...OOOO.OOOO....",
    ],
    "run0": [  # contact: front foot lands to the right, back foot pushes left
        "...OPPPOPPPO....",
        "..OPPO..OPPPO...",
        "..OFO...OPFFO...",
        "..OFO....OFO....",
        "..OOO....OOO....",
    ],
    "run1": [  # passing: legs under body, rear foot lifting
        "...OPPPOPPPO....",
        "...OPPO.OPPO....",
        "...OFO..OFO.....",
        "...OOO..OFO.....",
        "........OOO.....",
    ],
    "run2": [  # passing, knee up
        "...OPPPOPPPO....",
        "...OPPO.OPPO....",
        "..OFO...OFO.....",
        "..OFO...OOO.....",
        "..OOO...........",
    ],
    "run3": [  # contact opposite: left/front stretched forward, other back
        "...OPPPOPPPO....",
        "..OPPPO..OPPO...",
        "..OPFFO...OFO...",
        "...OFO....OFO...",
        "...OOO....OOO...",
    ],
    "run4": [
        "...OPPPOPPPO....",
        "...OPPO.OPPO....",
        "...OFO..OFO.....",
        "...OFO..OOO.....",
        "...OOO..........",
    ],
    "run5": [
        "...OPPPOPPPO....",
        "...OPPO.OPPO....",
        "...OFO..OFO.....",
        "...OOO..OFO.....",
        "........OOO.....",
    ],
    "jump": [  # knees tucked forward
        "...OPPPOPPPO....",
        "..OPPO..OPPPO...",
        "..OFO....OPFFO..",
        "..OOO.....OOO...",
        "................",
    ],
    "fall": [  # legs dangling
        "...OPPPOPPPO....",
        "..OPPO..OPPO....",
        "..OFO....OFO....",
        "..OFO....OFO....",
        "..OOO....OOO....",
    ],
}


def player_frame(top_rows, legs_key, drop=0):
    """Compose upper body + legs. drop=1 shifts the upper body down 1px (idle breathing)."""
    c = blank(16, 24)
    top = list(top_rows)
    if drop:
        top = ["." * 16] + top[:-1]
    for j, row in enumerate(top):
        assert len(row) == 16, (j, len(row), row)
        stamp(c, [row], P, 0, j)
    for j, row in enumerate(LEGS[legs_key]):
        assert len(row) == 16, (legs_key, j, len(row), row)
        stamp(c, [row], P, 0, 19 + j)
    return c


def make_player():
    frames = [
        player_frame(PLAYER_TOP_IDLE, "idle", 0),
        player_frame(PLAYER_TOP_IDLE, "idle", 1),
        player_frame(PLAYER_TOP_IDLE, "run0", 0),
        player_frame(PLAYER_TOP_IDLE, "run1", 1),
        player_frame(PLAYER_TOP_IDLE, "run2", 0),
        player_frame(PLAYER_TOP_IDLE, "run3", 1),
        player_frame(PLAYER_TOP_IDLE, "run4", 0),
        player_frame(PLAYER_TOP_IDLE, "run5", 1),
        player_frame(PLAYER_TOP_IDLE, "jump", 0),
        player_frame(PLAYER_TOP_IDLE, "fall", 0),
    ]
    return hstack(frames)


# --------------------------------------------------------------------------- gem
GEM_LIGHT = hexc("fff3a8")
GEM_MID = hexc("ffc93c")
GEM_DARK = hexc("d17f1f")
GEM_EDGE = hexc("7a3e12")
GEM_SHINE = hexc("ffffff")


def make_gem_frame(half_w):
    """A faceted diamond/gem of half-width half_w, drawn around (8, 8)."""
    c = blank(16, 16)
    if half_w <= 0:
        # edge-on: thin vertical sliver
        for y in range(4, 13):
            px(c, 8, y, GEM_MID)
        px(c, 8, 5, GEM_LIGHT)
        px(c, 8, 11, GEM_DARK)
        return c
    top_y, mid_y, bot_y = 3, 6, 15
    for y in range(top_y, bot_y + 1):
        if y < mid_y:
            hw = (y - top_y + 1) * half_w / (mid_y - top_y + 1)
        else:
            hw = half_w * (bot_y - y + 1) / (bot_y - mid_y + 1)
        x0 = int(round(8 - hw))
        x1 = int(round(8 + hw)) - 1
        for x in range(x0, x1 + 1):
            # facet split: left side lighter, right darker
            if x < 8 - hw * 0.15:
                col = GEM_LIGHT
            elif x < 8 + hw * 0.45:
                col = GEM_MID
            else:
                col = GEM_DARK
            px(c, x, y, col)
        # outline on the outer pixels
        if half_w >= 3:
            px(c, x0, y, GEM_EDGE)
            px(c, x1, y, GEM_EDGE)
    if half_w >= 2:
        # top highlight
        px(c, 7, 5, GEM_SHINE)
        px(c, 8, 5, GEM_LIGHT)
        px(c, 7, 6, GEM_SHINE)
    return c


def make_gem():
    widths = [5, 4, 2, 0, 2, 4]
    return hstack([make_gem_frame(w) for w in widths])


# --------------------------------------------------------------------------- enemy (sporeling)
E_LIGHT = hexc("eca6ff")
E_MAIN = hexc("b25ce0")
E_DARK = hexc("7b3aa6")
E_OUT = hexc("2a1638")
E_WHITE = hexc("ffffff")
E_FOOT = hexc("4a2360")


def draw_blob(c, cx, cy, rx, ry, power=2.3):
    """Filled super-ellipse with outline + shading. Returns set of filled pixels."""
    pts = []
    for y in range(16):
        for x in range(16):
            dx = abs(x - cx) / rx
            dy = abs(y - cy) / ry
            if dx ** power + dy ** power <= 1.0:
                pts.append((x, y))
    inside = set(pts)
    for (x, y) in pts:
        col = E_MAIN
        # light: top-left rim
        if (x - 4) / rx * 0.9 + (y - cy) / ry * 1.4 < -0.45:
            col = E_LIGHT
        if (x - 8) * 0.55 + (y - cy) * 1.0 > rx * 0.52:
            col = E_DARK
        # outline pixels: any 4-neighbour outside
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if (nx, ny) not in inside:
                col = E_OUT
                break
        px(c, x, y, col)
    return inside


def make_enemy_frame(rx, ry, foot_l, foot_r, squashed=False, look=1):
    c = blank(16, 16)
    # feet first (under body)
    for fx in (foot_l, foot_r):
        rect(c, fx, 13 - (0 if not squashed else 3), fx + 2, 14 - (0 if not squashed else 3), E_FOOT)
        px(c, fx, 14 - (0 if not squashed else 3), E_OUT)
        px(c, fx + 2, 14 - (0 if not squashed else 3), E_OUT)
    cy = 15 - ry
    draw_blob(c, 8, cy, rx, ry)
    if squashed:
        # dizzy X eyes
        for ex in (5, 10):
            px(c, ex, 12, E_OUT)
            px(c, ex + 1, 13, E_OUT)
            px(c, ex + 1, 12, E_OUT)
            px(c, ex, 13, E_OUT)
        for ex in (4, 9):
            px(c, ex + 1, 12, E_OUT)
            px(c, ex, 13, E_OUT)
        return c
    # eyes: 2x3 whites with pupils looking right
    for ex in (5, 10):
        rect(c, ex, int(cy) - 1, ex + 1, int(cy) + 1, E_WHITE)
        px(c, ex + (1 if look > 0 else 0), int(cy), E_OUT)
        px(c, ex + (1 if look > 0 else 0), int(cy) + 1, E_OUT)
    # little frown / mouth
    px(c, 8, int(cy) + 3, E_OUT)
    px(c, 9, int(cy) + 3, E_OUT)
    return c


def make_enemy():
    frames = [
        make_enemy_frame(6.2, 5.6, 3, 10, False),
        make_enemy_frame(6.8, 4.9, 2, 11, False),
        make_enemy_frame(6.2, 5.6, 4, 9, False),
        make_enemy_frame(6.8, 4.9, 3, 10, False),
        make_enemy_frame(7.2, 2.6, 3, 10, True),
    ]
    return hstack(frames)


# --------------------------------------------------------------------------- goal flag
FLAG_RED = hexc("e8544a")
FLAG_DARK = hexc("b8363c")
FLAG_LIGHT = hexc("ff8a6b")
POLE_LIGHT = hexc("d9e3ee")
POLE_MID = hexc("8a9bb0")
POLE_DARK = hexc("4a5a70")
FLAG_OUT = hexc("1a1428")


def make_goal():
    w, h = 24, 48
    c = blank(w, h)
    # pole
    rect(c, 5, 3, 7, 47, POLE_MID)
    rect(c, 5, 3, 5, 47, POLE_LIGHT)
    rect(c, 7, 3, 7, 47, POLE_DARK)
    rect(c, 4, 3, 4, 47, FLAG_OUT)
    rect(c, 8, 3, 8, 47, FLAG_OUT)
    # finial ball
    for y in range(0, 5):
        for x in range(3, 10):
            d = math.hypot(x - 6, y - 2)
            if d <= 2.6:
                col = hexc("ffe07a") if (x + y) < 8 else hexc("f2b33d")
                if d > 2.1 and (x > 7 or y > 3):
                    col = hexc("b8741c")
                px(c, x, y, col)
    px(c, 5, 1, hexc("fff6c8"))
    # flag cloth with a wave
    for y in range(4, 24):
        for x in range(9, 24):
            t = (x - 9) / 14.0
            top = 4 + int(round(1.5 * math.sin(t * 4.2 + (y - 4) * 0.12)))
            bot = top + 17
            if top <= y <= bot:
                wave = math.sin(t * 5.0 - (y - 4) * 0.22)
                col = FLAG_RED
                if wave > 0.35:
                    col = FLAG_LIGHT
                elif wave < -0.4:
                    col = FLAG_DARK
                px(c, x, y, col)
    # emblem: white diamond
    cx, cy = 15, 13
    for dy in range(-3, 4):
        for dx in range(-3, 4):
            if abs(dx) + abs(dy) <= 3:
                px(c, cx + dx, cy + dy, hexc("fff6e0"))
    px(c, cx, cy, GEM_MID)
    # outline the cloth edges
    for y in range(3, 26):
        for x in range(8, 24):
            if c[y][x] != TRANSPARENT:
                continue
            n = [
                c[yy][xx] != TRANSPARENT and c[yy][xx] != FLAG_OUT
                for xx, yy in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))
                if 0 <= yy < h and 0 <= xx < w
            ]
            if any(n):
                c[y][x] = FLAG_OUT
    return c


# --------------------------------------------------------------------------- particles
def make_dust():
    c = blank(4, 4)
    w = hexc("ffffff")
    for (x, y) in ((1, 0), (2, 0), (0, 1), (1, 1), (2, 1), (3, 1), (0, 2), (1, 2), (2, 2), (3, 2), (1, 3), (2, 3)):
        px(c, x, y, w)
    return c


def make_spark():
    c = blank(7, 7)
    w = hexc("ffffff")
    y = hexc("ffe07a")
    for i in range(1, 6):
        px(c, 3, i, w if i in (2, 3, 4) else TRANSPARENT)
        px(c, i, 3, w if i in (2, 3, 4) else TRANSPARENT)
    px(c, 3, 3, w)
    for (x, y_) in ((2, 2), (4, 2), (2, 4), (4, 4)):
        px(c, x, y_, y)
    return c


# --------------------------------------------------------------------------- tiles
T_GRASS_L = hexc("8fd16a")
T_GRASS = hexc("4fa55a")
T_GRASS_D = hexc("2e6b3e")
T_DIRT_L = hexc("b07a4a")
T_DIRT = hexc("8a5a3a")
T_DIRT_D = hexc("6b432a")
T_DIRT_DD = hexc("543422")
T_STONE_L = hexc("a8b8c8")
T_STONE = hexc("64748b")
T_STONE_D = hexc("46536a")
T_STONE_DD = hexc("2f3a4d")
T_MOSS = hexc("6fbf5a")
T_MOSS_D = hexc("3f8a4a")


def rnd(x, y, seed=0):
    """Deterministic hash -> 0..1"""
    n = (x * 374761393 + y * 668265263 + seed * 2147483647) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def tile_dirt(c, y0=0, seed=1):
    for y in range(y0, 16):
        for x in range(16):
            r = rnd(x, y, seed)
            col = T_DIRT
            if r < 0.09:
                col = T_DIRT_D
            elif r < 0.11:
                col = T_DIRT_L
            elif r < 0.14:
                col = T_DIRT_DD
            # occasional pebble
            if (x, y) in ((3, 7 + y0), (4, 8 + y0), (11, 6 + y0), (12, 6 + y0), (7, 12 + y0), (8, 12 + y0), (8, 13 + y0)):
                col = hexc("a9998a")
            if (x, y) in ((4, 7 + y0), (12, 7 + y0), (8, 14 + y0)):
                col = hexc("7d6d63")
            px(c, x, y, col)


def grass_cap(c, seed=1, flowers=0):
    tile_dirt(c, 4, seed)
    # grass body rows 0..3, ragged edge row 4
    for y in range(0, 5):
        for x in range(16):
            r = rnd(x, y, seed + 11)
            col = T_GRASS
            if y == 0:
                col = T_GRASS_L if r > 0.35 else T_GRASS
            elif y == 1:
                col = T_GRASS_L if r > 0.8 else T_GRASS
            elif y == 2:
                col = T_GRASS_D if r < 0.25 else T_GRASS
            elif y == 3:
                col = T_GRASS_D if r < 0.55 else T_GRASS
            else:  # ragged row 4
                if r < 0.42:
                    continue
                col = T_GRASS_D if r < 0.75 else T_GRASS
            px(c, x, y, col)
    # hanging blades row 5
    for x in range(16):
        if rnd(x, 5, seed + 31) < 0.3:
            px(c, x, 5, T_GRASS_D)
    if flowers:
        # white flower
        fx, fy = 4, 1
        px(c, fx, fy, hexc("fff6e0"))
        px(c, fx + 1, fy, hexc("fff6e0"))
        px(c, fx, fy + 1, hexc("ffd24a"))
        # pink flower
        gx, gy = 11, 2
        px(c, gx, gy, hexc("ff9bb0"))
        px(c, gx + 1, gy, hexc("ffe0e6"))
        px(c, gx, gy + 1, hexc("c95a7a"))


def make_grass_top(seed=1):
    c = blank(16, 16)
    grass_cap(c, seed)
    return c


def make_grass_flowers(seed=2):
    c = blank(16, 16)
    grass_cap(c, seed, flowers=1)
    return c


def make_dirt_tile(seed=3):
    c = blank(16, 16)
    tile_dirt(c, 0, seed)
    return c


def stone_bricks(c, top_row=0, seed=5, moss=False):
    for y in range(16):
        row = y // 4
        offset = 4 if row % 2 else 0
        for x in range(16):
            lx = (x + offset) % 8
            ly = y % 4
            col = T_STONE
            if ly == 0:
                col = T_STONE_L if lx != 0 else T_STONE
            elif ly == 3:
                col = T_STONE_D
            elif lx == 0:
                col = T_STONE_D
            # chip speckles
            if rnd(x, y, seed) < 0.06:
                col = T_STONE_D
            if rnd(x, y, seed + 3) < 0.05:
                col = T_STONE_L
            px(c, x, y, col)
    if top_row:
        for x in range(16):
            r = rnd(x, 0, seed + 9)
            px(c, x, 0, T_STONE_L if r > 0.3 else hexc("c6d4e2"))
    if moss:
        for x in range(16):
            h = 1 + int(rnd(x, 0, seed + 5) * 3)
            if rnd(x, 0, seed + 7) < 0.7:
                for y in range(0, h):
                    px(c, x, y, T_MOSS if rnd(x, y, seed + 8) > 0.3 else T_MOSS_D)
        for (x, y) in ((3, 3), (4, 3), (11, 2), (12, 2), (12, 3)):
            px(c, x, y, T_MOSS_D)


def make_stone_top(seed=5):
    c = blank(16, 16)
    stone_bricks(c, top_row=1, seed=seed, moss=True)
    return c


def make_stone(seed=6):
    c = blank(16, 16)
    stone_bricks(c, top_row=0, seed=seed)
    return c


def make_spikes():
    c = blank(16, 16)
    light = hexc("e8f1fa")
    mid = hexc("9fb3c8")
    dark = hexc("5c7189")
    out = hexc("1f2638")
    for i in range(2):
        bx = i * 8
        # triangle: tip at (bx+3 or 4, 3), base 8 wide at y=15
        for y in range(4, 16):
            half = (y - 4) * 3.6 / 11.0
            x0 = int(round(bx + 3.5 - half))
            x1 = int(round(bx + 3.5 + half))
            for x in range(x0, x1 + 1):
                col = mid
                if x <= bx + 2:
                    col = light
                elif x >= bx + 5:
                    col = dark
                px(c, x, y, col)
            px(c, x0, y, out)
            px(c, x1, y, out)
        px(c, bx + 3, 3, out)
        px(c, bx + 4, 3, out)
        px(c, bx + 3, 4, light)
    return c


def make_bush():
    c = blank(16, 16)
    out = hexc("1c3a2e")
    d = hexc("2e6b4a")
    m = hexc("3f8a5f")
    l = hexc("6fbf7a")
    blobs = [(5, 10, 4.5), (10.5, 10, 4.5), (8, 7.5, 5.2), (12.5, 12, 3.2), (3, 12, 3.2)]
    inside = set()
    for (cx, cy, r) in blobs:
        for y in range(16):
            for x in range(16):
                if (x - cx) ** 2 + ((y - cy) * 1.05) ** 2 <= r * r:
                    inside.add((x, y))
    for (x, y) in inside:
        col = m
        if (x - 6) + (y - 6) * 1.2 < 2 and (x - 8) ** 2 + (y - 8) ** 2 < 20:
            col = l if (x + y) % 3 else m
        if y >= 12:
            col = d
        if any((nx, ny) not in inside for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))):
            col = out
        px(c, x, y, col)
    return c


def make_tileset():
    # Order matters: matches TILE_* constants in scripts/game.gd
    tiles = [
        make_grass_top(1),      # 0 grass top
        make_grass_flowers(2),  # 1 grass top with flowers
        make_dirt_tile(3),      # 2 dirt
        make_stone_top(5),      # 3 stone top (mossy)
        make_stone(6),          # 4 stone
        make_spikes(),          # 5 spikes (decor only, hazard spawned in code)
        make_bush(),            # 6 bush deco (non solid)
    ]
    return hstack(tiles)


# --------------------------------------------------------------------------- background
def lerp(a, b, t):
    return a + (b - a) * t


def lerp_col(a, b, t):
    return tuple(int(round(lerp(a[i], b[i], t))) for i in range(4))


def make_sky(h=270, bands=36):
    top = hexc("3f7fd6")
    mid = hexc("7ec0ee")
    low = hexc("ffe1a8")
    c = [[TRANSPARENT for _ in range(1)] for _ in range(h)]
    for y in range(h):
        t = y / (h - 1)
        # band index for a retro stepped gradient
        bi = min(bands - 1, int(t * bands))
        tt = bi / (bands - 1)
        if tt < 0.62:
            col = lerp_col(top, mid, tt / 0.62)
        else:
            col = lerp_col(mid, low, (tt - 0.62) / 0.38)
        c[y][0] = (col[0], col[1], col[2], 255)
    return c


def periodic(x, w, k, phase):
    return math.sin(2 * math.pi * (x / w) * k + phase)


def make_hills_far(w=480, h=160):
    c = blank(w, h)
    body = hexc("7f9fd6")
    hi = hexc("a3bfe6")
    deep = hexc("6b8bc4")
    for x in range(w):
        hh = 70 + 30 * periodic(x, w, 1, 0.6) + 16 * periodic(x, w, 2, 2.1) + 7 * periodic(x, w, 3, 4.0) + 3 * periodic(x, w, 5, 1.0)
        top = int(h - hh)
        for y in range(max(0, top), h):
            col = body
            if y - top < 3:
                col = hi
            elif y - top > 24 and rnd(x // 2, y // 2, 4) < 0.5:
                col = deep
            px(c, x, y, col)
    return c


def make_hills_near(w=480, h=96):
    c = blank(w, h)
    body = hexc("3a7a62")
    hi = hexc("5aa47f")
    dark = hexc("2a5a4a")
    deep = hexc("234a40")
    for x in range(w):
        hh = 46 + 20 * periodic(x, w, 2, 1.2) + 10 * periodic(x, w, 3, 0.3) + 5 * periodic(x, w, 7, 2.0)
        top = int(h - hh)
        for y in range(max(0, top), h):
            d = y - top
            col = body
            if d < 2:
                col = hi
            elif d < 10 and periodic(x, w, 11, 0.0) > 0.35 and rnd(x, y, 7) < 0.75:
                col = hi if rnd(x, y, 8) < 0.5 else body
            elif d > 20 and rnd(x // 3, y // 2, 9) < 0.18:
                col = dark
            # little tree crown bumps near the crest
            px(c, x, y, col)
    # sparse dark foliage dots
    for i in range(240):
        x = int(rnd(i, 0, 21) * w)
        y = int((0.35 + rnd(i, 1, 22) * 0.6) * h)
        if c[y][x] != TRANSPARENT:
            px(c, x, y, deep if rnd(i, 2, 23) < 0.6 else dark)
            px(c, x + 1 if x + 1 < w else 0, y, deep)
    return c


def make_cloud(w, h, seed):
    c = blank(w, h)
    white = hexc("ffffff")
    shade = hexc("d5e6f5")
    deep = hexc("b9d2ea")
    blobs = []
    n = 4 if w < 56 else 5
    for i in range(n):
        cx = w * (0.16 + 0.68 * i / (n - 1))
        r = h * (0.30 + 0.22 * rnd(i, 0, seed) + 0.14 * math.sin(math.pi * i / (n - 1)))
        cy = h - r * 0.92 - (6 if 0 < i < n - 1 else 0)
        blobs.append((cx, cy, r))
    inside = set()
    for (cx, cy, r) in blobs:
        for y in range(h):
            for x in range(w):
                if (x - cx) ** 2 + ((y - cy) * 0.92) ** 2 <= r * r and y <= h - 2:
                    inside.add((x, y))
    for (x, y) in inside:
        col = white
        if y >= h - 5:
            col = shade
        if y >= h - 3:
            col = deep
        if (x, y) not in inside and y == h - 1:
            continue
        px(c, x, y, col)
    # erase stray pixels below the flat base
    for x in range(w):
        for y in range(h - 1, h):
            if c[y][x] != TRANSPARENT and (x, y) not in inside:
                c[y][x] = TRANSPARENT
    return c


# --------------------------------------------------------------------------- preview
def make_icon():
    """64x64 app icon: the hero on a rounded blue tile."""
    c = canvas(64, 64, hexc("3b7dd8"))
    bg_l, bg_d = hexc("4f97ea"), hexc("2c5aa8")
    for y in range(64):
        for x in range(64):
            # rounded corners
            dx = min(x, 63 - x)
            dy = min(y, 63 - y)
            if dx + dy < 10:
                c[y][x] = hexc("1a1428")
            elif dx + dy < 14:
                c[y][x] = hexc("f2b33d")
            elif y < 32:
                c[y][x] = bg_l if (x + y) % 5 else hexc("5aa6f2")
            else:
                c[y][x] = bg_d if (x - y) % 7 else hexc("3468b8")
    frame = player_frame(PLAYER_TOP_IDLE, "idle", 0)
    big = scale(frame, 2)
    ox, oy = 16, 8
    for j, row in enumerate(big):
        for i, col in enumerate(row):
            if col[3] == 255:
                c[oy + j][ox + i] = col
    return c


def make_preview():
    """Contact sheet of all sprites and tiles, upscaled."""
    # rendered fresh from the generator functions (no PNG decoding needed)
    sheet = [
        scale(make_player(), 4),
        scale(make_gem(), 4),
        scale(make_enemy(), 4),
        scale(make_tileset(), 4),
        scale(make_goal(), 3),
        scale(make_bush(), 4),
    ]
    gap = 6
    w = max(len(s[0]) for s in sheet) + 2 * gap
    h = sum(len(s) for s in sheet) + gap * (len(sheet) + 1)
    bg = hexc("3b4252")
    out = canvas(w, h, bg)
    y = gap
    for s in sheet:
        for j, row in enumerate(s):
            for i, col in enumerate(row):
                if col[3] == 255:
                    out[y + j][gap + i] = col
        y += len(s) + gap
    return out


# --------------------------------------------------------------------------- main
def save(rel, pixels):
    path = os.path.join(ART, rel)
    write_png(path, pixels)
    print("wrote %-28s %dx%d" % (rel, len(pixels[0]), len(pixels)))


def main():
    save("sprites/player.png", make_player())
    save("sprites/gem.png", make_gem())
    save("sprites/enemy.png", make_enemy())
    save("sprites/goal.png", make_goal())
    save("sprites/dust.png", make_dust())
    write_png(os.path.join(ROOT, "icon.png"), make_icon())
    save("sprites/spark.png", make_spark())
    save("tiles/tileset.png", make_tileset())
    save("bg/sky.png", make_sky())
    save("bg/hills_far.png", make_hills_far())
    save("bg/hills_near.png", make_hills_near())
    save("bg/cloud_a.png", make_cloud(48, 18, 1))
    save("bg/cloud_b.png", make_cloud(64, 22, 2))
    write_png(os.path.join(ROOT, "tools", "preview.png"), make_preview())
    print("wrote tools/preview.png")


if __name__ == "__main__":
    main()
