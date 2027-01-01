#!/usr/bin/env python3
"""Download only named CC0 surface materials for a fictional world.
Requires Pillow. No network requests from the game itself.
"""
import hashlib
import io
import json
from pathlib import Path
from urllib.parse import urlparse
from urllib.request import Request, urlopen

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "generated"
UA = "NomadLifeSimulator-Reborn/0.3 (https://github.com/Bcaju/-NOMAD-LIFE-SIMULATOR; offline world prototype)"
ASSETS = {"grass": "sparse_grass", "road": "gravel_ground_01", "rock": "rocks_ground_05"}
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
    entry = None
    for name, resolutions in data.items():
        if name.lower() not in ("diff","diffuse","albedo","base_color","basecolor"):
            continue
        if not isinstance(resolutions, dict):
            continue
        formats = resolutions.get("1k", {})
        for fmt in ("jpg","png"):
            if fmt in formats:
                entry = formats[fmt]
                break
        if entry:
            break
    if not entry:
        raise ValueError(f"No supported 1K diffuse material for {asset}; available maps: {list(data)}")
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

def main():
    OUT.mkdir(exist_ok=True)
    manifest = OUT / "manifest.json"
    manifest.unlink(missing_ok=True)
    materials = {role: save_material(role,asset) for role,asset in ASSETS.items()}
    (OUT/"manifest.json").write_text(json.dumps({"materials":materials,"world":"fictional"},indent=2))
    print("REBORN licensed asset preparation: PASS")

if __name__ == "__main__":
    main()
