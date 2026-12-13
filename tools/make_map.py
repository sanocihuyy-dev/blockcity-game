# Peta Port Calder - rancangan tetap. Edit file ini lalu jalankan: python make_map.py > ../map.json
import json, math, sys
W, H = 80, 56
g = [['T'] * W for _ in range(H)]
def inb(x, y): return 0 <= x < W and 0 <= y < H
def rect(x0, x1, y0, y1, ch):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if inb(x, y) and g[y][x] != '~': g[y][x] = ch
def ell(cx, cy, rx, ry, ch):
    for y in range(H):
        for x in range(W):
            if g[y][x] != '~' and ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 < 1: g[y][x] = ch
# laut: utara dan barat
for x in range(W):
    d = 5 + round(2.5 * math.sin(x / 7.0)) + round(1.5 * math.sin(x / 3.1 + 1))
    for y in range(max(0, d)): g[y][x] = '~'
for y in range(H):
    d = 4 + round(2 * math.sin(y / 6.0 + 2))
    for x in range(max(0, d)): g[y][x] = '~'
# pegunungan dan batas selatan/timur
ell(10, 48, 11, 8, 'M'); ell(72, 44, 10, 12, 'M'); ell(74, 10, 6, 6, 'M')
rect(0, W - 1, 54, 55, 'M'); rect(78, 79, 0, H - 1, 'M')
# ladang
rect(8, 30, 36, 52, 'F'); rect(60, 76, 30, 50, 'F'); rect(48, 58, 44, 53, 'F')
ell(10, 48, 9, 6, 'M')
# permukiman
rect(28, 56, 35, 46, 'S'); rect(62, 74, 14, 30, 'S'); rect(12, 26, 14, 34, 'S')
rect(22, 31, 30, 40, 'I')
rect(30, 54, 14, 34, 'O')
rect(35, 49, 19, 30, 'D')
rect(31, 33, 26, 28, 'P'); rect(44, 45, 26, 27, 'P'); rect(38, 39, 31, 32, 'P')
rect(24, 44, 6, 12, 'H')
rect(62, 76, 7, 9, 'A'); rect(66, 72, 10, 11, 'A'); rect(60, 78, 4, 6, 'L'); rect(60, 78, 12, 13, 'L')
# sungai
pts = [(74, 48), (68, 42), (60, 36), (57, 29), (56, 22), (52, 15), (48, 9), (46, 6)]
for (ax, ay), (bx, by) in zip(pts, pts[1:]):
    n = int(max(abs(bx - ax), abs(by - ay)) * 3)
    for k in range(n + 1):
        px = ax + (bx - ax) * k / n; py = ay + (by - ay) * k / n
        for y in range(int(py) - 2, int(py) + 3):
            for x in range(int(px) - 2, int(px) + 3):
                if inb(x, y) and g[y][x] != '~' and (x - px) ** 2 + (y - py) ** 2 < 1.7: g[y][x] = 'r'
# pantai
snap = [row[:] for row in g]
for y in range(H):
    for x in range(W):
        if snap[y][x] in 'TLFSOPM':
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if inb(x + dx, y + dy) and snap[y + dy][x + dx] == '~': g[y][x] = 'b'
# landmark (koordinat peta)
LM = {"plaza": (42, 24), "cityhall": (38, 22), "gunshop": (45, 25), "garage": (33, 29), "hospital": (46, 21),
      "harbor": (34, 9), "lighthouse": (9, 9), "beach": (18, 8), "steelyard": (26, 35), "farm": (18, 42),
      "airfield": (68, 8), "observatory": (66, 34),
      "dealer": (40, 27), "burger": (37, 26), "minimart": (47, 27), "clothes": (36, 21), "diner": (44, 22)}
for k, (x, y) in LM.items():
    if g[y][x] in '~rM': print("LANDMARK DI AIR/GUNUNG:", k, g[y][x], file=sys.stderr)
# jalan
hr = [[0] * W for _ in range(H)]; vr = [[0] * W for _ in range(H)]
for y in range(H):
    for x in range(W):
        if g[y][x] in 'DOSHIP': hr[y][x] = 1; vr[y][x] = 1
for y in (8, 16, 24, 32, 40, 48):
    for x in range(W):
        if g[y][x] not in '~M': hr[y][x] = 1
for x in (12, 24, 36, 48, 60, 72):
    for y in range(H):
        if g[y][x] not in '~M': vr[y][x] = 1
for k, (x, y) in LM.items():
    if g[y][x] not in '~rM': hr[y][x] = 1; vr[y][x] = 1
    if g[y - 1][x] not in '~rM': hr[y - 1][x] = 1
    if g[y][x - 1] not in '~rM': vr[y][x - 1] = 1
out = {"w": W, "h": H, "rows": [''.join(r) for r in g],
       "hr": [''.join(map(str, r)) for r in hr], "vr": [''.join(map(str, r)) for r in vr],
       "lm": {k: [x - W // 2, y - H // 2] for k, (x, y) in LM.items()}}
print(json.dumps(out))
