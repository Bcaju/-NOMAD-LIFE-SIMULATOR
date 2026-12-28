"""Blender 4.3. Run from project root with blender -b -P tools/body_panels.py."""
import bpy
from pathlib import Path
folder = Path("assets/cabin").resolve()
for name, size, radius, arch in [
    ("utility", (1.95,4.3,.85),.055,.439),
    ("wagon", (2.02,4.72,.91),.125,.467),
    ("porter", (1.96,1.66,.94),.115,0),
    ("canopy", (1.92,4.15,.18),.075,0),
]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.mesh.primitive_cube_add(size=1)
    shell = bpy.context.object
    shell.name = name
    shell.dimensions = size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if arch:
        for axle in (-1.35,1.35):
            bpy.ops.mesh.primitive_cylinder_add(vertices=32,radius=arch,depth=3,
                location=(0,axle,-.35 if name=="utility" else -.32),rotation=(0,1.570796327,0))
            tool=bpy.context.object
            cut=shell.modifiers.new("Wheel opening","BOOLEAN")
            cut.operation="DIFFERENCE"
            cut.object=tool
            bpy.context.view_layer.objects.active=shell
            bpy.ops.object.modifier_apply(modifier=cut.name)
            bpy.data.objects.remove(tool, do_unlink=True)
    bevel=shell.modifiers.new("Rolled edges","BEVEL")
    bevel.width=radius
    bevel.segments=3
    bevel.angle_limit=.52
    shell.modifiers.new("Body normals","WEIGHTED_NORMAL")
    bpy.ops.wm.obj_export(filepath=str(folder/(name+".obj")),export_materials=False,export_triangulated_mesh=True)
