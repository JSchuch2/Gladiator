"""Draws the arena ground textures from nothing: rings of slate flagstones, a marble cross
(the pale cross of the old pixel floor), a worn walkway, and a rune band that glows where the
old floor had its cyan ring.

    python tools/art/make_ground.py [size] [folder]

Needs numpy, scipy and Pillow. Writes albedo, normal, orm (occlusion, roughness), emission and a
small tiling detail pair.
"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

N = int(sys.argv[1]) if len(sys.argv) > 1 else 4096
OUT = sys.argv[2] if len(sys.argv) > 2 else "assets/ground"
SIZE = 7.5                       # metres covered by the texture, same as the old floor sprite
PX = SIZE / N
TAU = 2 * np.pi
f32 = np.float32
rng = np.random.default_rng(3)

R_MEDALLION, R_FIELD, R_TRACK, R_BAND, R_OUT = 0.5, 2.96, 3.40, 3.56, 3.70
OUTSIDE, FIELD, TRACK, INLAY, CURB, BAND, MEDALLION = range(7)
GAP, BEVEL = 0.008, 0.014


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def up(a):
    return np.asarray(Image.fromarray(a.astype(f32), "F").resize((N, N), Image.BICUBIC))


def fbm(cells, octaves, gain=0.5):
    """Layered noise, roughly -2..2. `cells` is how many blobs fit across the texture."""
    cells = max(2, cells * N // 4096 if cells > 256 else cells)
    total = np.zeros((N, N), f32)
    amp, norm = 1.0, 0.0
    for i in range(octaves):
        g = min(cells * 2 ** i, N)
        layer = rng.standard_normal((g, g)).astype(f32)
        total += amp * (layer if g == N else up(layer))
        norm += amp * amp
        amp *= gain
    return total / np.sqrt(norm)


def segment_distance(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    t = np.clip(((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy + 1e-9), 0, 1)
    return np.hypot(px - ax - t * dx, py - ay - t * dy)


axis = ((np.arange(N, dtype=f32) + 0.5) / N - 0.5) * SIZE
X, Z = np.meshgrid(axis, axis)
X = X + fbm(10, 3) * 0.012        # wobble, so no edge is ruler straight
Z = Z + fbm(10, 3) * 0.012
r = np.hypot(X, Z)
th = np.arctan2(Z, X) % TAU

kind = np.zeros((N, N), np.uint8)
stone = np.zeros((N, N), np.int32)
edge = np.full((N, N), 1.0, f32)  # distance to the nearest joint
next_id = 1

# Rings of stones: ten in the field, one of long slabs to walk on, one of kerb blocks.
bounds = np.linspace(R_MEDALLION, R_FIELD, 11)
bounds[1:-1] += rng.uniform(-0.03, 0.03, 9)
rings = [(bounds[i], bounds[i + 1], 0.34, FIELD) for i in range(10)]
rings += [(R_FIELD, R_TRACK, 0.58, TRACK), (R_BAND, R_OUT, 0.42, CURB)]
for r0, r1, length, k in rings:
    m = (r >= r0) & (r < r1)
    n = max(5, int(round(TAU * (r0 + r1) / 2 / length)))
    cuts = np.sort((np.arange(n) + rng.uniform(-0.22, 0.22, n)) / n * TAU)
    cuts -= cuts[0]
    t = (th[m] - rng.uniform(0, TAU)) % TAU
    i = np.searchsorted(cuts, t, side="right") - 1
    ends = np.append(cuts, TAU)
    rm = r[m]
    edge[m] = np.minimum(np.minimum(t - cuts[i], ends[i + 1] - t) * rm, np.minimum(rm - r0, r1 - rm))
    stone[m] = next_id + i
    kind[m] = k
    next_id += n

m = (r >= R_TRACK) & (r < R_BAND)
edge[m] = np.minimum(r[m] - R_TRACK, R_BAND - r[m])
stone[m], kind[m] = next_id, BAND
m = r < R_MEDALLION
edge[m] = R_MEDALLION - r[m]
stone[m], kind[m] = next_id + 1, MEDALLION
next_id += 2

# The marble cross laid over the field.
HALF, SLAB = 0.17, 0.41
in_field = (r >= R_MEDALLION) & (r < R_FIELD)
for a, (along, across) in enumerate(((X, Z), (Z, X))):
    near = in_field & (np.abs(across) >= HALF) & (kind == FIELD)
    edge[near] = np.minimum(edge[near], np.abs(across[near]) - HALF)
    m = in_field & (np.abs(across) < HALF)
    q = (np.abs(along[m]) - R_MEDALLION) / SLAB
    k = np.floor(q)
    d = np.minimum(HALF - np.abs(across[m]), np.minimum(q - k, 1 - (q - k)) * SLAB)
    edge[m] = np.minimum(d, np.minimum(R_FIELD - r[m], r[m] - R_MEDALLION))
    stone[m] = next_id + k.astype(np.int32) + 20 * (along[m] > 0) + 40 * a
    kind[m] = INLAY
next_id += 80

is_kind = [kind == k for k in range(7)]
rough_stone = is_kind[FIELD] | is_kind[TRACK] | is_kind[CURB]

fine = fbm(512, 3, 0.6)
mid = fbm(128, 3)
low = fbm(6, 4)

edge += mid * 0.0035 * (kind != BAND)                     # chipped edges
top = smooth(GAP * 0.4, GAP + BEVEL, edge)                # 0 in the joint, 1 on the stone
tone = rng.standard_normal(next_id).astype(f32)[stone]
mix_hue = rng.random(next_id).astype(f32)[stone]

height = top * (0.012 + rng.uniform(-1, 1, next_id).astype(f32)[stone] * 0.0018)
height += top * fine * 0.0009
height -= top * 0.0025 * smooth(1.2, 2.0, mid) * rough_stone
crack = np.exp(-(fbm(24, 4, 0.55) / 0.035) ** 2) * (rng.random(next_id) > 0.75)[stone] * top * rough_stone
height -= crack * 0.005

# Engraved runes around the rim, and a sigil in the middle.
engraved_rim = np.zeros((N, N), f32)
m = is_kind[BAND]
GLYPHS = 120
cell = TAU * (R_TRACK + R_BAND) / 2 / GLYPHS
q = th[m] / TAU * GLYPHS
g = np.floor(q).astype(np.int32) % GLYPHS
lx = (q - np.floor(q) - 0.5) * cell
ly = r[m] - (R_TRACK + R_BAND) / 2
gx = np.array([-0.05, 0.0, 0.05], f32)
gy = np.array([-0.045, 0.0, 0.045], f32)
dist = np.full(lx.shape, 1.0, f32)
for s in range(4):
    a = rng.integers(0, 9, GLYPHS)
    b = (a + rng.integers(1, 9, GLYPHS)) % 9
    if s == 0:                                            # every rune has an upright stem
        a = rng.integers(0, 3, GLYPHS)
        b = a + 6
    dist = np.minimum(dist, segment_distance(lx, ly, gx[a % 3][g], gy[a // 3][g], gx[b % 3][g], gy[b // 3][g]))
runes = 1 - smooth(0.004, 0.008, dist)
rails = 1 - smooth(0.002, 0.005, np.abs(np.abs(ly) - 0.066))
engraved_rim[m] = np.maximum(runes, rails)

engraved_sigil = np.zeros((N, N), f32)
m = is_kind[MEDALLION]
px, pz, pr = X[m], Z[m], r[m]
dist = np.minimum(np.minimum(np.abs(pr - 0.44), np.abs(pr - 0.40)), np.abs(pr - 0.15))
corner = np.arange(8) * TAU / 8 + TAU / 16
for i in range(8):
    j = (i + 3) % 8
    dist = np.minimum(dist, segment_distance(px, pz, 0.40 * np.cos(corner[i]), 0.40 * np.sin(corner[i]),
                                             0.40 * np.cos(corner[j]), 0.40 * np.sin(corner[j])))
engraved_sigil[m] = 1 - smooth(0.004, 0.008, dist)
engraved = np.maximum(engraved_rim, engraved_sigil)
height -= engraved * 0.006

# Moss creeps out of the joints and sits in patches on the rougher stones.
moss_here = np.array([0, 1.0, 0.35, 0.25, 1.0, 0, 0.1], f32)[kind]
moss = smooth(0.3, 1.2, low) * (1 - smooth(0.0, 0.07, edge)) + 0.8 * smooth(1.0, 1.8, low + 0.5 * mid)
moss = np.clip(moss * moss_here * smooth(-1.5, 0.5, fine + mid), 0, 1)
height += moss * 0.002 * (0.5 + 0.25 * fine)

# Colour.
base = np.zeros((N, N, 3), f32)
slate_blue, slate_violet = np.array([0.30, 0.33, 0.42], f32), np.array([0.39, 0.32, 0.46], f32)
base[is_kind[FIELD]] = (slate_blue + (slate_violet - slate_blue) * mix_hue[is_kind[FIELD]][:, None])
base[is_kind[TRACK]] = (0.44, 0.41, 0.45)
base[is_kind[INLAY]] = (0.62, 0.60, 0.66)
base[is_kind[CURB]] = (0.26, 0.25, 0.31)
base[is_kind[BAND]] = (0.12, 0.12, 0.16)
base[is_kind[MEDALLION]] = (0.36, 0.33, 0.44)
shade = (1 + 0.09 * tone) * (1 + 0.07 * mid + 0.04 * fine)
shade *= 1 + 0.06 * np.exp(-((edge - GAP - BEVEL) / 0.008) ** 2)      # worn, paler edges
shade *= (1 - 0.55 * crack) * (1 - 0.8 * engraved)
base *= shade[..., None]
vein = np.exp(-(fbm(20, 5, 0.6) / 0.05) ** 2) * (0.55 * is_kind[INLAY] + 0.3 * is_kind[MEDALLION])
base += (np.array([0.40, 0.34, 0.50], f32) - base) * vein[..., None]
dirt = np.array([0.09, 0.08, 0.08], f32)
base = dirt + (base - dirt) * smooth(GAP * 0.5, GAP + BEVEL * 0.6, edge)[..., None]
moss_colour = np.array([0.16, 0.22, 0.10], f32) + np.array([0.12, 0.11, 0.04], f32) * smooth(-1, 1, fine)[..., None]
base += (moss_colour - base) * (moss * 0.85)[..., None]

roughness = np.array([1, 0.82, 0.68, 0.38, 0.9, 0.25, 0.35], f32)[kind] + tone * 0.03 + fine * 0.04
roughness += (0.95 - roughness) * np.maximum(1 - top, crack)
roughness += (0.97 - roughness) * moss
occlusion = 1 - 0.7 * np.clip((ndi.gaussian_filter(height, 5 * N / 4096) - height) / 0.006, 0, 1)

emission = (engraved_rim[..., None] * np.array([0.012, 0.66, 0.96], f32)
            + engraved_sigil[..., None] * np.array([0.45, 0.20, 1.0], f32))


def normal_map(h, px, strength, wrap=False):
    if wrap:
        dz = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * px)
        dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * px)
    else:
        dz, dx = np.gradient(h, px)
    n = np.stack([-dx * strength, dz * strength, np.ones_like(h)], -1)   # green = up the image
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def save(name, a, quality=92):
    a = (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(a).save(f"{OUT}/{name}", quality=quality, subsampling=0)


save("ground_albedo.jpg", base)
save("ground_normal.jpg", normal_map(height, PX, 1.3), 95)
save("ground_orm.jpg", np.stack([occlusion, roughness, np.zeros_like(roughness)], -1))
save("ground_emission.jpg", emission, 90)

# A small tiling grain, laid over the big picture so the stone stays sharp up close.
D = 1024
fx, fy = np.meshgrid(np.fft.fftfreq(D), np.fft.fftfreq(D))
k = np.hypot(fx, fy)
k[0, 0] = 1
grain = np.fft.ifft2((rng.standard_normal((D, D)) + 1j * rng.standard_normal((D, D))) / k ** 1.3).real
grain = (grain / grain.std()).astype(f32)
save("detail_albedo.jpg", np.repeat(np.clip(0.86 + 0.07 * grain, 0.6, 1)[..., None], 3, -1))
save("detail_normal.jpg", normal_map(grain * 0.0007, 0.6 / D, 1.0, wrap=True), 95)
Image.new("L", (4, 4), 90).save(f"{OUT}/detail_mask.png")
print("ground written at", N)
