# NOMAD LIFE SIMULATOR — REBORN 0.4

An independent Godot environment prototype, set in a fictional world inspired by Mongolia's landscape. No real town, exact geographic coordinates, external elevation dataset or mapped road network is required. The previous project and its history remain unchanged.

Install Pillow and run:
    python3 prototypes/reborn/tools/prepare_assets.py

This fetches 1K CC0 ground photographs from Poly Haven, verifies source size and checksum, records provenance in generated/manifest.json and caches the textures. The game does not fetch resources from the network. If the materials are absent, procedural materials are used.

Run with Godot 4.5.1 or newer:
    godot --path prototypes/reborn
    godot --headless --path prototypes/reborn --script res://tests/check_world.gd -- --require-assets

WASD moves the camera, arrows/right mouse button look, Space switches viewpoint height. Escape releases mouse. The authored 680 x 1120 m valley is surrounded by a 4.8 km fictional mountain backdrop. Both inner and outer terrain use consistent edge vertex counts. The backdrop is a visual extension only, not a playable map expansion. The screenshot CI captures overview and ground-level images.

Credits: Poly Haven CC0 https://polyhaven.com. No real-world reconstruction, vehicle or APK in this milestone. Evaluate actual Godot visuals and measure Chromebook/Android performance before adding simulation systems.
## 0.4 detail pass
Five narrow blades per grass clump, wind vertex shader, exact mesh-surface placement, textured irregular stones, varied gravel wear. Up to 9600 grass instances and 320 stones. Optional `-- --quality-shadows` enables nearby sun shadows; default remains off for Compatibility devices. CI captures overview, road and river bank. No real location or geographical download. Device FPS has not been measured.
