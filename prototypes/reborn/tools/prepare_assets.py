#!/usr/bin/env python3
"""Download only named CC0 materials and a fixed Ikhtamir-area DEM for offline builds.
Requires Pillow. No network requests from the game itself.
"""
import hashlib
import io
import json
import math
from pathlib import Path
from urllib.parse import urlparse
from urllib.request import Request, urlopen

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "generated"
UA = "NomadLifeSimulator-Reborn/0.3 (https://github.com/Bcaju/-NOMAD-LIFE-SIMULATOR; offline world prototype)"
ASSETS = {"grass": "grass_ground", "road": "gravel_ground_01", "rock": "rocks_ground_05"}
LAT, LON = 47.59517, 101.20434
ZOOM, HALF, GRID = 13, 2400, 129
LIMIT = 20 * 1024 * 1024

def fetch(url, hosts):
    u = urlparse(url)
    if u.scheme != "https" or u.hostname not in hosts or u.username or u.password:
        raise ValueError("Unexpected download host")
    with urlopen(Request(url, headers={"User-Agent": UA}), timeout=45) as resp:
        final = urlparse(resp.geturl())
        if final.scheme != "https" or final.hostname not in hosts:
            raise ValueError("Unexpected redirect")
        raw = resp.read(LIMIT + 1)
    if not raw or len(raw) > LIMIT:
        raise ValueError("Invalid download size")
    return raw

def save_material(role, asset):
    data = json.loads(fetch("https://api.polyhaven.com/files/" + asset, {"api.polyhaven.com"}))
    entry = data["diff"]["1k"]["jpg"]
    raw = fetch(entry["url"], {"dl.polyhaven.org", "dl.polyhaven.com", "cdn.polyhaven.com"})
    if len(raw) != entry["size"] or hashlib.md5(raw).hexdigest() != entry["md5"]:
        raise ValueError("Material integrity failed: " + asset)
    image = Image.open(io.BytesIO(raw)).convert("RGB")
    if max(image.size) > 1024 or min(image.size) < 256:
        raise ValueError("Unexpected image dimensions")
    image.save(OUT / (role + ".jpg"), quality=93)
    print("Photo material:", asset, image.size)
    return {"asset": asset, "source": "https://polyhaven.com/a/" + asset,
            "license": "CC0", "download_sha256": hashlib.sha256(raw).hexdigest()}

def elevation():
    # EPSG:3857 tile coordinates. Local distances adjusted for latitude.
    n = 256 * 2**ZOOM
    rad = math.radians(LAT)
    cx = (LON + 180) / 360 * n
    cy = (1 - math.asinh(math.tan(rad)) / math.pi) / 2 * n
    meters_per_pixel = 2 * math.pi * 6378137 * math.cos(rad) / n
    cache, source = {}, {}
    def pixel(x, y):
        tx, ty = x // 256, y // 256
        if (tx, ty) not in cache:
            url = f"https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{ZOOM}/{tx}/{ty}.png"
            raw = fetch(url, {"s3.amazonaws.com", "elevation-tiles-prod.s3.amazonaws.com"})
            img = Image.open(io.BytesIO(raw)).convert("RGB")
            if img.size != (256, 256):
                raise ValueError("Unexpected terrain tile dimensions")
            cache[tx, ty] = img
            source[url] = hashlib.sha256(raw).hexdigest()
        r, g, b = cache[tx, ty].getpixel((x % 256, y % 256))
        return 256*r + g + b/256 - 32768
    def sample(x, y):
        # Tile pixels represent cell centers.
        x -= .5
        y -= .5
        i, j = math.floor(x), math.floor(y)
        u, v = x-i, y-j
        a = pixel(i,j)*(1-u)+pixel(i+1,j)*u
        b = pixel(i,j+1)*(1-u)+pixel(i+1,j+1)*u
        return a*(1-v)+b*v
    # Godot +Z points south. This is a geographically sampled backdrop, not surveyed road alignment.
    values = []
    for j in range(GRID):
        for i in range(GRID):
            x = -HALF+2*HALF*i/(GRID-1)
            z = -HALF+2*HALF*j/(GRID-1)
            values.append(round(sample(cx+x/meters_per_pixel,cy+z/meters_per_pixel),2))
    if min(values) < 500 or max(values) > 4500 or max(values)-min(values)<30:
        raise ValueError("Unexpected elevation range")
    print("Ikhtamir DEM:", min(values), max(values), "metres;", len(cache), "tiles")
    return {"grid": GRID, "half_m": HALF, "center": [LAT,LON], "values_m": values,
            "source": "Mapzen Terrain Tiles on AWS / SRTM and other public datasets",
            "tiles_sha256": source}

def main():
    OUT.mkdir(exist_ok=True)
    manifest = OUT / "manifest.json"
    manifest.unlink(missing_ok=True)
    materials = {role: save_material(role,asset) for role,asset in ASSETS.items()}
    dem = elevation()
    (OUT/"dem.json").write_text(json.dumps(dem,separators=(",",":")))
    (OUT/"manifest.json").write_text(json.dumps({"materials":materials,"dem":{k:v for k,v in dem.items() if k!="values_m"}},indent=2))
    print("REBORN licensed asset preparation: PASS")

if __name__ == "__main__":
    main()
