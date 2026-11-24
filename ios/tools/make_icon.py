"""Draws the Mantra app icon (1024x1024, opaque): a mala of beads with guru bead and tassel."""
import math, struct, sys, zlib

SIZE = 1024
BEADS = 27                    # a quarter mala reads better than 108 at icon size
CX, CY, R = 512, 440, 300     # ring centre and radius
BEAD_R = 27
GURU_R = 42

def write_png(path, rows):
    raw = b"".join(b"\x00" + bytes(r) for r in rows)
    chunk = lambda k, b: struct.pack(">I", len(b)) + k + b + struct.pack(">I", zlib.crc32(k + b) & 0xFFFFFFFF)
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0))
                           + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))

def hexrgb(h): return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))

def coverage_circle(x, y, cx, cy, r):
    return max(0.0, min(1.0, r - math.hypot(x - cx, y - cy) + 0.5))

def coverage_segment(x, y, ax, ay, bx, by, w):
    vx, vy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy)))
    d = math.hypot(x - (ax + t * vx), y - (ay + t * vy))
    return max(0.0, min(1.0, w / 2 - d + 0.5))

def draw(bg, bead, guru, path):
    bg, bead, guru = hexrgb(bg), hexrgb(bead), hexrgb(guru)
    step = 2 * math.pi / (BEADS + 1)          # one slot left for the guru bead at the bottom
    gx, gy = CX, CY + R
    tassel = [(gx, gy + GURU_R - 6, gx - 40, gy + 165), (gx, gy + GURU_R - 6, gx, gy + 178),
              (gx, gy + GURU_R - 6, gx + 40, gy + 165)]
    rows = []
    for y in range(SIZE):
        row = bytearray()
        for x in range(SIZE):
            c = list(bg)
            dx, dy = x - CX, y - CY
            dist = math.hypot(dx, dy)
            a = 0.0
            if abs(dist - R) < BEAD_R + 2:
                ang = math.atan2(dx, dy)                  # 0 = straight down
                k = round(ang / step)
                if k != 0:
                    bx = CX + R * math.sin(k * step); by = CY + R * math.cos(k * step)
                    a = coverage_circle(x, y, bx, by, BEAD_R)
            col = bead
            g = coverage_circle(x, y, gx, gy, GURU_R)
            if y > gy:
                g = max(g, max(coverage_segment(x, y, *s, 13) for s in tassel))
            if g > a: a, col = g, guru
            if a:
                c = [round(c[i] * (1 - a) + col[i] * a) for i in range(3)]
            row += bytes(c)
        rows.append(row)
    write_png(path, rows)

variants = {"white": ("000000", "f2f2f2", "ffffff"),
            "saffron": ("0d0b08", "d9a441", "f2e6cf"),
            "robe": ("130b0a", "d9a441", "b0473f"),
            "maroon": ("0e0909", "b0473f", "f0dfda")}
name = sys.argv[1]
draw(*variants[name], sys.argv[2])
print("wrote", sys.argv[2])
