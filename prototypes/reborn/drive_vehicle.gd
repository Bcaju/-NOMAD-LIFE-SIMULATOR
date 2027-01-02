extends CharacterBody3D
const Surfaces = preload("res://drive_surfaces.gd")
const Visual = preload("res://drive_vehicle_visual.gd")
const WHEEL_RADIUS := 0.43
var world: Node3D
var model: Node3D
var heading := 0.0
var planar := Vector3.ZERO
var low_range := false
var control_enabled := true
var surface: Dictionary = {}
var wheel_roll := 0.0
var steer_visual := 0.0
var override_controls := false
var test_controls := Vector3.ZERO
var distance_travelled := 0.0
var last_impact := false

func setup(owner_world: Node3D) -> void:
    world=owner_world
    name="Trail4x4"
    collision_layer=4
    collision_mask=3
    floor_max_angle=deg_to_rad(36.0)
    floor_snap_length=0.62
    floor_stop_on_slope=true
    max_slides=6
    safe_margin=0.025
    # Chamfered underside helps the prototype traverse ruts instead of snagging corners.
    var shape := ConvexPolygonShape3D.new()
    var points := PackedVector3Array()
    for x in [-0.91,0.91]:
        for z in [-1.35,1.35]:
            points.append(Vector3(x,0.025,z))
        for z in [-2.04,2.04]:
            points.append(Vector3(x,0.45,z))
            points.append(Vector3(x,1.62,z))
    shape.points=points
    var collider := CollisionShape3D.new()
    collider.shape=shape
    add_child(collider)
    model=Visual.new()
    add_child(model)
    model.build()

func place_at(x: float,z: float,yaw_angle: float) -> void:
    heading=yaw_angle
    rotation=Vector3(0,heading,0)
    global_position=Vector3(x,world.surface_height(x,z)+0.20,z)
    velocity=Vector3.ZERO
    planar=Vector3.ZERO
    wheel_roll=0.0
    steer_visual=0.0
    last_impact=false
    surface=Surfaces.sample(world,global_position)
    reset_physics_interpolation()
    model.reset_pose()

func forward() -> Vector3:
    return Vector3(-sin(heading),0,-cos(heading))

func speed_kph() -> float:
    return planar.length()*3.6

func _physics_process(delta: float) -> void:
    var controls := Vector3.ZERO
    if control_enabled:
        if override_controls:
            controls=test_controls
        else:
            controls=Vector3(
                float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S)),
                float(Input.is_physical_key_pressed(KEY_A))-float(Input.is_physical_key_pressed(KEY_D)),
                float(Input.is_physical_key_pressed(KEY_SPACE))
            )
    simulate(delta,clampf(controls.x,-1,1),clampf(controls.y,-1,1),controls.z>0.5)

func simulate(dt: float,throttle: float,steer: float,brake: bool) -> void:
    surface=Surfaces.sample(world,global_position)
    var grip: float=surface.grip
    var depth: float=surface.depth
    var grounded := is_on_floor()
    var signed_speed := planar.dot(forward())
    # Steering follows travel direction; reduced at high speed and on slippery ground.
    if grounded:
        var steering_rate := lerpf(1.35,0.48,clampf(absf(signed_speed)/18.0,0.0,1.0))
        heading += steer*steering_rate*grip*clampf(absf(signed_speed)/2.4,0.0,1.0)*signf(signed_speed)*dt
    rotation.y=heading
    var f := forward()
    var longitudinal := planar.dot(f)
    var lateral := planar-f*longitudinal
    if grounded:
        var limit := 7.2 if low_range else 20.0
        var acceleration := 7.0 if low_range else 4.7
        var wading := 1.0-smoothstep(0.12,1.1,depth)*0.86
        var target := throttle*(limit if throttle>=0.0 else 5.0)*wading
        if brake:
            longitudinal=move_toward(longitudinal,0.0,10.0*grip*dt)
        elif absf(throttle)>0.05:
            longitudinal=move_toward(longitudinal,target,acceleration*grip*wading*dt)
        else:
            longitudinal=move_toward(longitudinal,0.0,float(surface.drag)*dt)
        if depth>0.04:
            longitudinal=move_toward(longitudinal,0.0,depth*2.4*dt)
        # Downhill gravity reduces climbing power and increases descent speed.
        var normal: Vector3=world.surface_normal(global_position.x,global_position.z,0.75)
        if not brake and (absf(throttle)>0.05 or absf(longitudinal)>0.2):
            longitudinal+=normal.dot(f)*8.0*dt
        lateral=lateral.move_toward(Vector3.ZERO,grip*(11.0 if brake else 6.4)*dt)
        planar=f*clampf(longitudinal,-6.0,23.0)+lateral
        velocity.y=-1.0
    else:
        velocity.y=maxf(velocity.y-18.0*dt,-35.0)
    velocity.x=planar.x
    velocity.z=planar.z
    var previous := global_position
    move_and_slide()
    last_impact=false
    for i in range(get_slide_collision_count()):
        var hit := get_slide_collision(i)
        var collider := hit.get_collider() as CollisionObject3D
        if collider!=null and collider.collision_layer==2:
            last_impact=true
            break
    if last_impact:
        planar=Vector3(velocity.x,0,velocity.z)*0.45
    else:
        planar=Vector3(velocity.x,0,velocity.z)
    var displacement := global_position-previous
    distance_travelled+=Vector2(displacement.x,displacement.z).length()
    wheel_roll=fposmod(wheel_roll-displacement.dot(f)/WHEEL_RADIUS,TAU)
    steer_visual=lerpf(steer_visual,steer*0.43,minf(dt*9.0,1.0))
    var normal_local: Vector3 = Basis(Vector3.UP,-heading)*world.surface_normal(global_position.x,global_position.z,0.9)
    model.pose(normal_local,wheel_roll,steer_visual,dt,world,is_on_floor())
    if global_position.y < -30.0:
        world.respawn_vehicle()
