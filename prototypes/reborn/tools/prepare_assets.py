#!/usr/bin/env python3
"""Prepare named CC0 diffuse and surface-response maps offline; no game-time network."""
import argparse
import hashlib
import io
import json
import math
from pathlib import Path
from urllib.parse import urlparse
from urllib.request import Request, urlopen

from PIL import Image, ImageFilter, ImageOps

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "generated"
UA = "NomadLifeSimulator-Reborn/1.8 (https://github.com/Bcaju/-NOMAD-LIFE-SIMULATOR; offline world prototype)"
ASSETS = {"grass": "sparse_grass", "road": "gravel_ground_01", "rock": "rocks_ground_05"}
LIMIT = 20 * 1024 * 1024
DETAIL_SIZE = 512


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


def map_entry(data, names, formats):
    for name in names:
        entries = next((v for k, v in data.items() if k.lower() == name), {})
        if not isinstance(entries, dict):
            continue
        entries = entries.get("1k", {})
        for fmt in formats:
            if fmt in entries:
                return entries[fmt], name
    return None, None


def download_map(entry):
    raw = fetch(entry["url"], {"dl.polyhaven.org", "dl.polyhaven.com", "cdn.polyhaven.com"})
    if len(raw) != entry["size"] or hashlib.md5(raw).hexdigest() != entry["md5"]:
        raise ValueError("Material integrity failed")
    with Image.open(io.BytesIO(raw)) as source:
        if max(source.size) > 1024 or min(source.size) < 256:
            raise ValueError("Unexpected image dimensions")
        return source.convert("RGB"), hashlib.sha256(raw).hexdigest()


def inferred_detail(diffuse):
    # Deliberately a luma-derived relief approximation, not captured source normals.
    gray = diffuse.convert("L").resize((DETAIL_SIZE, DETAIL_SIZE), Image.Resampling.LANCZOS)
    gray = gray.filter(ImageFilter.GaussianBlur(0.65))
    values = gray.load()
    xs, ys, rs = bytearray(), bytearray(), bytearray()
    for y in range(DETAIL_SIZE):
        for x in range(DETAIL_SIZE):
            dx = (values[(x+1)%DETAIL_SIZE,y]-values[(x-1)%DETAIL_SIZE,y])/255.0
            dy = (values[x,(y+1)%DETAIL_SIZE]-values[x,(y-1)%DETAIL_SIZE])/255.0
            nx, ny = -dx*3.8, dy*3.8
            mag = math.sqrt(1.0+nx*nx+ny*ny)
            xs.append(round(127.5+127.5*nx/mag))
            ys.append(round(127.5+127.5*ny/mag))
            rs.append(max(115,min(242,round(214+(values[x,y]-128)*0.22))))
    size = (DETAIL_SIZE, DETAIL_SIZE)
    return tuple(Image.frombytes("L", size, bytes(a)) for a in (xs,ys,rs))


def save_detail(role, diffuse, data=None):
    inferred = inferred_detail(diffuse)
    nx, ny, rough = inferred
    provenance = {"normal": "luma_derived", "roughness": "luma_derived"}
    if data is not None:
        entry, kind = map_entry(data, ("nor_gl","normal_gl","nor_dx","normal_dx"), ("png","jpg"))
        if entry:
            try:
                source, digest = download_map(entry)
                nx, ny, _ = source.resize((DETAIL_SIZE,DETAIL_SIZE),Image.Resampling.LANCZOS).split()
                if kind.endswith("_dx"):
                    ny = ImageOps.invert(ny)
                provenance.update(normal=kind, normal_sha256=digest)
            except Exception as exc:
                print("Normal fallback:", role, type(exc).__name__)
        entry, kind = map_entry(data, ("rough","roughness"), ("png","jpg"))
        if entry:
            try:
                source, digest = download_map(entry)
                rough = source.convert("L").resize((DETAIL_SIZE,DETAIL_SIZE),Image.Resampling.LANCZOS)
                provenance.update(roughness=kind, roughness_sha256=digest)
            except Exception as exc:
                print("Roughness fallback:", role, type(exc).__name__)
    packed = Image.merge("RGB", (nx,ny,rough))
    name = role+"_detail.png"
    packed.save(OUT/name, optimize=True)
    provenance.update(packed_file=name, width=DETAIL_SIZE, height=DETAIL_SIZE,
                      packed_sha256=hashlib.sha256((OUT/name).read_bytes()).hexdigest())
    print("Surface map:", role, provenance["normal"], provenance["roughness"])
    return provenance


def save_material(role, asset):
    data = json.loads(fetch("https://api.polyhaven.com/files/"+asset, {"api.polyhaven.com"}))
    entry, _ = map_entry(data, ("diff","diffuse","albedo","base_color","basecolor"), ("jpg","png"))
    if not entry:
        raise ValueError(f"No supported 1K diffuse material for {asset}")
    image, digest = download_map(entry)
    image.save(OUT/(role+".jpg"), quality=93)
    print("Photo material:", asset, image.size)
    return {"asset":asset, "source":"https://polyhaven.com/a/"+asset,
            "license":"CC0", "download_sha256":digest,
            "surface_detail":save_detail(role,image,data)}


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--cached-detail",action="store_true",
        help="build inferred packed detail from an existing licensed diffuse cache without network")
    args=parser.parse_args()
    OUT.mkdir(exist_ok=True)
    manifest=OUT/"manifest.json"
    if args.cached_detail:
        data=json.loads(manifest.read_text())
        materials=data["materials"]
        for role, asset in ASSETS.items():
            if materials[role]["asset"]!=asset or materials[role]["license"]!="CC0":
                raise ValueError("Unexpected source cache")
            with Image.open(OUT/(role+".jpg")) as diffuse:
                materials[role]["surface_detail"]=save_detail(role,diffuse.convert("RGB"))
    else:
        manifest.unlink(missing_ok=True)
        materials={role:save_material(role,asset) for role,asset in ASSETS.items()}
    manifest.write_text(json.dumps({"materials":materials,"world":"fictional"},indent=2))
    print("REBORN licensed asset preparation: PASS")


if __name__=="__main__":
    main()
