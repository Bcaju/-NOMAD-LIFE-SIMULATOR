# NOMAD LIFE SIMULATOR — REBORN 0.3

An independent environment prototype. Original project and entry scene remain unchanged. The initial landscape is artist-directed procedural terrain, NOT surveyed Ikhtamir elevation or a photorealistic asset pack. No vehicles, simulation, terrain collision, mobile controls or release APK in this milestone.

Run with Godot 4.5.1 or newer (Compatibility renderer):
    godot --path prototypes/reborn
    godot --headless --path prototypes/reborn --script res://tests/check_world.gd

WASD moves the survey camera, arrow keys or right mouse button look around, Space switches between ground and overview height. Escape releases the mouse. The initial scene uses one terrain mesh (~98k triangles), one river mesh, one instanced grass mesh (at most 7600 grass clumps and 320 rock instances), simple materials and no expensive dynamic shadows. These are initial budget choices, not measured FPS.

Acceptance gate: obtain real Godot screenshots and approve composition, terrain silhouette, path, river banks, ground-level scale and vegetation density. Measure actual Chromebook and Android FPS before increasing quality. Then replace procedural surface detail with licensed real materials, add geographically grounded height data, layered horizon/trees/rocks, and improve water and lighting. Do not begin vehicles until world visuals are accepted. No external assets are represented as included.

## 0.2 Visual iteration
Asymmetric ridges, layered procedural gravel/grass material, custom cloud sky and reduced haze, curved multi-blade grass, instanced riverbank stones, revised camera, two actual render captures (overview and ground level). This is still a procedural study; not real photographic textures or DEM data. No measured device FPS or release build. The original 0.1 branch remains available.

## 0.3 Source asset build
Before running, install Pillow and run `python3 prototypes/reborn/tools/prepare_assets.py`. The build fetches three 1K CC0 photos from Poly Haven, verifies provider size/MD5, records SHA256 and source URLs, and samples a 4.8 km square centered at 47.59517 N, 101.20434 E from Mapzen Terrarium tiles (AWS public elevation dataset). See generated/manifest.json. Assets are cached files, not fetched by the running game. Without them, the older procedural scene still loads, visibly labeled fallback. The central fictional road and river are not mapped actual roads or waterways; the real-elevation outer hills are blended into the authored terrain and not a surveyed geographic reconstruction. Credits: Poly Haven https://polyhaven.com (CC0); Mapzen Terrain Tiles https://www.mapzen.com/blog/terrain-tile-service/ and https://github.com/tilezen/joerd/blob/master/docs/formats.md; SRTM and public source providers. CI captures two real images and packages the offline data. No device FPS measurements yet.
