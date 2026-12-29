extends Node3D

var stars := MultiMeshInstance3D.new()
var bow_wave:Array[CPUParticles3D]=[]
var plumes:Array[CPUParticles3D]=[]
var mud_drop:SphereMesh
var wet_mask:=0
var rut_mask:=0
var water_drop:SphereMesh
var dry_drop:BoxMesh
var spray := CPUParticles3D.new()
var mud := StandardMaterial3D.new()
var water := StandardMaterial3D.new()
var dust:=StandardMaterial3D.new()
var bike := Node3D.new()

const TRACK_COUNT := 160
var tracks := MultiMeshInstance3D.new()
var next_mark := 0
var previous := [Vector3.INF, Vector3.INF]

func setup_tracks() -> void:
    var strip := PlaneMesh.new()
    strip.size = Vector2(0.205,1)
    var earth := StandardMaterial3D.new()
    earth.vertex_color_use_as_albedo = true
    earth.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    # Shared tread texture for the entire fixed-size track pool.
    var tread:=Image.create(32,64,true,Image.FORMAT_RGBA8)
    for x in 32:
        var edge:=absf(x-15.5)
        for y in 64:
            var groove:=posmod(y-roundi(edge*.62),16)<4 or absf(edge-6.)<1.
            var alpha:float=(.37 if groove else 1.)*(1.-smoothstep(13.,16.,edge))
            tread.set_pixel(x,y,Color(1,1,1,alpha))
    tread.generate_mipmaps()
    earth.albedo_texture=ImageTexture.create_from_image(tread)
    strip.material = earth
    tracks.multimesh = MultiMesh.new()
    tracks.multimesh.transform_format = MultiMesh.TRANSFORM_3D
    tracks.multimesh.use_colors=true
    tracks.multimesh.mesh = strip
    tracks.multimesh.instance_count = TRACK_COUNT
    tracks.multimesh.visible_instance_count = 0
    tracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(tracks)

func mark_tyre(index: int, contact: Vector3, normal: Vector3, snowy:=false, rut:=0.0) -> void:
    if not snowy and preload("res://scripts/world/surfaces/surface_profile.gd").paved(contact.x,contact.z):
        previous[index] = Vector3.INF
        return
    var start: Vector3 = previous[index]
    var span := contact-start
    if span.length() < 0.35: return
    previous[index] = contact
    if not start.is_finite() or span.length() > 2.5: return
    var right := normal.cross(span).normalized()
    if right.is_zero_approx(): return
    var frame := Basis(right,span.normalized().cross(right),span)
    var center := (start+contact)*0.5 + normal*0.023
    var pool := tracks.multimesh
    pool.set_instance_color(next_mark,Color(0.37,0.52,0.66,0.59) if snowy else Color(0.15,0.095,0.06,0.43+0.44*rut))
    pool.set_instance_transform(next_mark, Transform3D(frame,center))
    next_mark = (next_mark+1) % TRACK_COUNT
    if pool.visible_instance_count < TRACK_COUNT:
        pool.visible_instance_count += 1

func setup(world) -> void:
    setup_tracks()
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
    water.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    water.albedo_color=Color(.71,.87,.96,.68)
    water.roughness=.19
    var droplet:=SphereMesh.new()
    droplet.radius=.041
    droplet.height=.115
    droplet.radial_segments=5
    droplet.rings=2
    droplet.material=water
    water_drop=droplet
    dry_drop=drop
    if world.terrain.trip_road:
        var puff:=SphereMesh.new()
        puff.radius=.11
        puff.height=.19
        puff.radial_segments=6
        puff.rings=3
        puff.material=dust
        for i in 2:
            var plume:=spray.duplicate() as CPUParticles3D
            plume.mesh=puff
            plume.amount=16
            plume.lifetime=.79
            plume.gravity=Vector3(.24,.25,.08)
            plume.initial_velocity_min=.4
            plume.initial_velocity_max=1.3
            var fade:=Gradient.new()
            fade.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0)])
            plume.color_ramp=fade
            add_child(plume)
            plumes.append(plume)
        dust.vertex_color_use_as_albedo=true
        mud_drop=water_drop.duplicate()
        mud_drop.material=mud
        for side in 4:
            var foam:=spray.duplicate() as CPUParticles3D
            foam.mesh=water_drop
            foam.mesh.material=water
            foam.amount=12
            foam.spread=32
            foam.lifetime=0.36
            foam.scale_amount_min=0.26
            foam.scale_amount_max=0.84
            add_child(foam)
            bow_wave.append(foam)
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

# Update at frame rate, independent of the slower map and weather refresh.
func ford_contact(world) -> void:
    var car=world.vehicle
    var terrain=world.terrain
    var had_wake:=wet_mask!=0
    var positions:=PackedVector3Array()
    wet_mask=0
    rut_mask=0
    var velocity:Vector3=car.linear_velocity
    velocity.y=0
    var speed:=velocity.length()
    var enabled:=not bool(Settings.values.performance_mode) and speed>1.2
    var wheels:=[car.front_left,car.front_right,car.rear_left,car.rear_right]
    for i in 4:
        var wheel:VehicleWheel3D=wheels[i]
        var jet:=bow_wave[i]
        var strength:=0.
        var point:=Vector3.ZERO
        var muddy:=false
        if enabled and wheel.is_in_contact():
            point=wheel.get_contact_point()
            var depth:float=terrain.SurfaceProfile.water_depth(point)
            if depth>.025 and car.water_depth>0.:
                wet_mask|=1<<i
                strength=smoothstep(.025,.38,depth)*smoothstep(1.2,9.,speed)
            elif depth==0 and car.road_wet>.25 and car.road_snow<.2 and car.road_ice<.3:
                strength=terrain.rut_water(point.x,point.z)*smoothstep(1.2,9.,speed)
                muddy=strength>.04
                if not muddy: strength=0.
                if muddy: rut_mask|=1<<i
        positions.append(Vector3(point.x,point.z,strength))
        jet.emitting=strength>0 or muddy
        if not jet.emitting: continue
        var drop:=mud_drop if muddy else water_drop
        if jet.mesh!=drop: jet.mesh=drop
        var outward:Vector3=car.basis.x*signf(wheel.position.x)
        jet.global_position=point+outward*.15+Vector3.UP*(.05 if muddy else minf(.65,terrain.SurfaceProfile.water_depth(point)))
        jet.direction=(Vector3.UP+outward*.84-velocity.normalized()*.72).normalized()
        jet.initial_velocity_min=1. if muddy else 2.
        jet.initial_velocity_max=1.6+2.*strength if muddy else 3.+4.*strength
    if wet_mask==0:
        if had_wake: terrain.ford_water.set_shader_parameter("active_wake",false)
        return
    terrain.ford_water.set_shader_parameter("tyres",positions)
    terrain.ford_water.set_shader_parameter("motion",Vector2(velocity.x,velocity.z).normalized())
    terrain.ford_water.set_shader_parameter("active_wake",wet_mask!=0)

func update(world, detailed: bool) -> void:
    var car = world.vehicle
    var p: Vector3 = car.position
    stars.visible = detailed and (world.sun_time < 0.21 or world.sun_time > 0.79)
    stars.position = world.actor().position
    var wet:bool = car.water_depth>0.025
    var snow:bool = car.road_snow>0.6 and not wet
    dust.albedo_color=Color(0.88,0.94,1.0,0.62) if snow else Color(0.65,0.51,0.33,0.38)
    var speed:float=car.linear_velocity.length()
    var wake:float=smoothstep(0.0,0.45,car.water_depth)*smoothstep(0.0,12.0,speed)
    var travel:float=signf(car.linear_velocity.dot(car.basis.z))
    spray.position = p - car.basis.z * (1.5*travel if wet else 1.5)
    spray.initial_velocity_max=4.0+3.0*wake
    spray.direction=(Vector3.UP-car.basis.z*travel*wake).normalized()
    var loose:bool=snow or not wet and car.surface_name in ["DIRT","SAND"] and not preload("res://scripts/world/surfaces/surface_profile.gd").paved(p.x,p.z) and world.life.weather()==0
    var target:Mesh=water_drop if wet else dry_drop
    if spray.mesh!=target: spray.mesh=target
    if not wet: dry_drop.material=dust if loose else mud
    spray.scale_amount_min=1.6 if loose else 0.5
    spray.scale_amount_max=3.2 if loose else 1.2
    spray.gravity=Vector3(0.52,0.15,0.08) if loose else Vector3.DOWN*9.8
    var spin:float=car.ground_slip(car.linear_velocity.length()).y
    spray.emitting=detailed and not (world.terrain.trip_road and wet) and (wet or loose or car.surface_name=="MUD") and maxf(car.linear_velocity.length(),spin)>(5 if loose else 2) and (car.rear_left.is_in_contact() or car.rear_right.is_in_contact())
    if world.terrain.trip_road:
        var trail:=p.x< -26. and p.x> -457. and absf(p.z-world.terrain.trip_center(p.x))<3.
        if trail and not snow: spray.emitting=false
        for i in plumes.size():
            var tyre:VehicleWheel3D=car.rear_left if i==0 else car.rear_right
            var plume:=plumes[i]
            plume.emitting=detailed and trail and not wet and not snow and car.road_wet<.2 and car.road_ice<.3 and speed>4. and tyre.is_in_contact() and not world.terrain.SurfaceProfile.paved(p.x,p.z)
            if plume.emitting:
                plume.global_position=tyre.get_contact_point()+Vector3.UP*.13
                plume.direction=(Vector3.UP-car.basis.z*travel).normalized()
                plume.scale_amount_max=1.3+2.2*smoothstep(4.,17.,speed)
    var motorcycle: bool = world.career.data.model == 5
    tracks.visible = detailed
    for i in 2:
        var hub: VehicleWheel3D = car.rear_left if i==0 else car.rear_right
        if detailed and not motorcycle and not wet and hub.is_in_contact() and (snow or car.surface_name in ["MUD","DIRT","SAND","GRASS"]):
            mark_tyre(i,hub.get_contact_point(),hub.get_contact_normal(),snow,car.sinkage)
        else:
            previous[i] = Vector3.INF
    bike.visible = motorcycle
    car.get_node("Visual").visible = not motorcycle and world.career.data.model not in ([0,1,2,3,4,6] if "drive_hud" in world else [3,4,6])
    for wheel in ["FrontLeft","FrontRight","RearLeft","RearRight"]:
        car.get_node(wheel + "/Mesh").visible = not motorcycle and not (world.career.data.model in [1,3,4] and "drive_hud" in world)
