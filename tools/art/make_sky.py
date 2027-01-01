"""Paints the sky panorama: the arena floats above a sea of clouds, with cloud towers, floating
islands and two moons along the horizon, which is the part of the sky the game camera sees.

    python tools/art/make_sky.py [width] [file]

Needs numpy and Pillow. Uses every CPU core. The sun sits where the scene's DirectionalLight3D shines from.
"""
import sys

import numpy as np
from PIL import Image

W = int(sys.argv[1]) if len(sys.argv) > 1 else 8192
OUT = sys.argv[2] if len(sys.argv) > 2 else "assets/sky/skybox.jpg"
H = W // 2
f32 = np.float32
rng = np.random.default_rng(5)
T2 = rng.random((256, 256)).astype(f32)
T3 = rng.random((64, 64, 64)).astype(f32)
SUN = np.array([0.32139, 0.76604, 0.55667])
SUN_AZIMUTH = np.arctan2(SUN[0], -SUN[2])

ZENITH = np.array([0.05, 0.30, 0.62], f32)
MID = np.array([0.12, 0.66, 0.84], f32)
HORIZON = np.array([0.78, 0.95, 0.96], f32)
WARM = np.array([1.0, 0.93, 0.80], f32)

# longitude, height, half width, depth (all degrees), haze, waterfall position or None
ISLANDS = [(150, 6.5, 7, 9, 0.42, 0.35), (209, 9, 4.5, 6, 0.6, None), (95, 5, 9, 11, 0.32, -0.4),
           (35, 8, 5, 7, 0.55, None), (-42, 6, 8, 10, 0.4, 0.1), (-100, 10, 4, 5, 0.65, None),
           (-128, 4.5, 6, 8, 0.5, -0.2), (-10, 12, 3, 4, 0.7, None)]
# longitude, height, radius (degrees), colour, strength, ringed
MOONS = [(168, 14, 6.5, (0.93, 0.96, 1.0), 0.8, False), (197, 16.5, 2.0, (0.86, 0.80, 1.0), 0.9, True)]


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t[..., None]


def noise2(x, y):
    xi, yi = np.floor(x).astype(np.int32), np.floor(y).astype(np.int32)
    u, v = x - xi, y - yi
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    x0, x1, y0, y1 = xi & 255, (xi + 1) & 255, yi & 255, (yi + 1) & 255
    a, b, c, d = T2[y0, x0], T2[y0, x1], T2[y1, x0], T2[y1, x1]
    return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v


def noise3(x, y, z):
    xi, yi, zi = (np.floor(a).astype(np.int32) for a in (x, y, z))
    u, v, w = x - xi, y - yi, z - zi
    u, v, w = u * u * (3 - 2 * u), v * v * (3 - 2 * v), w * w * (3 - 2 * w)
    x0, x1, y0, y1, z0, z1 = xi & 63, (xi + 1) & 63, yi & 63, (yi + 1) & 63, zi & 63, (zi + 1) & 63

    def plane(zz):
        a, b, c, d = T3[zz, y0, x0], T3[zz, y0, x1], T3[zz, y1, x0], T3[zz, y1, x1]
        return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v
    near = plane(z0)
    return near + (plane(z1) - near) * w


def fbm(fn, coords, octaves):
    total, amp, norm = 0.0, 0.5, 0.0
    coords = [np.asarray(c, f32) for c in coords]
    for i in range(octaves):
        total = total + amp * fn(*coords)
        norm += amp
        amp *= 0.5
        coords = [c * 2.03 + 7.1 * (k + 1) for k, c in enumerate(coords)]
    return total / norm


def wrap_degrees(a):
    return (a + 180) % 360 - 180


lon = ((np.arange(W, dtype=f32) + 0.5) / W - 0.5) * 2 * np.pi
lon_deg = np.degrees(lon)[None, :]
cx, sx = np.cos(lon)[None, :], np.sin(lon)[None, :]
toward_sun = 0.5 + 0.5 * np.cos(lon - SUN_AZIMUTH)[None, :]
tower_top = 1.5 + 15.0 * smooth(0.42, 0.70, fbm(noise3, (cx * 2.2 + 9, sx * 2.2 + 9, cx * 0 + 0.3), 4))

STRIP = 128


def paint_strip(row):
    """Rows `row` to `row + STRIP` of the picture, as bytes."""
    lat = (0.5 - (np.arange(row, min(row + STRIP, H), dtype=f32) + 0.5) / H) * np.pi
    lat = lat[:, None]
    elev = np.degrees(lat)
    dy = np.sin(lat) + 0 * lon[None, :]
    flat = np.cos(lat)
    dx, dz = flat * sx, -flat * cx

    # Clear sky and sun.
    up = np.clip(dy, 0, 1)
    horizon = mix(HORIZON, WARM, toward_sun ** 3 * 0.6 + 0 * dy)
    sky = mix(horizon, MID + 0 * horizon, smooth(0.0, 0.22, up))
    sky = mix(sky, ZENITH + 0 * sky, smooth(0.18, 0.85, up))
    angle = np.degrees(np.arccos(np.clip(dx * SUN[0] + dy * SUN[1] + dz * SUN[2], -1, 1)))
    sky = sky + (np.exp(-angle / 6)[..., None] * 0.55 + np.exp(-angle / 25)[..., None] * 0.18) * WARM
    sky = mix(sky, np.ones(3, f32) + 0 * sky, smooth(1.5, 1.1, angle))
    clear = sky.copy()

    # Moons, pale in the daylight.
    if elev.max() > 4 and elev.min() < 30:
        for m_lon, m_lat, radius, colour, strength, ringed in MOONS:
            x = wrap_degrees(lon_deg - m_lon) * np.cos(np.radians(m_lat)) / radius
            y = (elev - m_lat) / radius
            rr = x * x + y * y
            disc = smooth(1.0, 0.96, np.sqrt(rr))
            bulge = np.sqrt(np.clip(1 - rr, 0, 1))
            lit = smooth(-0.15, 0.35, -0.62 * x + 0.48 * y + 0.62 * bulge)
            seas = 0.72 + 0.28 * smooth(0.35, 0.6, fbm(noise2, (x * 2.2 + m_lon, y * 2.2 + 3), 5))
            sky = mix(sky, np.array(colour, f32) * seas[..., None], disc * strength * (0.1 + 0.9 * lit))
            if ringed:
                xr, yr = x * 0.94 - y * 0.34, x * 0.34 + y * 0.94
                ring = np.sqrt((xr / 2.3) ** 2 + (yr / 0.5) ** 2)
                band = smooth(0.78, 0.84, ring) * smooth(1.0, 0.95, ring) * (1 - disc * (yr > 0))
                sky = mix(sky, np.array(colour, f32) + 0 * sky, band * 0.55)

    # High clouds on a flat layer, so they crowd together toward the horizon.
    if elev.max() > 0:
        px, pz = dx / np.maximum(dy, 0.015) * 0.9, dz / np.maximum(dy, 0.015) * 0.9
        density = fbm(noise2, (px * 1.1 + 40, pz * 1.1 + 40), 6)
        ahead = fbm(noise2, (px * 1.1 + 40 + SUN[0] * 0.3, pz * 1.1 + 40 + SUN[2] * 0.3), 4)
        cover = smooth(0.50, 0.70, density) * smooth(0.012, 0.11, dy) * 0.9
        light = np.clip(0.55 + (density - ahead) * 5, 0, 1)
        sky = mix(sky, mix(np.array([0.55, 0.63, 0.82], f32), np.array([1.0, 0.99, 0.95], f32), light), cover)

    # Cloud towers standing on the horizon.
    if elev.max() > -4 and elev.min() < 20:
        puff = fbm(noise3, (cx * 14 + 0 * dy, sx * 14 + 0 * dy, elev * 0.35 + 0 * dx), 5)
        density = (tower_top - elev) / 5 + (puff - 0.5) * 1.7
        cover = smooth(0.0, 0.45, density) * (elev > -4)
        light = smooth(-0.1, 0.9, (puff - 0.5) * 2.2 + elev / tower_top * 0.7 + toward_sun * 0.5 - 0.35)
        cloud = mix(np.array([0.55, 0.64, 0.86], f32), np.array([1.0, 0.98, 0.94], f32), light)
        cloud = mix(cloud, clear, 0.18 + 0.25 * smooth(8, 0, elev + 0 * dx))
        sky = mix(sky, cloud, cover)

    # The sea of clouds below.
    if elev.min() < 0:
        down = np.maximum(-dy, 0.004)
        px, pz = dx / down, dz / down
        hills = fbm(noise2, (px * 0.8 + 20, pz * 0.8 + 20), 6)
        hills = 1 - np.abs(2 * hills - 1) * 0.9 + 0.25 * fbm(noise2, (px * 3 + 5, pz * 3 + 5), 3)
        ahead = fbm(noise2, (px * 0.8 + 20 + SUN[0] * 0.35, pz * 0.8 + 20 + SUN[2] * 0.35), 4)
        ahead = 1 - np.abs(2 * ahead - 1) * 0.9
        light = np.clip(smooth(0.5, 1.1, hills) * 0.7 + (hills - ahead) * 1.7 + 0.05, 0, 1)
        sea = mix(np.array([0.30, 0.44, 0.76], f32), np.array([0.86, 0.91, 0.98], f32), light)
        sea = mix(sea, clear, 1 - np.exp(-0.10 / down))
        sky = mix(sky, sea, smooth(0.0, -0.012, dy))

    # Floating islands.
    if elev.max() > -14 and elev.min() < 18:
        for n, (i_lon, i_lat, half, depth, haze, fall) in enumerate(ISLANDS):
            u = wrap_degrees(lon_deg - i_lon) / half + 0 * dy
            if not (np.abs(u) < 1.05).any():
                continue
            s = 31.7 * n
            across = np.abs(u)
            top = i_lat + 1.3 * (fbm(noise2, (u * 3 + s, 0 * u + s), 3) - 0.5) - 1.5 * across ** 6
            top = top + 0.5 * np.clip(fbm(noise2, (u * 40 + s, 0 * u + 2.5), 2) - 0.5, 0, 1) * (across < 0.85)
            under = depth * np.clip(1 - across ** 1.7, 0, 1) ** 0.8 * (0.75 + 0.5 * fbm(noise2, (u * 4 + s, 0 * u + 8), 3))
            bottom = i_lat - under + 0.9 * (fbm(noise2, (u * 18 + s, 0 * u + 4), 3) - 0.5)
            inside = smooth(0, 0.08, top - elev) * smooth(0, 0.08, elev - bottom) * (across < 1)
            rock = np.array([0.33, 0.32, 0.42], f32) * (0.75 + 0.5 * fbm(noise2, (u * 30 + s, elev * 0.7 + s), 4))[..., None]
            rock = rock * (0.6 + 0.4 * smooth(bottom, top, elev))[..., None]
            rock = mix(rock, np.array([0.36, 0.56, 0.30], f32) + 0 * rock, smooth(0.9, 0.2, top - elev))
            rock = rock * (0.8 + 0.4 * toward_sun[..., None])
            sky = mix(sky, mix(rock, clear, haze + 0 * u), inside)
            if fall is not None:
                water = smooth(0.05, 0.015, np.abs(u - fall)) * (elev < top) * np.exp(-np.clip(top - elev, 0, 99) / 5)
                sky = mix(sky, np.array([0.93, 0.98, 1.0], f32) + 0 * sky, water * 0.7)

    # The game adds a strong glow to anything bright, so only the sun is left bright
    # enough to catch it; clouds and moons are held just under.
    from_sun = np.degrees(np.arccos(np.clip(dx * SUN[0] + dy * SUN[1] + dz * SUN[2], -1, 1)))
    near_sun = (1.0 - smooth(4.0, 9.0, from_sun + 0 * dy))[..., None]
    sky = np.clip(sky, 0, 1)
    soft = np.where(sky > 0.58, 0.58 + (sky - 0.58) * 0.36, sky)
    sky = soft * (1.0 - near_sun) + sky * near_sun
    return (sky * 255 + 0.5).astype(np.uint8)


if __name__ == "__main__":
    from multiprocessing import Pool
    with Pool() as pool:                      # strips don't depend on each other
        strips = pool.map(paint_strip, range(0, H, STRIP))
    Image.fromarray(np.concatenate(strips)).save(OUT, quality=93, subsampling=0)
    print("sky written at", W)
