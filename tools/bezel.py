"""Run blender -b --factory-startup -P tools/bezel.py from the project root."""
from pathlib import Path
from math import cos, sin, tau
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
mesh = bpy.data.meshes.new("Knurled bezel")
# Lathe around the dial axis. Alternate the grip depth every 7.5 degrees.
profile = [(0.82, 0.05), (0.98, 0.05), (1.05, 0.13), (1.05, 0.40),
           (0.98, 0.47), (0.87, 0.47), (0.82, 0.41)]
verts, faces = [], []
n = 48
for row, (radius, depth) in enumerate(profile):
    for i in range(n):
        angle = tau * i / n
        r = radius - (0.055 if row in (2, 3) and i % 2 else 0)
        verts.append((r*cos(angle), -depth, r*sin(angle)))
        a = row*n+i
        b = row*n+(i+1)%n
        if row:
            faces.append((a-n, b-n, b, a))
mesh.from_pydata(verts, [], faces)
mesh.update()
obj = bpy.data.objects.new("NomadBezel", mesh)
bpy.context.collection.objects.link(obj)
bpy.ops.wm.obj_export(filepath=str(Path("assets/cabin/bezel.obj").resolve()),
                      export_materials=False, export_triangulated_mesh=True)
