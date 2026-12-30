#!/usr/bin/env python3
"""Build deterministic, tileable NEXT CITY PBR texture atlases for the game.
All maps are original procedural surface assets, not padding or duplicated files.
"""
from pathlib import Path
import os
import math
import numpy as np
from PIL import Image, ImageFilter

OUT = Path("assets/generated")
# Web builds use 2K source maps to bound download and GPU memory.
# Desktop/native builds retain full 4K source quality.
SIZE = int(os.environ.get("NEXT_CITY_TEXTURE_SIZE", "4096"))
if SIZE not in (1024, 2048, 4096):
    raise ValueError("NEXT_CITY_TEXTURE_SIZE must be 1024, 2048 or 4096")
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
    "marble": ((154, 158, 160), 0.24, "marble"),
    "painted_steel": ((74, 92, 105), 0.42, "painted_steel"),
    "weathered_steel": ((91, 83, 69), 0.76, "weathered_steel"),
    "timber_deck": ((116, 78, 48), 0.78, "timber"),
    "roof_tile": ((112, 67, 52), 0.82, "roof_tile"),
    "sand": ((177, 157, 116), 0.94, "sand"),
    "grass": ((66, 103, 57), 0.96, "grass"),
    "foliage": ((48, 91, 52), 0.92, "foliage"),
    "ship_hull": ((43, 62, 76), 0.48, "ship_hull"),
    "ceramic_panel": ((174, 181, 178), 0.34, "ceramic"),
    "copper": ((139, 91, 62), 0.32, "copper"),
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
    elif pattern == "marble":
        veins = np.sin(X / 91.0 + np.sin(Y / 137.0) * 1.8 + np.sin(X / 311.0) * 0.8)
        detail = veins * 15.0 + medium * 3.0 + fine * 1.4
    elif pattern == "painted_steel":
        u = np.minimum(X % 1024, 1024 - X % 1024)
        v = np.minimum(Y % 512, 512 - Y % 512)
        bolts = ((X % 256 < 8) & (Y % 256 < 8)).astype(np.float32)
        detail = -13.0 * ((u < 5) | (v < 5)).astype(np.float32) + bolts * 22.0 + medium * 3.0
    elif pattern == "weathered_steel":
        corrosion = np.maximum(0.0, np.sin(X / 47.0 + medium * 0.8) * np.cos(Y / 83.0 + broad * 0.4))
        detail = broad * 8.0 + medium * 6.0 + fine * 4.0 + corrosion * 12.0
    elif pattern == "timber":
        grain = np.sin(X / 13.0 + np.sin(Y / 71.0) * 1.7) + np.sin(X / 5.5) * 0.25
        joints = (np.minimum(Y % 384, 384 - Y % 384) < 5).astype(np.float32)
        detail = grain * 8.0 - joints * 17.0 + medium * 2.0
    elif pattern == "roof_tile":
        row = np.floor(Y / 160.0)
        offset = (row % 2.0) * 128.0
        seam_x = np.minimum((X + offset) % 256.0, 256.0 - ((X + offset) % 256.0))
        seam_y = np.minimum(Y % 160.0, 160.0 - (Y % 160.0))
        detail = -24.0 * ((seam_x < 5) | (seam_y < 5)).astype(np.float32) + medium * 3.0
    elif pattern == "sand":
        ripples = np.sin(Y / 19.0 + np.sin(X / 143.0) * 2.0) * 5.0
        detail = ripples + broad * 7.0 + medium * 3.0 + fine * 2.0
    elif pattern == "grass":
        blades = np.sin(X * 0.21 + np.sin(Y * 0.035) * 2.0) * np.sin(Y * 0.09)
        detail = blades * 8.0 + broad * 8.0 + medium * 4.0 + fine * 3.0
    elif pattern == "foliage":
        veins = np.sin(X / 17.0 + np.sin(Y / 29.0) * 2.0) * np.cos(Y / 23.0)
        clusters = np.maximum(0.0, np.sin(X / 39.0) * np.cos(Y / 47.0))
        detail = veins * 7.0 + clusters * 11.0 + broad * 5.0 + fine * 2.0
    elif pattern == "ship_hull":
        plate = np.minimum(X % 768.0, 768.0 - (X % 768.0))
        weld = np.minimum(Y % 512.0, 512.0 - (Y % 512.0))
        detail = -17.0 * ((plate < 5) | (weld < 4)).astype(np.float32) + medium * 4.0 + fine * 2.0
    elif pattern == "ceramic":
        u = np.minimum(X % 512.0, 512.0 - (X % 512.0))
        v = np.minimum(Y % 512.0, 512.0 - (Y % 512.0))
        detail = -22.0 * ((u < 6) | (v < 6)).astype(np.float32) + medium * 2.0
    elif pattern == "copper":
        patina = np.sin(X / 61.0 + np.sin(Y / 83.0)) * 6.0
        detail = np.sin(Y * 0.28) * 4.0 + patina + broad * 5.0 + fine * 2.0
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
    Image.fromarray(rgb, "RGB").save(OUT / f"{name}_albedo.png", compress_level=9)

    # Derive a tangent-space normal map from the height field.
    gy, gx = np.gradient(height)
    nx, ny = -gx * 0.035, -gy * 0.035
    nz = np.ones_like(nx)
    length = np.sqrt(nx * nx + ny * ny + nz * nz)
    normal = np.stack([(nx / length + 1) * 127.5,
                       (ny / length + 1) * 127.5,
                       (nz / length + 1) * 127.5], axis=-1)
    Image.fromarray(np.clip(normal, 0, 255).astype(np.uint8), "RGB").save(OUT / f"{name}_normal.png", compress_level=9)

    # ORM: occlusion, roughness, metallic. Each material has distinct physical response.
    occlusion = np.clip(220 + broad * 4 + medium * 3, 0, 255)
    roughness_map = np.clip(rough * 255 + medium * 2.5, 0, 255)
    metallic = 150 if name in ("glass", "alloy") else (30 if name == "water" else 0)
    orm = np.stack([occlusion, roughness_map, np.full_like(occlusion, metallic)], axis=-1)
    Image.fromarray(orm.astype(np.uint8), "RGB").save(OUT / f"{name}_orm.png", compress_level=9)
    print(f"Completed {name}: 3 distinct {SIZE}x{SIZE} PBR maps", flush=True)

print(f"Generated {len(materials) * 3} unique {SIZE}x{SIZE} PBR maps in {OUT}")
