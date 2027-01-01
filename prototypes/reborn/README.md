# NOMAD LIFE SIMULATOR — REBORN 0.2

An independent environment prototype. Original project and entry scene remain unchanged. The initial landscape is artist-directed procedural terrain, NOT surveyed Ikhtamir elevation or a photorealistic asset pack. No vehicles, simulation, terrain collision, mobile controls or release APK in this milestone.

Run with Godot 4.5.1 or newer (Compatibility renderer):
    godot --path prototypes/reborn
    godot --headless --path prototypes/reborn --script res://tests/check_world.gd

WASD moves the survey camera, arrow keys or right mouse button look around, Space switches between ground and overview height. Escape releases the mouse. The initial scene uses one terrain mesh (~98k triangles), one river mesh, one instanced grass mesh (at most 7600 grass clumps and 320 rock instances), simple materials and no expensive dynamic shadows. These are initial budget choices, not measured FPS.

Acceptance gate: obtain real Godot screenshots and approve composition, terrain silhouette, path, river banks, ground-level scale and vegetation density. Measure actual Chromebook and Android FPS before increasing quality. Then replace procedural surface detail with licensed real materials, add geographically grounded height data, layered horizon/trees/rocks, and improve water and lighting. Do not begin vehicles until world visuals are accepted. No external assets are represented as included.

## 0.2 Visual iteration
Asymmetric ridges, layered procedural gravel/grass material, custom cloud sky and reduced haze, curved multi-blade grass, instanced riverbank stones, revised camera, two actual render captures (overview and ground level). This is still a procedural study; not real photographic textures or DEM data. No measured device FPS or release build. The original 0.1 branch remains available.
