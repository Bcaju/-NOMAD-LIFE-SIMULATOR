extends CharacterBody3D
# Original stylised traveler, with actual capsule collision and animated limbs.
var world: Node3D
var active:=false
var motion_override:=false
var test_motion:=Vector2.ZERO
var touch_motion:=Vector2.ZERO
var avatar: Node3D
var legs: Array[Node3D]=[]
var arms: Array[Node3D]=[]
var capsule: CapsuleShape3D
var step_phase:=0.0
const HEIGHT:=1.75
const RADIUS:=0.28

func mat(c: Color) -> StandardMaterial3D:
    var m:=StandardMaterial3D.new()
    m.albedo_color=c
    m.roughness=0.88
    return m

func piece(parent: Node3D,p: Vector3,mesh: Mesh,m: Material) -> MeshInstance3D:
    var node:=MeshInstance3D.new()
    node.mesh=mesh
    node.position=p
    node.material_override=m
    parent.add_child(node)
    return node

func block(parent: Node3D,p: Vector3,dimensions: Vector3,m: Material) -> MeshInstance3D:
    var mesh:=BoxMesh.new()
    mesh.size=dimensions
    return piece(parent,p,mesh,m)

func round_shape(parent: Node3D,p: Vector3,radius: float,height: float,m: Material) -> MeshInstance3D:
    var mesh:=CapsuleMesh.new()
    mesh.radius=radius
    mesh.height=height
    mesh.radial_segments=12
    mesh.rings=5
    return piece(parent,p,mesh,m)

func setup(owner_world: Node3D) -> void:
    world=owner_world
    name="Traveler"
    collision_layer=8
    collision_mask=7
    floor_snap_length=0.30
    floor_max_angle=deg_to_rad(45)
    capsule=CapsuleShape3D.new()
    capsule.height=HEIGHT
    capsule.radius=RADIUS
    var shape:=CollisionShape3D.new()
    shape.shape=capsule
    shape.position.y=HEIGHT*0.5
    add_child(shape)
    avatar=Node3D.new()
    add_child(avatar)
    var jacket:=mat(Color("#577263"))
    var cloth:=mat(Color("#333d46"))
    var boots:=mat(Color("#292b29"))
    var skin:=mat(Color("#bf916b"))
    var hat:=mat(Color("#6b5b41"))
    block(avatar,Vector3(0,1.11,0),Vector3(0.43,0.57,0.26),jacket)
    block(avatar,Vector3(0,0.84,0),Vector3(0.38,0.14,0.24),cloth)
    round_shape(avatar,Vector3(0,1.57,-0.015),0.118,0.26,skin)
    var cap:=CylinderMesh.new()
    cap.top_radius=0.137
    cap.bottom_radius=0.137
    cap.height=0.10
    cap.radial_segments=16
    piece(avatar,Vector3(0,1.70,-0.01),cap,hat)
    block(avatar,Vector3(0,1.64,-0.14),Vector3(0.25,0.035,0.18),hat)
    block(avatar,Vector3(0,1.15,0.18),Vector3(0.32,0.42,0.16),cloth)
    for side in [-1.0,1.0]:
        var leg:=Node3D.new()
        leg.position=Vector3(side*0.105,0.80,0)
        avatar.add_child(leg)
        block(leg,Vector3(0,-0.32,0),Vector3(0.17,0.61,0.19),cloth)
        block(leg,Vector3(0,-0.69,-0.037),Vector3(0.19,0.16,0.30),boots)
        legs.append(leg)
        var arm:=Node3D.new()
        arm.position=Vector3(side*0.27,1.35,0)
        avatar.add_child(arm)
        round_shape(arm,Vector3(0,-0.22,0),0.075,0.48,jacket)
        round_shape(arm,Vector3(0,-0.48,0),0.057,0.14,skin)
        arms.append(arm)
    set_active(false)

func set_active(enabled: bool) -> void:
    active=enabled
    visible=enabled
    collision_layer=8 if enabled else 0
    collision_mask=7 if enabled else 0
    velocity=Vector3.ZERO
    touch_motion=Vector2.ZERO

func motion() -> Vector2:
    if motion_override:
        return test_motion.limit_length(1.0)
    var keys:=Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),
        float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S)))
    return (keys+touch_motion).limit_length(1.0)

func _physics_process(dt: float) -> void:
    if not active:
        return
    var cmd:=motion()
    var yaw: float=world.walk_yaw
    var f:=Vector3(-sin(yaw),0,-cos(yaw))
    var right:=Vector3(cos(yaw),0,-sin(yaw))
    var move:=f*cmd.y+right*cmd.x
    velocity.x=move.x*3.0
    velocity.z=move.z*3.0
    velocity.y=-0.9 if is_on_floor() else maxf(-20.0,velocity.y-18.0*dt)
    move_and_slide()
    if move.length()>0.03:
        var angle:=atan2(-move.x,-move.z)
        avatar.rotation.y=lerp_angle(avatar.rotation.y,angle,minf(1.0,dt*12.0))
        step_phase=fposmod(step_phase+dt*9.0*cmd.length(),TAU)
    for i in range(2):
        var target: float=sin(step_phase+PI*i)*0.59*cmd.length()
        legs[i].rotation.x=lerpf(legs[i].rotation.x,target,minf(1.0,dt*12.0))
        arms[i].rotation.x=-legs[i].rotation.x*0.68
    if global_position.y<-20.0:
        world.call_deferred("reset_immersion")
