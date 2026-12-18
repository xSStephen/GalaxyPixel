"""Makes the original test sprites in tools/fixtures/enemies, laid out like
Arkerion's enemy folder (regular_enemy/, elite_enemy/, mini_bosses.png).

They exist so the enemy recolour tests don't need Arkerion's art, which isn't
covered by this repo's license. Shapes are random but seeded: metal-grey hull,
glowing cyan core and engines, dark outline, symmetric silhouette.

    python3 tools/fixtures/make_enemy_fixtures.py
"""
import colorsys, math, os, random
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "enemies")
ACCENT = 0.53  # cyan


def ship(seed, size):
    rnd = random.Random(seed)
    half = size // 2
    k = size / 64
    mask = [[0] * half for _ in range(size)]

    def ell(cx, cy, rx, ry):
        for y in range(size):
            for x in range(half):
                if ((x - cx) / max(rx, 1)) ** 2 + ((y - cy) / max(ry, 1)) ** 2 <= 1:
                    mask[y][x] = 1

    def rect(x0, y0, x1, y1):
        for y in range(max(0, y0), min(size, y1)):
            for x in range(max(0, x0), min(half, x1)):
                mask[y][x] = 1

    ell(half - 1, rnd.randint(int(24 * k), int(34 * k)), rnd.randint(int(7 * k), int(11 * k)), rnd.randint(int(13 * k), int(20 * k)))
    pods = []
    for _ in range(rnd.randint(2, 3)):
        p = (rnd.randint(int(6 * k), half - int(8 * k)), rnd.randint(int(16 * k), int(44 * k)), rnd.randint(int(3 * k), int(7 * k)), rnd.randint(int(4 * k), int(9 * k)))
        ell(*p)
        pods.append(p)
    for _ in range(rnd.randint(1, 2)):
        y = rnd.randint(int(20 * k), int(42 * k))
        rect(rnd.randint(int(6 * k), int(14 * k)), y, half, y + max(2, int(3 * k)))
    full = [[mask[y][x] if x < half else mask[y][size - 1 - x] for x in range(size)] for y in range(size)]

    def inside(x, y):
        return 0 <= x < size and 0 <= y < size and full[y][x]

    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    core_y, core_r = rnd.randint(int(26 * k), int(36 * k)), rnd.randint(int(3 * k), int(5 * k))
    engines = [(p[0], p[1] + p[3] - 1) for p in pods]
    for y in range(size):
        for x in range(size):
            if not full[y][x]:
                continue
            edge = sum(not inside(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            band = ((x // max(1, int(4 * k))) + (y // max(1, int(5 * k)))) % 2
            light = 0.62 - 0.006 * x / k - 0.004 * y / k + (0.06 if band else 0) - (0.12 if edge else 0)
            h, s, v = 0.62, 0.10, max(0.2, min(0.85, light))
            mx = x if x < half else size - 1 - x
            d_core = math.hypot(x - (size / 2 - 0.5), y - core_y)
            if d_core <= core_r:
                t = 1 - d_core / core_r
                h, s, v = ACCENT, 0.85 - 0.55 * t, 0.65 + 0.35 * t
            for ex, ey in engines:
                if abs(mx - ex) <= max(1, int(1.5 * k)) and abs(y - ey) <= max(1, int(1.5 * k)):
                    h, s, v = ACCENT, 0.7, 0.95
            r, g, b = colorsys.hsv_to_rgb(h, s, v)
            px[x, y] = (round(r * 255), round(g * 255), round(b * 255), 255)
    out = img.copy()
    po = out.load()
    for y in range(size):
        for x in range(size):
            if not full[y][x] and any(inside(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                po[x, y] = (14, 12, 22, 255)
    return out


def sheet(seeds, size):
    s = Image.new("RGBA", (size * len(seeds), size), (0, 0, 0, 0))
    for i, seed in enumerate(seeds):
        s.alpha_composite(ship(seed, size), (i * size, 0))
    return s


os.makedirs(os.path.join(OUT, "regular_enemy"), exist_ok=True)
os.makedirs(os.path.join(OUT, "elite_enemy"), exist_ok=True)
sheet([11, 12, 13, 14, 15], 64).save(os.path.join(OUT, "regular_enemy", "testa_regular_enemy.png"))
sheet([21, 22, 23, 24], 128).save(os.path.join(OUT, "elite_enemy", "testa_elite_enemy.png"))
sheet([31, 32], 128).save(os.path.join(OUT, "mini_bosses.png"))
print("wrote", OUT)
