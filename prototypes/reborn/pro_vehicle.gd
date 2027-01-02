extends RigidBody3D
const Powertrain=preload("res://pro_powertrain.gd")
const Surfaces=preload("res://drive_surfaces.gd")
const Visual=preload("res://pro_vehicle_visual.gd")
const RADIUS:=0.43
const REST:=0.59
const MIN_LENGTH:=0.21
const SPRING:=24500.0
const DAMPER:=3600.0
const MOUNTS:=[Vector3(-0.91,-0.10,-1.35),Vector3(0.91,-0.10,-1.35),Vector3(-0.91,-0.10,1.35),Vector3(0.91,-0.10,1.35)]
var world: Node3D
var wheel_radius:=RADIUS
var suspension_rest:=REST
var suspension_min:=MIN_LENGTH
var spring_rate:=SPRING
var damping_rate:=DAMPER
var mounts: Array[Vector3]=[]
var spawn_height:=1.04
var drive_front_only:=false
var torque_factor:=1.0
var grip_factor:=1.0
var load_max:=12500.0
var hull_node: CollisionShape3D
var body_width:=0.85
var body_length:=2.05
var body_top:=1.12
var body_bottom:=-0.46
var model: Node3D
var powertrain=Powertrain.new()
var low_range:=false
var control_enabled:=true
var override_controls:=false
var test_controls:=Vector3.ZERO
var surface: Dictionary={}
var heading: float:
    get:
        var f:=forward()
        return atan2(-f.x,-f.z)
var compression: Array[float]=[0.0,0.0,0.0,0.0]
var wheel_load: Array[float]=[0.0,0.0,0.0,0.0]
var wheel_length: Array[float]=[REST,REST,REST,REST]
var wheel_roll: Array[float]=[0.0,0.0,0.0,0.0]
var wheel_grip: Array[float]=[0.0,0.0,0.0,0.0]
var local_wheel: Array[Vector3]=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
var grounded_wheels:=0
var steer_angle:=0.0
var improved_suspension:=false
var antiroll_stiffness:=2200.0
var antiroll_force: Array[float]=[0.0,0.0]
var wheel_steer: Array[float]=[0.0,0.0,0.0,0.0]
var bump_force: Array[float]=[0.0,0.0,0.0,0.0]
var pending_reset:=false
var reset_transform:=Transform3D.IDENTITY
var last_impact:=false
var lights_on:=false

func setup(owner_world: Node3D) -> void:
    world=owner_world
    name="Trail4x4Pro"
    mass=1540.0
    collision_layer=4
    collision_mask=3
    center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
    center_of_mass=Vector3(0,-0.02,0.05)
    angular_damp=1.15
    linear_damp=0.08
    can_sleep=false
    continuous_cd=true
    contact_monitor=true
    max_contacts_reported=8
    physics_material_override=PhysicsMaterial.new()
    physics_material_override.friction=0.40
    physics_material_override.bounce=0.04
    set_meta("origin_ground_offset",0.94)
    mounts.assign(MOUNTS)
    hull_node=CollisionShape3D.new()
    add_child(hull_node)
    rebuild_hull()
    model=Visual.new()
    add_child(model)
    model.build()

func rebuild_hull() -> void:
    var shape:=ConvexPolygonShape3D.new()
    var points:=PackedVector3Array()
    for x in [-body_width,body_width]:
        for z in [-1.35,1.35]:
            points.append(Vector3(x,body_bottom,z*body_length/2.05))
        for z in [-body_length,body_length]:
            points.append(Vector3(x,-0.18,z))
            points.append(Vector3(x,0.43,z))
    for x in [-body_width*0.87,body_width*0.87]:
        for z in [-0.65,1.73]:
            points.append(Vector3(x,body_top,z*body_length/2.05))
    shape.points=points
    hull_node.shape=shape

func place_at(x: float,z: float,yaw_angle: float) -> void:
    var n: Vector3=world.surface_normal(x,z,1.2)
    # Spawn oriented to terrain (bounded tilt), rather than drop from a cliff.
    n=Vector3.UP.lerp(n,0.85).normalized()
    var f:=Vector3(-sin(yaw_angle),0,-cos(yaw_angle))
    f=(f-n*f.dot(n)).normalized()
    var right:=f.cross(n).normalized()
    reset_transform=Transform3D(Basis(right,n,-f),Vector3(x,world.surface_height(x,z)+spawn_height,z))
    global_transform=reset_transform
    linear_velocity=Vector3.ZERO
    angular_velocity=Vector3.ZERO
    pending_reset=true
    powertrain.reset()
    steer_angle=0.0
    for i in range(4):
        wheel_length[i]=suspension_rest-0.14
        wheel_roll[i]=0.0
        compression[i]=0.14
        wheel_load[i]=0.0
        local_wheel[i]=mounts[i]-Vector3.UP*wheel_length[i]
    surface=Surfaces.sample(world,global_position)
    reset_physics_interpolation()
    model.update_pose(local_wheel,wheel_roll,0.0,powertrain.rpm,0.0,powertrain.gear_label(),lights_on,false)

func forward() -> Vector3:
    var v: Vector3=-global_basis.z
    return Vector3(v.x,0,v.z).normalized()

func speed_kph() -> float:
    return Vector2(linear_velocity.x,linear_velocity.z).length()*3.6

func controls() -> Vector3:
    if not control_enabled:
        return Vector3(0,0,1)
    if override_controls:
        return test_controls
    return Vector3(
        float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S)),
        float(Input.is_physical_key_pressed(KEY_A))-float(Input.is_physical_key_pressed(KEY_D)),
        float(Input.is_physical_key_pressed(KEY_SPACE))
    )

func ackermann_angle(angle: float,i: int) -> float:
    if i>=2: return 0.0
    if not improved_suspension or absf(angle)<.001: return angle
    var wheelbase:=absf(mounts[2].z-mounts[0].z)
    var half_track:=absf(mounts[0].x)
    var turn_radius:=wheelbase/tan(absf(angle))
    var inner: bool=(mounts[i].x<0.0)==(angle>0.0)
    return signf(angle)*minf(.65,atan(wheelbase/maxf(.25,turn_radius+(-half_track if inner else half_track))))

func bump_stop(compress: float) -> float:
    if not improved_suspension: return 0.0
    var travel:=suspension_rest-suspension_min
    var bump:=maxf(0.0,compress-travel*.76)
    return minf(3000.0,bump*bump*90000.0)

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
    if pending_reset:
        state.transform=reset_transform
        state.linear_velocity=Vector3.ZERO
        state.angular_velocity=Vector3.ZERO
        pending_reset=false
    var dt:=state.step
    var tr:=state.transform
    var up:=tr.basis.y.normalized()
    var f: Vector3=-tr.basis.z.normalized()
    var cmd:=controls()
    var throttle:=clampf(cmd.x,-1.0,1.0)
    var signed_speed:=state.linear_velocity.dot(f)
    var brake:=cmd.z>0.5 or (throttle*signed_speed<-0.65)
    var park:=brake or (absf(throttle)<0.04 and absf(signed_speed)<0.35)
    surface=Surfaces.sample(world,tr.origin)
    var depth: float=surface.depth
    var max_steer:=lerpf(0.54,0.19,clampf(absf(signed_speed)/19.0,0.0,1.0))
    steer_angle=move_toward(steer_angle,clampf(cmd.y,-1.0,1.0)*max_steer,dt*2.5)
    var total_torque: float=powertrain.update(dt,signed_speed,0.0 if brake else throttle,low_range,depth)
    grounded_wheels=0
    last_impact=state.get_contact_count()>0
    var space:=state.get_space_state()
    for i in range(4):
        var mount: Vector3=tr*mounts[i]
        var query:=PhysicsRayQueryParameters3D.create(mount,mount-up*(suspension_rest+wheel_radius),1)
        query.exclude=[get_rid()]
        var hit:=space.intersect_ray(query)
        var length:=suspension_rest
        wheel_load[i]=0.0
        compression[i]=0.0
        wheel_grip[i]=0.0
        wheel_steer[i]=ackermann_angle(steer_angle,i)
        bump_force[i]=0.0
        if not hit.is_empty() and up.dot(hit.normal)>0.20:
            grounded_wheels+=1
            var point: Vector3=hit.position
            var normal: Vector3=hit.normal.normalized()
            length=clampf(mount.distance_to(point)-wheel_radius,suspension_min,suspension_rest)
            var compress:=suspension_rest-length
            var mount_offset:=mount-tr.origin
            var velocity_at_mount:=state.linear_velocity+state.angular_velocity.cross(mount_offset)
            bump_force[i]=bump_stop(compress)
            var load_force:=clampf(compress*spring_rate+bump_force[i]-velocity_at_mount.dot(up)*damping_rate,0.0,load_max)
            compression[i]=compress
            wheel_load[i]=load_force
            state.apply_force(up*load_force,mount_offset)
            var wheel_forward:=f
            if i<2:
                wheel_forward=wheel_forward.rotated(up,wheel_steer[i])
            wheel_forward=(wheel_forward-normal*wheel_forward.dot(normal)).normalized()
            var wheel_right:=wheel_forward.cross(normal).normalized()
            var contact_offset:=point-tr.origin
            var contact_velocity:=state.linear_velocity+state.angular_velocity.cross(contact_offset)
            var long_speed:=contact_velocity.dot(wheel_forward)
            var lat_speed:=contact_velocity.dot(wheel_right)
            var sample: Dictionary=Surfaces.sample(world,point)
            var grip: float=sample.grip*grip_factor
            wheel_grip[i]=grip
            var drag:=55.0+absf(long_speed)*(24.0+float(sample.drag)*15.0+float(sample.depth)*380.0)
            var drive_force:=total_torque*torque_factor/((2.0 if drive_front_only else 4.0)*wheel_radius)*lerpf(0.65,1.0,grip)
            if drive_front_only and i>=2: drive_force=0.0
            var longitudinal:=drive_force-clampf(long_speed*1200.0,-drag,drag)
            if park:
                # Strong longitudinal brake and a low-speed static hold approximation.
                longitudinal=-long_speed*(5200.0 if brake else 3600.0)
                if absf(long_speed)<0.3:
                    longitudinal+=Vector3.UP.dot(wheel_forward)*mass*9.8/4.0
            var lateral: float=-lat_speed*2700.0
            var traction:=wheel_forward*longitudinal+wheel_right*lateral
            traction=traction.limit_length(load_force*grip)
            state.apply_force(traction,contact_offset)
            wheel_roll[i]=fposmod(wheel_roll[i]-long_speed/wheel_radius*dt,TAU)
        else:
            wheel_roll[i]=fposmod(wheel_roll[i]-signed_speed/wheel_radius*dt,TAU)
        wheel_length[i]=length
        local_wheel[i]=mounts[i]-Vector3.UP*length
    # Linked axle anti-roll: push up on the compressed side, down on the
    # extended side. Limit by available contact load; do nothing with an airborne tire.
    for axle in range(2):
        antiroll_force[axle]=0.0
        var left:=axle*2
        var right:=left+1
        if improved_suspension and wheel_load[left]>0.0 and wheel_load[right]>0.0:
            var force:=clampf((compression[left]-compression[right])*antiroll_stiffness,-minf(850.0,wheel_load[left]*.35),minf(850.0,wheel_load[right]*.35))
            antiroll_force[axle]=force
            state.apply_force(up*force,tr.basis*mounts[left])
            state.apply_force(-up*force,tr.basis*mounts[right])
    # Body aero/wading drag beyond individual tire forces.
    state.apply_central_force(-state.linear_velocity*(18.0+state.linear_velocity.length()*7.0+depth*depth*520.0))

func _physics_process(_dt: float) -> void:
    if model==null:
        return
    model.update_pose(local_wheel,wheel_roll,steer_angle,powertrain.rpm,speed_kph(),powertrain.gear_label(),lights_on,controls().z>0.5)
    if improved_suspension:
        for i in range(2): model.wheels[i].rotation.y=wheel_steer[i]
    if global_position.y < -30.0:
        world.call_deferred("respawn_vehicle")
