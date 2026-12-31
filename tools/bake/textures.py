"""Bakes small tiling surface textures (256 px). Albedo RGB + roughness in A, and a normal map.

Albedo is near-neutral: the game multiplies it by a colour stored on each vertex.
Run: python3 tools/bake/textures.py assets/textures
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

N = 256
Y, X = np.mgrid[0:N, 0:N] / N


def noise(seed, beta=1.6, lo=1, hi=90):
    r = np.random.default_rng(seed)
    f = np.hypot(np.fft.fftfreq(N)[:, None], np.fft.fftfreq(N)[None]) * N
    s = np.fft.fft2(r.normal(size=(N, N))) * np.where((f >= lo) & (f <= hi), 1 / np.maximum(f, 1) ** beta, 0)
    a = np.real(np.fft.ifft2(s))
    return a / a.std()


def grid(nx, ny, w, shift=False):
    y = Y * ny
    x = X * nx + (np.floor(y) % 2 * .5 if shift else 0)
    d = np.minimum(np.minimum(x % 1, 1 - x % 1) / nx, np.minimum(y % 1, 1 - y % 1) / ny) * N
    cell = (np.floor(x) % nx * 31 + np.floor(y) * 17).astype(int)
    return np.clip(1 - d / w, 0, 1), cell


def per_cell(cell, seed, amount):
    return np.random.default_rng(seed).normal(0, amount, 4096)[cell % 4096]


def cracks(seed, width=.05):
    return np.clip(1 - np.abs(noise(seed, 1.9, 1, 40)) / width, 0, 1) * (noise(seed + 1, 2, 1, 4) > .5)


def asphalt():
    n = noise(1, .3, 30, 120)
    a = .52 + .07 * n + .035 * noise(2, 2)
    c = cracks(3)
    return a - .22 * c, n * .5 - c * 2, .86 - .05 * noise(4, 2)

def concrete():
    g, cell = grid(2, 2, 2.2)
    a = .74 + .035 * noise(5, 2) + .03 * noise(6, .4, 30) + per_cell(cell, 7, .025)
    c = cracks(8, .04)
    stain = np.clip(noise(9, 2.4, 1, 8) - .7, 0, 2) * .07
    return a - .25 * g - .2 * c - stain, -g * 3 - c * 1.5 + noise(6, .4, 30) * .2, .85 + 0 * a

def plaster():
    n = noise(10, .9, 6, 100)
    stain = np.clip(noise(11, 2.2, 1, 10) - .6, 0, 2)
    return .84 + .025 * n - .07 * stain, n * .7, .9 + 0 * n

def tile():
    g, cell = grid(4, 4, 1.8)
    dirt = np.clip(noise(12, 2.2, 1, 12), 0, 3) * .035
    return .80 + per_cell(cell, 13, .03) - .34 * g - dirt, -g * 3, .28 + .5 * g + dirt * 3

def wood():
    g, cell = grid(2, 6, 1.2, True)
    grain = noise(14, 1.0, 2, 100)
    y = (Y * N + 3 * noise(15, 2.2, 1, 6) + per_cell(cell, 16, 40)) % N
    s = map_coordinates(gaussian_filter(np.random.default_rng(17).normal(size=(N, N)), (0.8, 26), mode="wrap") * 11, [y, X * N], order=1, mode="grid-wrap")
    return .62 + .09 * s + per_cell(cell, 18, .055) - .3 * g + .01 * grain, s * .5 - g * 2.5, .55 - .05 * s

def carpet():
    n = noise(19, .1, 40, 128)
    p = np.sin(X * np.pi * 16) * np.sin(Y * np.pi * 16)
    return .62 + .09 * n + .06 * (np.abs(p) > .55) - .05 * np.clip(noise(20, 2.4, 1, 6), 0, 3), n * .8, .97 + 0 * n

def grass():
    n = noise(21, .2, 25, 128)
    return .55 + .13 * n + .07 * noise(22, 1.8, 1, 20), n * 1.3, .95 + 0 * n

def sand():
    n = noise(23, .3, 30, 128)
    dune = noise(24, 1.6, 3, 18)
    r = np.random.default_rng(241); feet = np.zeros((N, N))  # everybody who came through since the tractor
    for _ in range(150):
        x, y, a = r.random() * N, r.random() * N, r.random() * np.pi; dx, dy = (X * N - x + N / 2) % N - N / 2, (Y * N - y + N / 2) % N - N / 2
        u, v = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a); q = np.sqrt((u / 7.5) ** 2 + (v / 3.6) ** 2); feet += -1.0 * np.clip(1.2 - q, 0, 1) + .55 * np.exp(-((q - 1.45) / .28) ** 2)
    shell = (noise(242, .05, 60, 128) > 3.1) * 1.0
    return .80 + .04 * n + .018 * dune + .035 * feet + .14 * shell, dune * 1.2 + n * .3 + feet * 2.4, .95 + 0 * n

def brick():
    g, cell = grid(6, 16, 1.5, True)
    n = noise(25, .8, 10); soot = noise(251, 1.8, 1, 8); bloom = np.clip(noise(252, 1.6, 2, 14) - 1.2, 0, 1)
    face = .60 + per_cell(cell, 26, .045) + .025 * n
    return face * (1 - g) + .74 * g * (1 - .12 * np.clip(soot, 0, 1)) + .02 * soot + .10 * bloom, -g * 3 + n * .3 + per_cell(cell, 253, .5), .9 + 0 * n

def metal():
    n = gaussian_filter(np.random.default_rng(27).normal(size=(N, N)), (18, .5), mode="wrap") * 7
    rust = np.clip(noise(28, 2, 2, 30) - 1.5, 0, 1)
    return .72 + .03 * n - .3 * rust, n * .15 - rust, .42 + .4 * rust

def ceiling():
    g, _ = grid(2, 2, 2.6)
    holes = (noise(29, .1, 50, 128) > 1.6) * 1.0
    stain = np.clip(noise(30, 2.3, 1, 6) - 1.1, 0, 2)
    return .84 - .16 * holes - .12 * stain - .2 * g * (g < .5) + .04 * g, g * 2 - holes, .95 + 0 * g

def terrazzo():
    a = np.full((N, N), .78)
    r = np.random.default_rng(31)
    for i in range(420):
        x, y, s, t = r.random(), r.random(), r.uniform(.004, .012), r.uniform(0, 3)
        dx, dy = (X - x + .5) % 1 - .5, (Y - y + .5) % 1 - .5
        a[(np.abs(dx * np.cos(t) + dy * np.sin(t)) < s) & (np.abs(dy * np.cos(t) - dx * np.sin(t)) < s * .6)] = r.choice([.45, .60, .95, .35])
    g, _ = grid(1, 1, 1.5)
    return a - .2 * g + .015 * noise(32), -g, .22 + .03 * np.abs(noise(33, 2))

def siding():
    y = Y * 16 % 1
    e = np.clip(1 - np.minimum(y, 1 - y) * 16 / 2, 0, 1)
    return .82 - .28 * e + .02 * noise(34, 1.5) - .05 * np.clip(noise(35, 2.2, 1, 9), 0, 3), y * 2 - e * 3, .7 + 0 * y

def bark():
    y = Y * 14 % 1
    n = noise(36, .6, 10)
    return .60 - .2 * (y < .16) + .05 * n, y * 2 + n * .4, .95 + 0 * y

def fabric():
    n = np.sin(X * N * np.pi / 2) * np.sin(Y * N * np.pi / 2)
    w = noise(37, 1.6, 2, 30)
    return .80 + .05 * n + .035 * w, n * .6 + w * .5, .95 + 0 * n

def goods():
    """Shelf stock: rows of generic cans, boxes and bottles, coloured. Tiles sideways."""
    r = np.random.default_rng(38)
    img = np.zeros((N, N, 3)) + .06
    for row in range(4):
        y1 = (row + 1) * 64
        x = 0
        while x < N:
            kind = r.integers(3); w = int(r.choice([12, 16, 20, 26])); n = int(r.integers(2, 5))
            col = np.array([[.72, .14, .10], [.12, .30, .60], [.86, .70, .18], [.16, .46, .26], [.84, .80, .72], [.50, .22, .12], [.80, .42, .55], [.10, .45, .50]][r.integers(8)])
            h = int(r.integers(30, 56))
            for i in range(n):
                if x + w > N: break
                u = np.linspace(-1, 1, w - 1)
                shade = (1 - .55 * u ** 2) if kind != 1 else np.where(np.abs(u) > .85, .7, 1)
                b = np.repeat((col * .95)[None, None], h, 0) * shade[None, :, None]
                b[int(h * .30):int(h * .62)] = (np.array([.92, .89, .80]) if col.mean() < .6 else col * .35) * shade[None, :, None]
                b[int(h * .42):int(h * .50), 2:-2] = col * .5
                if kind == 2: b[:int(h * .28), :int(w * .3)] = .06; b[:int(h * .28), int(w * .66):] = .06
                img[y1 - h - 2:y1 - 2, x:x + w - 1] = b
                x += w
            x += 1
            if x > N - 13: break
    return img * (1 + .06 * noise(39, .8)[..., None]), noise(40) * .0, .5 + 0 * X

def window():
    """Dark glass with blinds and frame; the shader lights the glass from behind."""
    a = np.full((N, N, 3), .10)
    b = Y * 20 % 1
    a += np.where((Y < .55), .30 * np.clip(b * 1.5, .3, 1), .02)[..., None]
    f = np.maximum(np.maximum(np.abs(X - .5) > .465, np.abs(Y - .5) > .47), np.maximum(np.abs(X - .5) < .012, np.abs(Y - .55) < .012))
    a[f] = .85
    return a, f * 3.0, np.where(f, .6, .12)

def label():
    n = noise(41, 1.5)
    return .95 + .015 * n, n * .1, .7 + 0 * n

def rooftile():
    """Barrel tile: half-round ridges running down the slope, overlapping in courses."""
    x = X * 8 % 1; y = (Y * 6 + (np.floor(X * 8) % 2) * .15) % 1
    h = np.sqrt(np.clip(1 - (x * 2 - 1) ** 2, 0, 1))
    cell = (np.floor(X * 8) * 31 + np.floor(Y * 6) * 17).astype(int)
    return .55 + .28 * h - .22 * (y < .10) + per_cell(cell, 60, .06) - .08 * np.clip(noise(61, 2, 1, 12), 0, 2), h * 5 - 3 * (y < .1), .85 + 0 * h

def shingle():
    g, cell = grid(6, 12, 1.4, True)
    n = noise(62, .3, 30, 120)
    return .60 + per_cell(cell, 63, .07) + .04 * n - .3 * g, -g * 2 + n * .4, .95 + 0 * n

def block():
    """Painted concrete block."""
    g, cell = grid(3, 6, 2.0, True)
    n = noise(64, .6, 15, 120)
    return .83 + per_cell(cell, 65, .012) + .02 * n - .13 * g - .05 * np.clip(noise(66, 2.2, 1, 8) - .4, 0, 2), -g * 2.4 + n * .5, .9 + 0 * n

def wallpaper():
    a = np.full((N, N), .84)
    for ox, oy in ((.25, .25), (.75, .75)):
        dx, dy = (X - ox + .5) % 1 - .5, (Y - oy + .5) % 1 - .5
        r, t = np.hypot(dx, dy), np.arctan2(dy, dx)
        a = np.where(r < .085 + .035 * np.cos(5 * t), .70, a); a = np.where(r < .03, .95, a)
        for q in (-1, 1): a = np.where((np.abs(dx - q * .10 - .06 * np.sin(dy * 9)) < .012) & (np.abs(dy) < .24), .74, a)
        a = np.where((np.hypot((np.abs(dx) - .14) * 1.7, (np.abs(dy) - .13)) < .035), .73, a)
    return a + .012 * noise(67, 1.5) - .05 * np.clip(noise(68, 2.3, 1, 7) - .8, 0, 2), 0 * a, .92 + 0 * a

def stripes():
    x = X * 8 % 1
    return .86 - .10 * (x < .5) - .10 * (np.abs(x - .5) < .04) + .01 * noise(69, 1.5), 0 * x, .92 + 0 * x

def lino():
    g, cell = grid(4, 4, .8)
    odd = ((np.floor(X * 4) + np.floor(Y * 4)) % 2)
    n = noise(70, 1.2, 4, 80)
    wear = np.clip(noise(71, 2.2, 1, 6), 0, 2) * .05
    return .80 - .17 * odd + .025 * n - .12 * g - wear, -g, .45 + wear * 3

def plank():
    x = X * 8 % 1
    e = np.clip(1 - np.minimum(x, 1 - x) * 32 / 2.2, 0, 1)
    cell = np.floor(X * 8).astype(int)
    s = gaussian_filter(np.random.default_rng(72).normal(size=(N, N)), (30, .8), mode="wrap") * 12
    return .66 + .07 * s + per_cell(cell, 73, .06) - .38 * e, s * .3 - e * 3, .5 + 0 * x


def foliage(path):
    """Four sprays of leaves on a clear ground. Drawn at four times the size, then brought down, so edges stay leaf-shaped."""
    from PIL import ImageDraw
    r = np.random.default_rng(12); big = Image.new("RGBA", (2048, 2048), (70, 78, 60, 0)); d = ImageDraw.Draw(big)
    for q in range(4):
        cx, cy = 512 + 1024 * (q % 2), 512 + 1024 * (q // 2); leaves = []
        for k in range(150):
            a = r.random() * 2 * np.pi; m = r.random() ** .62 * 395; leaves.append((cx + np.cos(a) * m, cy + np.sin(a) * m * (.8 + .2 * (q % 2)), a + r.normal() * .8, m))
        for x, y, a, m in leaves:
            l = r.uniform(62, 104) * (1.0 - m / 1400); w = l * r.uniform(.24, .36); g = r.uniform(.42, 1.0); u = np.array([np.cos(a), np.sin(a)]); v = np.array([-u[1], u[0]])
            side = [(t, np.sin(np.pi * t ** .8) * w) for t in np.linspace(0, 1, 9)]
            pts = [tuple(np.array([x, y]) + u * (t - .5) * 2 * l + v * h) for t, h in side] + [tuple(np.array([x, y]) + u * (t - .5) * 2 * l - v * h) for t, h in side[::-1]]
            c = (np.array([.80, .92, .66]) * g * 255).astype(int); d.polygon(pts, fill=(*c, 255))
            half = pts[:9] + [tuple(np.array([x, y]) + u * l), tuple(np.array([x, y]) - u * l)]; d.polygon(half, fill=(*(c * .84).astype(int), 255)); d.line([tuple(np.array([x, y]) - u * l), tuple(np.array([x, y]) + u * l * .9)], fill=(*np.minimum(c * 1.18, 255).astype(int), 255), width=4)
    a = np.asarray(big).astype(float); al = a[..., 3:] / 255; rgb = gaussian_filter(a[..., :3] * al, (6, 6, 0)) / np.maximum(gaussian_filter(al, (6, 6, 0)), 1e-3); a[..., :3] = np.where(al > .5, a[..., :3], np.where(gaussian_filter(al, (6, 6, 0)) > .01, rgb, a[..., :3]))
    Image.fromarray(np.clip(a, 0, 255).astype("u1"), "RGBA").resize((512, 512), Image.BOX).save(path)


if __name__ == "__main__":
    out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
    for fn in (asphalt, concrete, plaster, tile, wood, carpet, grass, sand, brick, metal, ceiling, terrazzo, siding, bark, fabric, goods, window, label, rooftile, shingle, block, wallpaper, stripes, lino, plank):
        a, h, r = fn()
        if a.ndim == 2: a = np.repeat(a[..., None], 3, 2)
        img = np.clip(np.dstack([a, np.broadcast_to(r, (N, N))]), 0, 1)
        img[..., 3] = np.maximum(img[..., 3], .02)
        Image.fromarray((img * 255).astype("u1"), "RGBA").save(out / f"{fn.__name__}.png")
        h = gaussian_filter(np.broadcast_to(h, (N, N)).astype(float), .7, mode="wrap")
        dx, dy = (np.roll(h, 1, 1) - np.roll(h, -1, 1)) * .35, (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * .35
        n = np.dstack([dx, -dy, np.ones((N, N))]); n /= np.linalg.norm(n, axis=2, keepdims=True)
        Image.fromarray(((n * .5 + .5) * 255).astype("u1")).save(out / f"{fn.__name__}_n.png")
    n = np.dstack([noise(50, 1.5, 1, 60), noise(51, 1.0, 4, 100), noise(52, .2, 20, 128)]) * .17 + .5
    Image.fromarray((np.clip(n, 0, 1) * 255).astype("u1")).save(out / "noise.png")
    foliage(out / "foliage.png")
    print("textures ok")
