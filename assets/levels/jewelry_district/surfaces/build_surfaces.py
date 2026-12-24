"""Paint the tiling city surfaces. Usage: python build_surfaces.py [output folder]

Every file is a multiplier over a material's flat colour, so the palette stays in
the level models. Needs only numpy.
"""
import struct
import sys
import zlib
from pathlib import Path

import numpy as np

SIZE = 1024
AXIS = (np.arange(SIZE) + 0.5) / SIZE
U, V = np.meshgrid(AXIS, AXIS)


def save(folder, name, image):
    if image.ndim == 2:
        image = np.repeat(image[..., None], 3, axis=2)
    pixels = (np.clip(image, 0, 1) * 255 + 0.5).astype(np.uint8)
    rows = b"".join(b"\0" + row.tobytes() for row in pixels)

    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body))

    header = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0)
    data = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b"")
    (Path(folder) / f"{name}.png").write_bytes(data)


def noise(rng, cells, octaves=1, stretch=(1, 1), u=U, v=V):
    """Tiling value noise around zero, about -1..1."""
    total, weight, amplitude = 0.0, 0.0, 1.0
    for octave in range(octaves):
        nx, ny = cells * stretch[0] * 2**octave, cells * stretch[1] * 2**octave
        grid = rng.uniform(-1, 1, (ny, nx))
        x, y = u * nx, v * ny
        ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
        fx, fy = x - ix, y - iy
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        x0, x1, y0, y1 = ix % nx, (ix + 1) % nx, iy % ny, (iy + 1) % ny
        total = total + amplitude * (
            (grid[y0, x0] * (1 - fx) + grid[y0, x1] * fx) * (1 - fy)
            + (grid[y1, x0] * (1 - fx) + grid[y1, x1] * fx) * fy)
        weight += amplitude
        amplitude *= 0.5
    return total / weight


def step(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def cells(rng, count):
    """Tiling Voronoi: distance to the nearest point and a random value per cell."""
    points = rng.uniform(0.1, 0.9, (count, count, 2))
    values = rng.uniform(0, 1, (count, count))
    x, y = U * count, V * count
    ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
    nearest, value = np.full(U.shape, 9.0), np.zeros(U.shape)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            cx, cy = (ix + dx) % count, (iy + dy) % count
            distance = np.hypot(ix + dx + points[cy, cx, 0] - x, iy + dy + points[cy, cx, 1] - y)
            closer = distance < nearest
            nearest = np.where(closer, distance, nearest)
            value = np.where(closer, values[cy, cx], value)
    return nearest, value


def crack(rng, start, heading, length, width):
    """Mask of one jagged line that wraps around the tile. Units are tiles."""
    mask, point = np.zeros(U.shape), np.array(start, float)
    pieces = max(3, int(length / 0.035))
    for index in range(pieces):
        heading += rng.normal(0, 0.42)
        end = point + 0.035 * np.array([np.cos(heading), np.sin(heading)])
        middle, along = (point + end) / 2, end - point
        x = (U - middle[0] + 0.5) % 1 - 0.5
        y = (V - middle[1] + 0.5) % 1 - 0.5
        t = np.clip((x * along[0] + y * along[1]) / along.dot(along), -0.5, 0.5)
        distance = np.hypot(x - t * along[0], y - t * along[1])
        thick = width * (1 - 0.75 * index / pieces)
        mask = np.maximum(mask, 1 - step(thick * 0.6, thick * 1.5, distance))
        point = end
    return mask


def asphalt(rng):
    image = 0.90 + 0.05 * noise(rng, 4, 3)
    near, value = cells(rng, 120)
    stones = 1 - step(0.20, 0.34, near)
    image += stones * np.where(value > 0.90, 0.07, np.where(value < 0.12, -0.06, 0))
    wobble = 0.004 * noise(rng, 24)
    for x, y, w, h, tone in ((0.24, 0.30, 0.085, 0.05, 0.075),):
        edge = np.maximum(np.abs(U - x) - w, np.abs(V - y) - h) + wobble
        image -= tone * (1 - step(-0.002, 0.002, edge))
        image -= 0.08 * (1 - step(0.0015, 0.0035, np.abs(edge)))
    for start, heading, length in (((0.5, 0.08), 0.5, 0.55), ((0.62, 0.17), 1.9, 0.25), ((0.1, 0.62), -0.3, 0.45)):
        image -= 0.20 * crack(rng, start, heading, length, 0.0016)
    return image


def paving(rng):
    # Four square slabs across, so a 5.4 m tile lands on the seams modelled into the sidewalks.
    count = 4
    x, y = U * count, V * count
    tone = rng.uniform(-0.045, 0.03, (count, count))[y.astype(int), x.astype(int)]
    edge = np.minimum(np.minimum(x % 1, 1 - x % 1), np.minimum(y % 1, 1 - y % 1))
    edge = edge + 0.006 * noise(rng, 40)
    image = 0.94 + tone + 0.035 * noise(rng, 5, 3)
    near, value = cells(rng, 70)
    image -= 0.08 * (1 - step(0.16, 0.30, near)) * (value > 0.88)
    image += 0.045 * (1 - step(0.012, 0.045, edge))
    image -= 0.30 * (1 - step(0.006, 0.013, edge))
    image -= 0.22 * crack(rng, (0.27, 0.02), 1.2, 0.26, 0.0018)
    image -= 0.18 * crack(rng, (0.98, 0.70), 2.7, 0.22, 0.0016)
    return image


def brick(rng):
    columns, rows = 8, 24
    y = V * rows
    row = y.astype(int)
    x = U * columns + 0.5 * (row % 2)
    column = np.floor(x).astype(int) % columns
    # Distances in metres on a 3.2 m tile: bricks are a chunky 40 x 13 cm.
    side = np.minimum(x % 1, 1 - x % 1) * 0.4
    top, bottom = (y % 1) * 0.1333, (1 - y % 1) * 0.1333
    ragged = 0.0025 * noise(rng, 60)
    edge = np.minimum(np.minimum(side, top), bottom) + ragged
    tone = rng.uniform(-0.07, 0.05, (rows, columns))
    burnt = rng.uniform(0, 1, (rows, columns)) > 0.93
    tone = np.where(burnt, -0.17, tone)[row, column]
    face = 0.86 + tone + 0.03 * noise(rng, 12, 3, (1, 2))
    face += 0.05 * (1 - step(0.010, 0.020, top + ragged)) - 0.08 * (1 - step(0.008, 0.020, bottom + ragged))
    mortar = 0.97 + 0.025 * noise(rng, 30)
    inside = step(0.0045, 0.0085, edge)
    return mortar * (1 - inside) + face * inside


def plaster(rng):
    image = 0.945 + 0.035 * noise(rng, 3, 3) + 0.018 * noise(rng, 10, 2, (3, 1))
    worn = step(0.30, 0.38, noise(rng, 5, 3))
    image += 0.035 * worn
    streaks = np.clip(noise(rng, 6, 2, (6, 1)) - 0.25, 0, 1)
    image -= 0.07 * streaks
    for start, heading, length in (((0.15, 0.2), 1.3, 0.35), ((0.7, 0.55), 1.9, 0.4)):
        image -= 0.13 * crack(rng, start, heading, length, 0.0014)
    return image


def grime(rng):
    return 0.5 + 0.5 * noise(rng, 4, 4)


if __name__ == "__main__":
    target = sys.argv[1] if len(sys.argv) > 1 else Path(__file__).parent
    for seed, painter in enumerate((asphalt, paving, brick, plaster, grime), start=41):
        save(target, painter.__name__, painter(np.random.default_rng(seed)))
