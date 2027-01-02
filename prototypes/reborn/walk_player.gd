extends CharacterBody3D
# Original articulated traveler, actual capsule collision and a layered outdoor outfit.
const Geometry=preload("res://vehicle_geometry.gd")
var world: Node3D
var active:=false
var motion_override:=false
var test_motion:=Vector2.ZERO
var touch_motion:=Vector2.ZERO
var avatar: Node3D
var legs: Array[Node3D]=[]
var arms: Array[Node3D]=[]
var knees: Array[Node3D]=[]
var elbows: Array[Node3D]=[]
var boots: Array[Node3D]=[]
var visual_parts:=0
var capsule: CapsuleShape3D
var step_phase:=0.0
var phone_pose:=0.0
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
    visual_parts+=1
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

func rounded(parent: Node3D,p: Vector3,dim: Vector3,m: Material,r: float=0.022) -> MeshInstance3D:
    return piece(parent,p,Geometry.rounded_box(dim,r),m)

func oval(parent: Node3D,p: Vector3,dim: Vector3,m: Material) -> MeshInstance3D:
    var mesh:=SphereMesh.new()
    mesh.radius=0.5
    mesh.height=1
    mesh.radial_segments=18
    mesh.rings=10
    var n:=piece(parent,p,mesh,m)
    n.scale=dim
    return n

func tapered(parent: Node3D,p: Vector3,top: float,bottom: float,height: float,depth: float,m: Material) -> MeshInstance3D:
    var mesh:=CylinderMesh.new()
    mesh.top_radius=top
    mesh.bottom_radius=bottom
    mesh.height=height
    mesh.radial_segments=16
    mesh.rings=2
    var n:=piece(parent,p,mesh,m)
    n.scale.z=depth
    return n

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
    var jacket:=mat(Color("#56715c"))
    var jacket_dark:=mat(Color("#344b3e"))
    var seam:=mat(Color("#81917a"))
    var cloth:=mat(Color("#394858"))
    var cloth_dark:=mat(Color("#2a3845"))
    var boot_mat:=mat(Color("#413b31"))
    var sole:=mat(Color("#242522"))
    var skin:=mat(Color("#b78f71"))
    var skin_shadow:=mat(Color("#9c7355"))
    var hat:=mat(Color("#817051"))
    var hair:=mat(Color("#312d26"))
    var eyes:=mat(Color("#2b2925"))
    var pack:=mat(Color("#79664b"))
    var strap:=mat(Color("#3d3c31"))
    # Shoulders, waist and pelvis follow a human silhouette rather than a box.
    tapered(avatar,Vector3(0,1.145,0),0.208,0.155,0.45,0.66,jacket)
    oval(avatar,Vector3(0,1.31,0),Vector3(0.435,0.27,0.28),jacket)
    oval(avatar,Vector3(0,0.875,0.005),Vector3(0.35,0.22,0.255),cloth)
    tapered(avatar,Vector3(0,0.966,0),0.161,0.166,0.066,0.70,jacket_dark)
    round_shape(avatar,Vector3(0,1.43,-0.004),0.066,0.165,skin)
    tapered(avatar,Vector3(0,1.407,0),0.092,0.112,0.10,0.84,jacket_dark)
    oval(avatar,Vector3(0,1.575,-0.018),Vector3(0.22,0.257,0.226),skin)
    oval(avatar,Vector3(0,1.625,0.025),Vector3(0.217,0.172,0.18),hair)
    oval(avatar,Vector3(0,1.565,-0.121),Vector3(0.042,0.052,0.052),skin)
    for side in [-1.0,1.0]:
        oval(avatar,Vector3(side*0.109,1.565,-0.002),Vector3(0.038,0.072,0.039),skin_shadow)
        oval(avatar,Vector3(side*0.047,1.601,-0.116),Vector3(0.034,0.016,0.015),eyes)
        rounded(avatar,Vector3(side*0.045,1.621,-0.111),Vector3(0.041,0.009,0.010),hair,0.003)
    rounded(avatar,Vector3(0,1.523,-0.119),Vector3(0.042,0.008,0.012),skin_shadow,0.003)
    var cap:=SphereMesh.new()
    cap.radius=0.5
    cap.height=1.0
    cap.radial_segments=24
    cap.rings=12
    var crown:=piece(avatar,Vector3(0,1.683,-0.005),cap,hat)
    crown.scale=Vector3(0.253,0.128,0.256)
    rounded(avatar,Vector3(0,1.638,-0.105),Vector3(0.24,0.032,0.22),hat,0.015)
    rounded(avatar,Vector3(0,1.644,0.108),Vector3(0.07,0.021,0.013),strap,0.006)
    # Zipper, drawcord, chest pocket and backpack harness.
    rounded(avatar,Vector3(0,1.171,-0.140),Vector3(0.012,0.43,0.012),jacket_dark,0.004)
    for i in range(11):
        rounded(avatar,Vector3(0,1.003+i*0.035,-0.148),Vector3(0.015,0.008,0.007),seam,0.002)
    rounded(avatar,Vector3(0.016,1.323,-0.152),Vector3(0.024,0.036,0.014),strap,0.005)
    rounded(avatar,Vector3(0.103,1.23,-0.127),Vector3(0.114,0.135,0.028),jacket_dark,0.012)
    rounded(avatar,Vector3(0.103,1.289,-0.144),Vector3(0.096,0.015,0.012),seam,0.004)
    rounded(avatar,Vector3(0,1.19,0.205),Vector3(0.315,0.46,0.235),pack,0.057)
    rounded(avatar,Vector3(0,1.145,0.329),Vector3(0.256,0.233,0.065),strap,0.027)
    rounded(avatar,Vector3(0,1.25,0.369),Vector3(0.205,0.015,0.01),seam,0.004)
    for side in [-1.0,1.0]:
        var shoulder:=rounded(avatar,Vector3(side*0.126,1.355,0.015),Vector3(0.064,0.069,0.263),strap,0.021)
        shoulder.rotation.x=-0.12
        rounded(avatar,Vector3(side*0.126,1.18,-0.119),Vector3(0.052,0.29,0.035),strap,0.014)
        rounded(avatar,Vector3(side*0.126,1.06,-0.145),Vector3(0.058,0.041,0.02),seam,0.008)
        rounded(avatar,Vector3(side*0.14,1.00,0.24),Vector3(0.074,0.17,0.17),strap,0.021)
        # Hip → thigh → knee → shin → boot.
        var leg:=Node3D.new()
        leg.position=Vector3(side*0.098,0.815,0)
        avatar.add_child(leg)
        tapered(leg,Vector3(0,-0.185,0),0.098,0.071,0.405,1.04,cloth)
        rounded(leg,Vector3(side*0.084,-0.17,0),Vector3(0.034,0.17,0.13),cloth_dark,0.011)
        var knee:=Node3D.new()
        knee.position.y=-0.39
        leg.add_child(knee)
        oval(knee,Vector3(0,-0.006,0),Vector3(0.145,0.14,0.16),cloth)
        tapered(knee,Vector3(0,-0.144,0.008),0.079,0.06,0.31,1.02,cloth_dark)
        var boot_node:=Node3D.new()
        boot_node.position=Vector3(0,-0.30,0)
        knee.add_child(boot_node)
        rounded(boot_node,Vector3(0,-0.044,-0.038),Vector3(0.151,0.16,0.254),boot_mat,0.036)
        rounded(boot_node,Vector3(0,-0.105,-0.04),Vector3(0.163,0.044,0.27),sole,0.013)
        for i in range(4):
            rounded(boot_node,Vector3(0,0.028,-0.027-i*0.028),Vector3(0.077,0.009,0.014),strap,0.003)
        knees.append(knee)
        boots.append(boot_node)
        legs.append(leg)
        # Shoulder → upper arm → elbow → forearm → glove-free hand.
        var arm:=Node3D.new()
        arm.position=Vector3(side*0.207,1.315,0)
        avatar.add_child(arm)
        arm.rotation.z=side*0.08
        tapered(arm,Vector3(0,-0.117,0),0.084,0.060,0.26,1.0,jacket)
        var elbow:=Node3D.new()
        elbow.position.y=-0.24
        arm.add_child(elbow)
        oval(elbow,Vector3(0,0,0),Vector3(0.133,0.127,0.133),jacket_dark)
        tapered(elbow,Vector3(0,-0.12,0),0.064,0.049,0.244,1.0,jacket)
        tapered(elbow,Vector3(0,-0.233,0),0.053,0.050,0.044,1.0,jacket_dark)
        oval(elbow,Vector3(0,-0.289,-0.006),Vector3(0.087,0.116,0.065),skin)
        oval(elbow,Vector3(-side*0.035,-0.277,-0.030),Vector3(0.028,0.055,0.035),skin)
        elbows.append(elbow)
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
    if is_instance_valid(world.touch_ui) and world.touch_ui.menu=="phone": return Vector2.ZERO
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
        var phase: float=step_phase+PI*i
        var knee_angle: float=maxf(0.0,sin(phase-0.8))*0.66*cmd.length()
        knees[i].rotation.x=lerpf(knees[i].rotation.x,knee_angle,minf(1.0,dt*14.0))
        boots[i].rotation.x=-legs[i].rotation.x*0.45-knees[i].rotation.x*0.45
        arms[i].rotation.x=-legs[i].rotation.x*0.66
        elbows[i].rotation.x=-0.16-maxf(0.0,-sin(phase))*0.38*cmd.length()
    if phone_pose>0.0:
        arms[1].rotation.x=lerpf(arms[1].rotation.x,-.62,phone_pose)
        elbows[1].rotation.x=lerpf(elbows[1].rotation.x,-1.22,phone_pose)
    avatar.position.y=lerpf(avatar.position.y,-0.028+absf(sin(step_phase))*0.042*cmd.length(),minf(1.0,dt*10.0))
    if global_position.y<-20.0:
        world.call_deferred("reset_immersion")
