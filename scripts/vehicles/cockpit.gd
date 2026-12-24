extends Node3D

var wheel: Node3D
var gear_lever: Node3D
var dashboard: Label3D
var tach: Label3D
var dial_time := 0.0

@onready var vehicle = get_parent()
@onready var visual = vehicle.get_node("Visual")

func _ready() -> void:
    box_part(self, Vector3(0, 0.95, 1.85),
        Vector3(1.8, 0.28, 0.4), Color("#17222c"))

    box_part(self, Vector3(0, 0.15, 1.2),
        Vector3(1.8, 0.12, 1.8), Color("#383838"))

    # Windshield pillars
    for x in [-0.86, 0.86]:
        box_part(self, Vector3(x, 1.4, 2.02),
            Vector3(0.09, 0.85, 0.09), Color("#283844"))

    # Dash fascia, instrument binnacle and recessed center vents.
    box_part(self,Vector3(0,1.06,1.63),Vector3(1.76,0.018,0.026),Color("#69c8ba"))
    box_part(self,Vector3(0.43,1.165,1.82),Vector3(0.56,0.20,0.12),Color("#0b1720"))
    box_part(self,Vector3(-0.10,0.95,1.60),Vector3(0.49,0.30,0.10),Color("#111a23"))
    for side in [-1,1]:
        for slot in range(4):
            box_part(self,Vector3(-0.11+side*0.13,1.09+slot*0.016,1.595),Vector3(0.2,0.009,0.03),Color("#81949a"))
    for i in range(4):
        box_part(self,Vector3(-0.24+i*0.10,0.848,1.538),Vector3(0.063,0.025,0.02),Color("#82b8bb"))
    tach = Label3D.new()
    tach.position = Vector3(-0.10,0.97,1.537)
    tach.rotation.y = PI
    tach.font_size = 38
    tach.pixel_size = 0.00071
    tach.modulate = Color("#82e6ce")
    add_child(tach)

    # Interior roof
    box_part(self, Vector3(0, 1.87, 1.0),
        Vector3(1.85, 0.12, 2.1), Color("#4b5e6b"))

    box_part(self, Vector3(0, 1.79, 2.02),
        Vector3(1.85, 0.12, 0.12), Color("#283844"))

    # Steering wheel
    wheel = Node3D.new()
    wheel.position = Vector3(0.43, 1.015, 1.49)
    wheel.rotation_degrees.x = -12.0
    add_child(wheel)

    var ring := MeshInstance3D.new()
    var torus := TorusMesh.new()
    torus.inner_radius = 0.145
    torus.outer_radius = 0.19
    torus.rings = 24
    torus.ring_segments = 12

    ring.mesh = torus
    ring.rotation_degrees.x = 90.0

    var rubber := StandardMaterial3D.new()
    rubber.albedo_color = Color("#151515")
    ring.material_override = rubber
    wheel.add_child(ring)

    box_part(wheel, Vector3.ZERO,
        Vector3(0.32, 0.035, 0.035), Color("#202020"))

    box_part(wheel, Vector3(0,-0.083,0),
        Vector3(0.035, 0.155, 0.035), Color("#596974"))
    box_part(wheel, Vector3(0,0.166,-0.006),
        Vector3(0.025,0.04,0.048),Color("#64e6c8"))

    box_part(wheel, Vector3.ZERO,
        Vector3(0.09, 0.09, 0.06), Color("#303030"))

    # Dashboard display
    dashboard = Label3D.new()
    dashboard.position = Vector3(0.43, 1.183, 1.754)
    dashboard.rotation_degrees.y = 180.0
    dashboard.font_size = 48
    dashboard.pixel_size = 0.00067
    dashboard.modulate = Color("#d7edc9")
    add_child(dashboard)

    # Manual gear lever
    gear_lever = Node3D.new()
    gear_lever.position = Vector3(-0.18, 0.48, 1.15)
    add_child(gear_lever)

    box_part(gear_lever, Vector3(0, 0.17, 0),
        Vector3(0.035, 0.34, 0.035), Color("#777777"))

    var knob := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 0.055
    sphere.height = 0.11
    knob.mesh = sphere
    knob.position.y = 0.36

    var knob_material := StandardMaterial3D.new()
    knob_material.albedo_color = Color("#171717")
    knob.material_override = knob_material
    gear_lever.add_child(knob)

    hide()

func _process(delta: float) -> void:
    visible = visual.cockpit and not vehicle.transmission.hybrid

    gear_lever.visible = not vehicle.transmission.automatic
    if not visible: return
    var gear_angles := {
        -1: Vector2(-18, -18),
        0: Vector2(0, 0),
        1: Vector2(18, 18),
        2: Vector2(-18, 18),
        3: Vector2(18, 0),
        4: Vector2(-18, 0)
    }

    var target: Vector2 = gear_angles.get(
        vehicle.motor.gear, Vector2.ZERO
    )

    gear_lever.rotation_degrees.x = lerpf(
        gear_lever.rotation_degrees.x,
        target.x, minf(delta * 12.0, 1.0)
    )

    gear_lever.rotation_degrees.z = lerpf(
        gear_lever.rotation_degrees.z,
        target.y, minf(delta * 12.0, 1.0)
    )

    wheel.rotation.z = lerpf(
        wheel.rotation.z,
        -vehicle.steering * 5.22,
        minf(delta * 10.0, 1.0)
    )

    dial_time -= delta
    if dial_time>0: return
    dial_time = 0.08
    var speed: float = vehicle.linear_velocity.length() * 3.6
    var rpm: float = vehicle.motor.rpm

    var drive := str(vehicle.transmission.selector) if vehicle.transmission.automatic else str(vehicle.motor.gear)
    dashboard.text = "%s    %03.0f km/h\n%04.0f RPM" % [drive,speed,rpm]
    tach.text = "NOMAD   /   %s\n%.1f L    %.0f°C" % ["AT" if vehicle.transmission.automatic else "MT",vehicle.condition.fuel,vehicle.condition.temperature]

func box_part(
    parent: Node3D,
    pos: Vector3,
    dimensions: Vector3,
    color: Color
) -> void:
    var instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = dimensions

    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.emission_enabled = true
    material.emission = color
    material.emission_energy_multiplier = 0.36
    material.roughness = 0.85

    instance.mesh = mesh
    instance.material_override = material
    instance.position = pos

    parent.add_child(instance)
