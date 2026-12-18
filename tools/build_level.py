#!/usr/bin/env python3
"""Generate levels/level1.txt (Mosslight's single handcrafted stage).

The level is an ASCII grid of 17 rows (16px tiles) and 224 columns:

    #  ground (grass top is chosen automatically by the game)
    S  stone (top / buried tile is chosen automatically by the game)
    B  bush decoration (non-solid)
    ^  spike (hazard sits on the ground below it)
    o  gem
    e  enemy (stands on the solid cell below it)
    c  checkpoint (stands on the solid cell below it)
    G  goal flag (stands on the solid cell below it)
    P  player spawn (stands on the solid cell below it)
    .  empty air

Run:  python tools/build_level.py
"""

from pathlib import Path
from collections import Counter

W, H, BASE = 224, 17, 14  # 224 x 17 tiles, main ground top at row 14

grid = [["."] * W for _ in range(H)]


def ground(x0, x1, top=BASE):
    """Fill solid grass ground from x0..x1 (inclusive) down to the bottom."""
    for x in range(x0, x1 + 1):
        for y in range(top, H):
            grid[y][x] = "#"


def stone(x, y):
    grid[y][x] = "S"


def stone_span(y, x0, x1):
    for x in range(x0, x1 + 1):
        stone(x, y)


def marker(ch, x, y):
    assert grid[y][x] == ".", f"marker {ch!r} at ({x},{y}) collides with {grid[y][x]!r}"
    grid[y][x] = ch


# ---------------------------------------------------------------- terrain
# A: opening meadow -> 3-wide pit -> enemy meadow -> stairs -> plateau (top 12)
ground(0, 25, 14)
ground(29, 44, 14)            # pit 1: x26..28
ground(45, 46, 13)            # one-tile stair step
ground(47, 60, 12)            # plateau, top 12

# 4-wide pit 2: x61..64
ground(65,94,12)            # checkpoint, low stone blocks, spikes, checkpoint
ground(95,101,13)           # small enemy ledge before pit 3

# Pit 3: x102..107 with one raised stepping stone (x104..106, row 12)
stone_span(12, 104, 106)

# Rising plateaus: tops 13 / 12 / 11 / 10
ground(108, 112, 13)
ground(113, 117, 12)
ground(118, 122, 11)
ground(123, 128, 10)

# 4-wide pit 4: x129..132; landing meadow (top 14) with cp, spikes, enemy
ground(133, 158, 14)

# Long pit x159..176: three 3-tile stepping stones climbing one tile each
stone_span(13, 161, 163)
stone_span(12, 166, 168)
stone_span(11, 171, 173)

# Final stretch (top 14) and the ruined stone wall that closes the stage
ground(177, 217, 14)
ground(218, 223, 14)
for y in range(8, 14):
    stone_span(y, 218, 223)

# Low stone blocks sitting on the top-12 ledge (one tile high)
stone_span(11, 71, 73)
stone_span(11, 76, 78)
stone_span(11, 89, 90)

# Final floating platform (two tiles above the ground)
stone_span(12, 199, 202)

# ---------------------------------------------------------------- markers
# Player spawn
marker("P", 4, 13)

# Bushes (row above the surface they decorate)
for y, xs in [
    (13, [1, 2, 12, 13, 21, 22]),
    (13, [30, 31, 43, 44]),
    (11, [48, 49, 58, 59]),
    (11, [86, 87]),
    (13, [133, 134, 155, 156, 157]),
    (13, [178, 179, 197, 216, 217]),
]:
    for x in xs:
        marker("B", x, y)

# Gems
GEMS = [
    # opening meadow trail
    (7, 12), (8, 11), (9, 12), (16, 12), (17, 11), (18, 12),
    # arc over pit 1 (x26..28)
    (26, 12), (27, 11), (28, 12),
    # enemy meadow: flank gems + stomp reward above the enemy
    (33, 12), (36, 11), (39, 12),
    # plateau top 12: hop arc
    (52, 10), (53, 9), (54, 10),
    # rewards for the two low stone blocks
    (72, 10), (77, 10),
    # arc over the three ground spikes (x81..83)
    (81, 9), (82, 8), (83, 9),
    # hop arc over the stepping-stone pit (x102..107, stone at x104..106)
    (103, 10), (105, 10), (107, 11),
    # rising plateaus 13 / 12 / 10
    (110, 10), (115, 9), (125, 8), (126, 7), (127, 8),
    # arc over the three ground spikes in the meadow (x146..148)
    (146, 11), (147, 10), (148, 11),
    # lead-in arc before the long pit
    (152, 12), (153, 11), (154, 12),
    # one gem on each stepping stone, then a welcome arc after the long pit
    (162, 12), (167, 11), (172, 10), (178, 12), (179, 11), (180, 12),
    # arc over the three ground spikes in the final stretch (x192..194)
    (192, 11), (193, 10), (194, 11),
    # hop arc over the final floating platform (top row 12, x199..202)
    (200, 10), (201, 9), (202, 10),
]
for x, y in GEMS:
    marker("o", x, y)

# Enemies: (column, row) with the cell below solid
ENEMIES = [(36, 13), (98, 12), (120, 10), (141, 13), (187, 13), (211, 13)]
for x, y in ENEMIES:
    marker("e", x, y)

# Spikes: three compact clusters of three, each with solid ground below
SPIKES = [(81, 11), (82, 11), (83, 11),
          (146, 13), (147, 13), (148, 13),
          (192, 13), (193, 13), (194, 13)]
for x, y in SPIKES:
    marker("^", x, y)

# Checkpoints and goal
CHECKPOINTS = [(67, 11), (93, 11), (136, 13), (181, 13), (205, 13)]
for x, y in CHECKPOINTS:
    marker("c", x, y)
marker("G", 214, 13)

# ---------------------------------------------------------------- validate
def solid(x, y):
    return 0 <= y < H and 0 <= x < W and grid[y][x] in "#S"


assert all(len(r) == W for r in grid), "every row must be exactly 224 columns"

# Every stand-on-ground marker has solid ground directly beneath it.
for ch, coords in [("P", [(4, 13)]), ("e", ENEMIES), ("c", CHECKPOINTS),
                   ("G", [(214, 13)]), ("^", SPIKES),
                   ("B", [(x, y) for y, xs in [
                       (13, [1, 2, 12, 13, 21, 22]),
                       (13, [30, 31, 43, 44]),
                       (11, [48, 49, 58, 59]),
                       (11, [86, 87]),
                       (13, [133, 134, 155, 156, 157]),
                       (13, [178, 179, 197, 216, 217]),
                   ] for x in xs])]:
    for x, y in coords:
        assert solid(x, y + 1), f"{ch} at ({x},{y}) is floating"

# Markers standing in hazards or walls must not overlap.
for x, y in [(213, 12), (214, 12), (215, 12), (214, 11)]:
    assert grid[y][x] == ".", f"goal space blocked at ({x},{y})"

# Stone tiles on row 12 must actually sit over open air / lower terrain,
# never replacing ground rows they were meant to decorate.
for x0, x1, y in [(161, 163, 13), (166, 168, 12), (171, 173, 11),
                  (104, 106, 12), (199, 202, 12)]:
    for x in range(x0, x1 + 1):
        assert grid[y][x] == "S", f"missing stone at ({x},{y})"

# Void pits: no accidental ground inside them.
for x in list(range(26, 29)) + list(range(61, 65)) + list(range(129, 133)):
    for y in range(H):
        assert grid[y][x] in ".o", f"pit column {x} is blocked at row {y} by {grid[y][x]!r}"
for x in list(range(159, 177)) + list(range(102, 108)):
    for y in range(10, H):
        assert grid[y][x] in ".oS", f"pit column {x} has floor/obstacle at row {y}: {grid[y][x]!r}"
        if grid[y][x] == "S":
            assert y == 12 or (y in (11, 12, 13) and 161 <= x <= 173), f"stray stone in pit at ({x},{y})"
assert all(grid[14][x] == "." for x in range(102, 108)), "pit 3 has ground on row 14"

# ---------------------------------------------------------------- write
out = Path(__file__).resolve().parent.parent / "levels" / "level1.txt"
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text("\n".join("".join(row) for row in grid) + "\n", encoding="utf-8")

counts = Counter(ch for row in grid for ch in row if ch not in ".#")
print(f"wrote {out} ({W}x{H})")
print("markers:", ", ".join(f"{k}={counts[k]}" for k in sorted(counts)))
