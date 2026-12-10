#!/usr/bin/env python3
"""Pályagenerátor a Kábelbogozóhoz.

Véletlen, de ellenőrzött pályákat készít a levels/ mappába. Minden szál más
rétegben van, így minden pálya megoldható (mindig van legfelső szál).
A nehézséget a szálak száma, a kereszteződések száma és a függőségi lánc
hossza (hány szálat kell kivenni egy adott szál előtt) adja.

Használat:
    python3 tools/gen_levels.py            # 004-030 újragenerálása
    python3 tools/gen_levels.py --preview  # + docs/levels_preview.png
"""
import json
import math
import random
import sys
from pathlib import Path

W, H = 600, 800
EDGE_MARGIN = 70        # a kivezetők ne legyenek a levágott sarkokban
HEAD_MARGIN = 70
MIN_HEAD_DIST = 110     # fejek egymástól (megfogási kör 48 px)
MIN_EXIT_DIST = 90
MIN_HEAD_TO_PATH = 46   # más szál ne fusson a fej alatt / mellett
MIN_EXIT_TO_PATH = 40
MIN_CROSS_ANGLE = 28    # fok; túl lapos kereszteződés nehezen olvasható
NEAR_MISS = 26          # két szál ne fusson ennyire közel keresztezés nélkül
MAX_LEN = 1250

COLORS = ["#FF8A3D", "#3FD8E0", "#A78BFA", "#FF5FA2", "#A3E635",
          "#FACC15", "#4F8CFF", "#FF4D4D", "#E2E8F0"]

# (szálak, min. kereszteződés, min. lánchossz) pályánként, 4-től 30-ig
PLAN = (
    [(3, 2, 2)] * 3 +                                  # 4-6
    [(4, 3, 3)] * 2 + [(4, 4, 3)] * 2 +                # 7-10
    [(5, 5, 3)] * 2 + [(5, 6, 4)] * 3 +                # 11-15
    [(6, 7, 4)] * 2 + [(6, 8, 5)] * 3 +                # 16-20
    [(7, 9, 5)] * 2 + [(7, 10, 6)] * 3 +               # 21-25
    [(8, 11, 6)] * 2 + [(8, 12, 7)] * 2 + [(9, 13, 7)]  # 26-30
)


def catmull(cps, steps=14):
    """Ugyanaz a simítás, mint a Godotban (Bézier, érintő = (p[i+1]-p[i-1])/6)."""
    n = len(cps)
    out = [cps[0]]
    for i in range(n - 1):
        p0 = cps[i]
        p3 = cps[i + 1]
        a = cps[max(i - 1, 0)]
        b = cps[min(i + 2, n - 1)]
        t1 = ((p3[0] - a[0]) / 6, (p3[1] - a[1]) / 6)
        t2 = ((b[0] - p0[0]) / 6, (b[1] - p0[1]) / 6)
        p1 = (p0[0] + t1[0], p0[1] + t1[1])
        p2 = (p3[0] - t2[0], p3[1] - t2[1])
        for s in range(1, steps + 1):
            t = s / steps
            u = 1 - t
            out.append((
                u**3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t**3 * p3[0],
                u**3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t**3 * p3[1],
            ))
    return out


def seg_inter(p, p2, q, q2):
    r = (p2[0] - p[0], p2[1] - p[1])
    s = (q2[0] - q[0], q2[1] - q[1])
    d = r[0] * s[1] - r[1] * s[0]
    if abs(d) < 1e-9:
        return None
    qp = (q[0] - p[0], q[1] - p[1])
    t = (qp[0] * s[1] - qp[1] * s[0]) / d
    u = (qp[0] * r[1] - qp[1] * r[0]) / d
    if 0 <= t <= 1 and 0 <= u <= 1:
        ang = abs(math.degrees(math.atan2(d, r[0] * s[0] + r[1] * s[1])))
        ang = min(ang, 180 - ang)
        return (p[0] + t * r[0], p[1] + t * r[1]), ang
    return None


def crossings(a, b):
    out = []
    for i in range(len(a) - 1):
        for j in range(len(b) - 1):
            x = seg_inter(a[i], a[i + 1], b[j], b[j + 1])
            if x:
                out.append(x)
    return out


def dist_pt_seg(p, a, b):
    ab = (b[0] - a[0], b[1] - a[1])
    l2 = ab[0] ** 2 + ab[1] ** 2
    t = 0 if l2 == 0 else max(0, min(1, ((p[0] - a[0]) * ab[0] + (p[1] - a[1]) * ab[1]) / l2))
    return math.dist(p, (a[0] + t * ab[0], a[1] + t * ab[1]))


def dist_pt_path(p, path):
    return min(dist_pt_seg(p, path[i], path[i + 1]) for i in range(len(path) - 1))


def length(path):
    return sum(math.dist(path[i], path[i + 1]) for i in range(len(path) - 1))


def self_cross(path):
    for i in range(len(path) - 1):
        for j in range(i + 2, len(path) - 1):
            if seg_inter(path[i], path[i + 1], path[j], path[j + 1]):
                return True
    return False


def random_exit(rng):
    side = rng.randrange(4)
    if side == 0:
        x = rng.uniform(EDGE_MARGIN, W - EDGE_MARGIN); return (x, 0), (x, 80)
    if side == 1:
        x = rng.uniform(EDGE_MARGIN, W - EDGE_MARGIN); return (x, H), (x, H - 80)
    if side == 2:
        y = rng.uniform(EDGE_MARGIN, H - EDGE_MARGIN); return (0, y), (80, y)
    y = rng.uniform(EDGE_MARGIN, H - EDGE_MARGIN); return (W, y), (W - 80, y)


def random_rope(rng):
    head = (rng.uniform(HEAD_MARGIN, W - HEAD_MARGIN), rng.uniform(HEAD_MARGIN, H - HEAD_MARGIN))
    exit_pt, inner = random_exit(rng)
    mids = [(rng.uniform(60, W - 60), rng.uniform(60, H - 60)) for _ in range(rng.choice([1, 1, 2]))]
    cps = [head] + mids + [inner, exit_pt]
    return [(round(x), round(y)) for x, y in cps]


def rope_ok(path):
    if self_cross(path) or length(path) > MAX_LEN or length(path) < 350:
        return False
    for x, y in path[:-6]:
        if not (15 <= x <= W - 15 and 15 <= y <= H - 15):
            return False
    # ne legyen éles hajtűkanyar: kb. 40 px-es ablakon belül max 95° fordulás
    pts = [path[0]]
    for p in path[1:]:
        if math.dist(p, pts[-1]) >= 12:
            pts.append(p)
    for i in range(2, len(pts) - 2):
        a = (pts[i][0] - pts[i - 2][0], pts[i][1] - pts[i - 2][1])
        b = (pts[i + 2][0] - pts[i][0], pts[i + 2][1] - pts[i][1])
        ang = abs(math.degrees(math.atan2(a[0] * b[1] - a[1] * b[0], a[0] * b[0] + a[1] * b[1])))
        if ang > 95:
            return False
    return True


def depth(n, blockers):
    memo = {}

    def d(i):
        if i not in memo:
            memo[i] = 1 + max((d(b) for b in blockers[i]), default=0)
        return memo[i]
    return max(d(i) for i in range(n))


def try_level(rng, n, min_cross, min_depth):
    cps_list, paths = [], []
    for _ in range(n):
        for _attempt in range(200):
            cps = random_rope(rng)
            path = catmull(cps)
            if not rope_ok(path):
                continue
            head, ex = cps[0], cps[-1]
            if any(math.dist(head, c[0]) < MIN_HEAD_DIST for c in cps_list):
                continue
            if any(math.dist(ex, c[-1]) < MIN_EXIT_DIST for c in cps_list):
                continue
            if any(dist_pt_path(head, p) < MIN_HEAD_TO_PATH or dist_pt_path(ex, p) < MIN_EXIT_TO_PATH
                   or dist_pt_path(c[0], path) < MIN_HEAD_TO_PATH or dist_pt_path(c[-1], path) < MIN_EXIT_TO_PATH
                   for c, p in zip(cps_list, paths)):
                continue
            bad = False
            for p in paths:
                xs = crossings(path, p)
                if any(ang < MIN_CROSS_ANGLE for _, ang in xs):
                    bad = True; break
                # közeli párhuzamos futás keresztezés nélkül
                pts = [pt for pt, _ in xs]
                for q in path[::2]:
                    if all(math.dist(q, c) > 50 for c in pts) and dist_pt_path(q, p) < NEAR_MISS:
                        bad = True; break
                if bad:
                    break
            if bad:
                continue
            cps_list.append(cps)
            paths.append(path)
            break
        else:
            return None

    layers = list(range(n))
    rng.shuffle(layers)
    blockers = [[] for _ in range(n)]
    total = 0
    for i in range(n):
        crossed_any = False
        for j in range(n):
            if i != j and crossings(paths[i], paths[j]):
                crossed_any = True
                if layers[j] > layers[i]:
                    blockers[i].append(j)
                if i < j:
                    total += len(crossings(paths[i], paths[j]))
        if not crossed_any:
            return None
    if total < min_cross or depth(n, blockers) < min_depth:
        return None
    colors = COLORS[:n]
    rng.shuffle(colors)
    ropes = [{"color": colors[i], "layer": layers[i], "points": [list(p) for p in cps_list[i]]} for i in range(n)]
    return {"ropes": ropes, "_stats": {"crossings": total, "depth": depth(n, blockers)}}


def main():
    root = Path(__file__).resolve().parent.parent
    out_dir = root / "levels"
    made = []
    for idx, (n, mc, md) in enumerate(PLAN, start=4):
        rng = random.Random(1000 + idx)
        level = None
        tries = 0
        while level is None:
            tries += 1
            level = try_level(rng, n, mc, md)
        stats = level.pop("_stats")
        level = {"name": f"{idx}. pálya", **level}
        with open(out_dir / f"{idx:03d}.json", "w", encoding="utf-8") as f:
            f.write("{\n")
            f.write(f'  "name": {json.dumps(level["name"], ensure_ascii=False)},\n')
            f.write('  "ropes": [\n')
            rows = [f"    {json.dumps(r)}" for r in level["ropes"]]
            f.write(",\n".join(rows) + "\n  ]\n}\n")
        made.append((idx, n, stats, tries))
        print(f"{idx:3d}: {n} szál, {stats['crossings']:2d} keresztezés, lánc {stats['depth']}  ({tries} próba)")
    if "--preview" in sys.argv:
        preview(out_dir, root / "docs" / "levels_preview.png")


def preview(out_dir, png):
    from PIL import Image, ImageDraw
    files = sorted(out_dir.glob("*.json"))
    cols, scale = 6, 0.3
    tw, th = int(W * scale), int(H * scale)
    rows = math.ceil(len(files) / cols)
    img = Image.new("RGB", (cols * (tw + 12) + 12, rows * (th + 30) + 12), "#0E171C")
    dr = ImageDraw.Draw(img)
    for k, f in enumerate(files):
        data = json.loads(f.read_text(encoding="utf-8"))
        ox = 12 + (k % cols) * (tw + 12)
        oy = 12 + (k // cols) * (th + 30) + 18
        dr.text((ox, oy - 16), f.stem, fill="#4FE3D6")
        dr.rectangle([ox, oy, ox + tw, oy + th], fill="#111D23", outline="#8C979E")
        for r in sorted(data["ropes"], key=lambda r: r["layer"]):
            path = [(ox + x * scale, oy + y * scale) for x, y in catmull([tuple(p) for p in r["points"]])]
            dr.line(path, fill="#111D23", width=8, joint="curve")
            dr.line(path, fill=r["color"], width=5, joint="curve")
            hx, hy = path[0]
            dr.ellipse([hx - 6, hy - 6, hx + 6, hy + 6], fill="#8C979E")
            dr.ellipse([hx - 3, hy - 3, hx + 3, hy + 3], fill=r["color"])
    img.save(png)
    print("előnézet:", png)


if __name__ == "__main__":
    main()
