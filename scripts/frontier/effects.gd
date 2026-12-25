extends Node3D

var stars := MultiMeshInstance3D.new()
var spray := CPUParticles3D.new()
var mud := StandardMaterial3D.new()
var water := StandardMaterial3D.new()
var dust:=StandardMaterial3D.new()
var bike := Node3D.new()

func setup(world) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 1024
    var dots := MultiMesh.new()
    dots.transform_format = MultiMesh.TRANSFORM_3D
    var spark := BoxMesh.new()
    spark.size = Vector3.ONE * 0.15
    var glow := StandardMaterial3D.new()
    glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    glow.albedo_color = Color.ALICE_BLUE
    spark.material = glow
    dots.mesh = spark
    dots.instance_count = 460
    for i in dots.instance_count:
        var dir := Vector3(rng.randf_range(-1,1),rng.randf_range(0.1,1),rng.randf_range(-1,1))
        dots.set_instance_transform(i,Transform3D(Basis.IDENTITY,dir.normalized() * 97))
    stars.multimesh = dots
    add_child(stars)
    add_child(spray)
    spray.emitting = false
    spray.amount = 32
    spray.lifetime = 0.48
    spray.direction = Vector3.UP
    spray.initial_velocity_min = 2
    spray.initial_velocity_max = 4
    spray.spread = 60
    var drop := BoxMesh.new()
    drop.size = Vector3.ONE * 0.09
    spray.mesh = drop
    dust.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    dust.albedo_color=Color(0.74,0.59,0.41,0.22)
    spray.local_coords=false
    spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    mud.albedo_color = Color.SADDLE_BROWN
    water.albedo_color = Color.LIGHT_BLUE
    world.vehicle.add_child(bike)
    world.block(bike,Vector3.UP * 0.54,Vector3(0.4,0.5,1.5),Color.FIREBRICK)
    world.block(bike,Vector3(0,0.9,-0.36),Vector3(0.46,0.18,1.18),Color.BLACK)
    world.block(bike,Vector3(0,1.1,0.76),Vector3(0.95,0.09,0.1),Color.SILVER)
    world.block(bike,Vector3(0,0.65,0.76),Vector3(0.08,0.91,0.1),Color.SILVER)
    for z in [-1,1]:
        var wheel := MeshInstance3D.new()
        var tire := CylinderMesh.new()
        tire.top_radius = 0.38
        tire.bottom_radius = 0.38
        tire.height = 0.18
        var rubber := StandardMaterial3D.new()
        rubber.albedo_color = Color("#262020")
        tire.material = rubber
        wheel.mesh = tire
        wheel.rotation.z = PI/2
        wheel.position = Vector3(0,0.05,z)
        bike.add_child(wheel)
    bike.hide()

func update(world, detailed: bool) -> void:
    var car = world.vehicle
    var p: Vector3 = car.position
    stars.visible = detailed and (world.sun_time < 0.21 or world.sun_time > 0.79)
    stars.position = world.actor().position
    var wet := Vector2(p.x,p.z).distance_to(Vector2(-120,220)) < 23 or (absf(p.x + 360 - 12 * sin(p.z * 0.015)) < 4 and absf(p.z) < 400 and absf(p.z) > 4)
    spray.position = p - car.basis.z * 1.5
    var loose:bool=not wet and car.surface_name in ["DIRT","SAND"] and not preload("res://scripts/world/surfaces/surface_profile.gd").paved(p.x,p.z) and world.life.weather()==0
    spray.mesh.material=water if wet else (dust if loose else mud)
    spray.scale_amount_min=1.6 if loose else 0.5
    spray.scale_amount_max=3.2 if loose else 1.2
    spray.gravity=Vector3(0.52,0.15,0.08) if loose else Vector3.DOWN*9.8
    spray.emitting=detailed and (wet or loose or car.surface_name=="MUD") and car.linear_velocity.length()>(5 if loose else 2) and (car.rear_left.is_in_contact() or car.rear_right.is_in_contact())
    var motorcycle: bool = world.career.data.model == 5
    bike.visible = motorcycle
    car.get_node("Visual").visible = not motorcycle and world.career.data.model not in ([1,2,3,4,6] if "drive_hud" in world else [3,4,6])
    for wheel in ["FrontLeft","FrontRight","RearLeft","RearRight"]:
        car.get_node(wheel + "/Mesh").visible = not motorcycle and not (world.career.data.model in [1,3,4] and "drive_hud" in world)
