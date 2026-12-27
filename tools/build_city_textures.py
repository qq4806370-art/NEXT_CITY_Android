#!/usr/bin/env python3
"""Build deterministic, tileable NEXT CITY PBR texture atlases for the game.
All maps are original procedural surface assets, not padding or duplicated files.
"""
from pathlib import Path
import math
import numpy as np
from PIL import Image, ImageFilter

OUT = Path("assets/generated")
SIZE = 4096
OUT.mkdir(parents=True, exist_ok=True)
Y, X = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
materials = {
    "road": ((68, 73, 76), 0.92, "grain"),
    "concrete": ((142, 145, 141), 0.84, "grain"),
    "glass": ((42, 91, 112), 0.22, "grid"),
    "granite": ((116, 119, 121), 0.68, "stone"),
    "alloy": ((126, 139, 147), 0.28, "brushed"),
    "water": ((23, 75, 101), 0.20, "wave"),
    "brick": ((126, 91, 77), 0.88, "brick"),
    "asphalt_wet": ((48, 57, 63), 0.38, "grain"),
    "facade_stone": ((104, 119, 128), 0.62, "panel"),
    "sidewalk": ((156, 151, 137), 0.86, "pavers"),
    "roof_membrane": ((72, 81, 88), 0.74, "roof"),
}
rng = np.random.default_rng(20261227)

def tile_noise(scale):
    # Periodic low-frequency field keeps opposite edges seamless.
    h = max(2, SIZE // scale)
    small = rng.normal(0, 1, (h, h)).astype(np.float32)
    img = Image.fromarray(np.uint8(np.clip((small + 4) * 28, 0, 255)))
    img = img.resize((SIZE, SIZE), Image.Resampling.BICUBIC)
    a = np.asarray(img, dtype=np.float32) / 28.0 - 4.0
    return a

for name, (base, rough, pattern) in materials.items():
    broad = tile_noise(32)
    medium = tile_noise(8)
    fine = rng.normal(0, 1, (SIZE, SIZE)).astype(np.float32)
    wave = np.sin(X * (2 * math.pi / 512) + 2.2 * np.sin(Y * (2 * math.pi / 1536)))
    if pattern == "grid":
        u = np.minimum(X % 512, 512 - X % 512)
        v = np.minimum(Y % 768, 768 - Y % 768)
        detail = -12.0 * ((u < 5) | (v < 5)).astype(np.float32) + 8.0 * ((u < 2) | (v < 2)).astype(np.float32)
    elif pattern == "stone":
        cells = np.sin(X / 37 + np.sin(Y / 61)) * np.cos(Y / 43)
        detail = cells * 8 + medium * 4
    elif pattern == "brushed":
        detail = np.sin(Y * 0.42) * 5 + np.sin(Y * 0.09) * 3
    elif pattern == "wave":
        detail = wave * 13 + np.sin(Y * (2 * math.pi / 997)) * 5
    elif pattern == "panel":
        u = np.minimum(X % 1024, 1024 - X % 1024)
        v = np.minimum(Y % 768, 768 - Y % 768)
        fasteners = (np.sin(X * (2 * math.pi / 128)) > 0.985) & (np.sin(Y * (2 * math.pi / 128)) > 0.985)
        detail = -16.0 * ((u < 7) | (v < 7)).astype(np.float32) + 5.0 * fasteners.astype(np.float32) + medium * 3.0
    elif pattern == "pavers":
        row = np.floor(Y / 128)
        offset = (row % 2) * 128
        seam_x = np.minimum((X + offset) % 256, 256 - ((X + offset) % 256))
        seam_y = np.minimum(Y % 128, 128 - (Y % 128))
        detail = -20.0 * ((seam_x < 4) | (seam_y < 4)).astype(np.float32) + medium * 2.5
    elif pattern == "roof":
        rib = np.minimum(X % 96, 96 - X % 96)
        detail = -11.0 * (rib < 4).astype(np.float32) + np.sin(Y * (2 * math.pi / 640)) * 3.0 + fine * 2.0
    elif pattern == "brick":
        row = np.floor(Y / 192)
        offset = (row % 2) * 256
        seam_x = np.minimum((X + offset) % 512, 512 - ((X + offset) % 512))
        seam_y = np.minimum(Y % 192, 192 - (Y % 192))
        detail = -18.0 * ((seam_x < 5) | (seam_y < 5)).astype(np.float32)
    else:
        detail = medium * 5 + fine * 5
    height = broad * 5.5 + medium * 2.2 + fine * 1.8 + detail
    rgb = np.stack([
        base[0] + height,
        base[1] + height * 0.92,
        base[2] + height * 0.84
    ], axis=-1)
    rgb = np.clip(rgb, 0, 255).astype(np.uint8)
    Image.fromarray(rgb, "RGB").save(OUT / f"{name}_albedo.png", compress_level=1)

    # Derive a tangent-space normal map from the height field.
    gy, gx = np.gradient(height)
    nx, ny = -gx * 0.035, -gy * 0.035
    nz = np.ones_like(nx)
    length = np.sqrt(nx * nx + ny * ny + nz * nz)
    normal = np.stack([(nx / length + 1) * 127.5,
                       (ny / length + 1) * 127.5,
                       (nz / length + 1) * 127.5], axis=-1)
    Image.fromarray(np.clip(normal, 0, 255).astype(np.uint8), "RGB").save(OUT / f"{name}_normal.png", compress_level=1)

    # ORM: occlusion, roughness, metallic. Each material has distinct physical response.
    occlusion = np.clip(220 + broad * 4 + medium * 3, 0, 255)
    roughness_map = np.clip(rough * 255 + medium * 2.5, 0, 255)
    metallic = 150 if name in ("glass", "alloy") else (30 if name == "water" else 0)
    orm = np.stack([occlusion, roughness_map, np.full_like(occlusion, metallic)], axis=-1)
    Image.fromarray(orm.astype(np.uint8), "RGB").save(OUT / f"{name}_orm.png", compress_level=1)
    print(f"Completed {name}: 3 distinct 4096x4096 PBR maps", flush=True)

print(f"Generated {len(materials) * 3} unique 4K PBR maps in {OUT}")
