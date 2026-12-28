extends Node3D

var body_color := Color("#596344")
var glass_color := Color("#263c48")
var metal_color := Color("#282828")

signal cabin_changed(enabled:bool)
var cockpit := false
var interior_camera: Camera3D

func _ready() -> void:
    get_parent().get_node("Body").hide()

    # Main body
    part("LowerBody", Vector3(0, 0.35, 0),
        Vector3(1.95, 0.85, 4.3), body_color)

    # Roof
    part("Roof", Vector3(0, 1.72, -0.475),
        Vector3(1.92, 0.18, 4.15), body_color)

    # Cabin
    part("Cabin", Vector3(0, 1.13, -0.495),
        Vector3(1.84, 1.0, 3.06), body_color)

    part("Bonnet",Vector3(0,0.827,1.56),Vector3(1.57,0.126,1.10),body_color)
    for s in [-1,1]:
        part("LatchStrap",Vector3(s*0.78,0.822,1.92),Vector3(0.036,0.161,0.047),metal_color)
        part("Wing",Vector3(s*0.89,0.71,1.53),Vector3(0.22,0.13,1.19),body_color)
        part("Wiper",Vector3(s*0.38,1.048,1.083),Vector3(0.61,0.025,0.021),metal_color)
        for seam in [-1.02,0.0,1.0]:
            part("DoorSeam",Vector3(s*0.977,0.55,seam),Vector3(0.006,0.43,0.012),metal_color)
    var spare:=MeshInstance3D.new()
    var tire:=TorusMesh.new()
    tire.inner_radius=0.205
    tire.outer_radius=0.384
    tire.rings=28
    tire.ring_segments=10
    var rubber:=StandardMaterial3D.new()
    rubber.albedo_color=Color("#191b1e")
    tire.material=rubber
    spare.mesh=tire
    spare.rotation.x=PI/2
    spare.position=Vector3(0.22,0.815,-2.247)
    add_child(spare)
    var rim:=MeshInstance3D.new()
    var disk:=CylinderMesh.new()
    disk.top_radius=0.232
    disk.bottom_radius=0.232
    disk.height=0.124
    disk.radial_segments=24
    var steel:=StandardMaterial3D.new()
    steel.albedo_color=body_color
    disk.material=steel
    rim.mesh=disk
    spare.add_child(rim)

    # Front windshield
    part("Windshield", Vector3(0, 1.3, 1.05),
        Vector3(1.55, 0.62, 0.035), glass_color)

    part("WindshieldDivider", Vector3(0, 1.3, 1.08),
        Vector3(0.055, 0.65, 0.05), body_color)

    # Side windows
    for side in [-1, 1]:
        for z in [-1.51, -0.51, 0.49]:
            part("SideWindow", Vector3(side * 0.93, 1.3, z),
                Vector3(0.035, 0.56, 0.83), glass_color)

    # Rear windows
    for x in [-0.46, 0.46]:
        part("RearWindow", Vector3(x, 1.3, -2.04),
            Vector3(0.72, 0.56, 0.035), glass_color)

    # Bumpers
    for z in [-2.19, 2.19]:
        part("Bumper", Vector3(0, 0.15, z),
            Vector3(2.05, 0.18, 0.18), metal_color)

    # Front grille
    part("Grille", Vector3(0, 0.45, 2.16),
        Vector3(0.75, 0.32, 0.04), metal_color)

    # Headlights and rear lights
    for x in [-0.7, 0.7]:
        round_light(Vector3(x, 0.48, 2.18))

        part("TailLight", Vector3(x, 0.45, -2.17),
            Vector3(0.18, 0.24, 0.05), Color("#ad2118"))

    for side in [-1,1]:
        part("MirrorArm",Vector3(side*1.01,1.12,0.92),Vector3(0.23,0.031,0.039),metal_color)
        part("Mirror",Vector3(side*1.13,1.238,0.92),Vector3(0.155,0.261,0.06),metal_color)
        part("Step",Vector3(side*1.021,-0.029,0),Vector3(0.18,0.061,1.94),metal_color)
        for z in [-0.88,0.12]:
            part("Latch",Vector3(side*0.942,0.883,z),Vector3(0.061,0.045,0.162),metal_color)
    # Interior viewpoint
    interior_camera = Camera3D.new()
    interior_camera.position = Vector3(0.43, 1.48, 0.75)
    interior_camera.rotation_degrees = Vector3(0, 180, 0)
    interior_camera.fov = 85.0
    add_child(interior_camera)

func part(
    part_name: String,
    pos: Vector3,
    dimensions: Vector3,
    color: Color
) -> void:
    var instance := MeshInstance3D.new()
    instance.name = part_name

    var mesh := BoxMesh.new()
    mesh.size = dimensions

    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.14 if color==glass_color else 0.48
    material.metallic=0.38 if color==glass_color else 0.21

    instance.mesh = mesh
    if part_name=="LowerBody": instance.mesh=preload("res://assets/cabin/utility.obj")
    if part_name=="Roof":
        instance.mesh=preload("res://assets/cabin/canopy.obj")
        instance.scale.z=0.765
    instance.material_override = material
    instance.position = pos

    add_child(instance)

func round_light(pos: Vector3) -> void:
    var instance := MeshInstance3D.new()

    var mesh := CylinderMesh.new()
    mesh.top_radius = 0.16
    mesh.bottom_radius = 0.16
    mesh.height = 0.06
    mesh.radial_segments = 20

    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#eee5c6")

    instance.mesh = mesh
    instance.material_override = material
    instance.position = pos
    instance.rotation_degrees.x = 90

    add_child(instance)

func set_cockpit(enabled: bool) -> void:
    if cockpit==enabled: return
    cockpit = enabled
    for child in get_children():
        if child is MeshInstance3D:
            child.visible = not cockpit
    cabin_changed.emit(enabled)
