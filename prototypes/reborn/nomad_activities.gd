extends Node3D
# On-world jobs: a road delivery plus a small flock guided on foot.
var world: Node3D
var economy: RefCounted
var kind: String=""
var stage:=0
var notice: String=""
var pickup:=Vector2.ZERO
var dropoff:=Vector2.ZERO
var pasture:=Vector2.ZERO
var corral:=Vector2.ZERO
var sheep: Array[Node3D]=[]
var flock_origins: Array[Vector2]=[]
var cargo: Node3D
var marker: Node3D
var beacon: Label3D
var materials: Dictionary={}
var unit_box:=BoxMesh.new()
var unit_sphere:=SphereMesh.new()
const FLOCK:=6
const DELIVERY_RADIUS:=11.0
const HERD_RADIUS:=9.0

func setup(owner_world: Node3D,model: RefCounted) -> void:
    world=owner_world
    economy=model
    unit_box.size=Vector3.ONE
    unit_sphere.radius=0.5
    unit_sphere.height=1.0
    unit_sphere.radial_segments=10
    unit_sphere.rings=6
    pickup=Vector2(world.road_x(86.0),86.0)
    dropoff=Vector2(world.road_x(-155.0),-155.0)
    pasture=Vector2(world.road_x(111.0)+20.0,111.0)
    corral=Vector2(world.road_x(143.0)+23.0,143.0)
    build_sheep()
    build_corral()
    build_site(pickup,"CARGO PICKUP",Color("#e3b86a"))
    build_site(dropoff,"DELIVERY",Color("#e3b86a"))
    build_site(pasture,"PASTURE",Color("#72dfaf"))
    build_site(corral,"CORRAL",Color("#72dfaf"))
    marker=Node3D.new()
    add_child(marker)
    var ring:=MeshInstance3D.new()
    var torus:=TorusMesh.new()
    torus.inner_radius=1.2
    torus.outer_radius=1.35
    torus.rings=24
    torus.ring_segments=8
    ring.mesh=torus
    var mat:=StandardMaterial3D.new()
    mat.albedo_color=Color("#e8c65e")
    mat.emission_enabled=true
    mat.emission=Color("#8a6a28")
    ring.material_override=mat
    ring.position.y=0.16
    marker.add_child(ring)
    beacon=Label3D.new()
    beacon.text="JOB"
    beacon.position.y=2.1
    beacon.font_size=44
    beacon.pixel_size=0.011
    beacon.billboard=BaseMaterial3D.BILLBOARD_ENABLED
    beacon.outline_size=8
    beacon.modulate=Color("#ffda75")
    marker.add_child(beacon)
    marker.hide()
    cargo=Node3D.new()
    world.vehicle.model.shell.add_child(cargo)
    cargo.position=Vector3(0,2.26,0.55)
    box_mesh(cargo,Vector3(0,0.15,0),Vector3(0.92,0.30,0.62),Color("#9c7244"))
    for x in [-0.28,0.28]:
        box_mesh(cargo,Vector3(x,0.31,0),Vector3(0.065,0.035,0.67),Color("#233033"))
    cargo.hide()

func ground(p: Vector2) -> Vector3:
    return Vector3(p.x,world.surface_height(p.x,p.y)+0.025,p.y)

func material(col: Color) -> StandardMaterial3D:
    if materials.has(col): return materials[col]
    var m:=StandardMaterial3D.new()
    m.albedo_color=col
    m.roughness=0.92
    materials[col]=m
    return m

func box_mesh(parent: Node3D,p: Vector3,size: Vector3,col: Color) -> MeshInstance3D:
    var n:=MeshInstance3D.new()
    n.mesh=unit_box
    n.scale=size
    n.material_override=material(col)
    parent.add_child(n)
    n.position=p
    return n

func ellipsoid(parent: Node3D,p: Vector3,size: Vector3,col: Color) -> MeshInstance3D:
    var n:=MeshInstance3D.new()
    n.mesh=unit_sphere
    n.scale=size
    n.material_override=material(col)
    parent.add_child(n)
    n.position=p
    return n

func build_sheep() -> void:
    for i in range(FLOCK):
        var animal:=Node3D.new()
        animal.name="Sheep%d"%i
        add_child(animal)
        var wool:=Color("#e4e0cc").lerp(Color("#bcae91"),float(i%3)/4.0)
        var face:=Color("#655a4e") if i%2==0 else Color("#9a8975")
        ellipsoid(animal,Vector3(0,0.62,0),Vector3(0.72,0.67,1.12),wool)
        ellipsoid(animal,Vector3(0,0.81,-0.50),Vector3(0.38,0.44,0.43),wool)
        ellipsoid(animal,Vector3(0,0.75,-0.71),Vector3(0.29,0.31,0.38),face)
        for side in [-1.0,1.0]:
            ellipsoid(animal,Vector3(side*0.18,0.84,-0.51),Vector3(0.23,0.095,0.15),face)
            for fore in [-1.0,1.0]:
                box_mesh(animal,Vector3(side*0.23,0.20,fore*0.36),Vector3(0.105,0.37,0.105),face)
            ellipsoid(animal,Vector3(side*0.125,0.80,-0.79),Vector3(0.047,0.047,0.047),Color("#252220"))
        ellipsoid(animal,Vector3(0,0.59,0.59),Vector3(0.20,0.24,0.26),wool)
        sheep.append(animal)
        flock_origins.append(pasture+Vector2((i%3-1)*2.3,(i/3)*2.6-1.2))
    reset_flock()

func reset_flock() -> void:
    for i in range(sheep.size()):
        sheep[i].global_position=ground(flock_origins[i])
        sheep[i].rotation.y=0.4+float(i)*0.65

func build_site(p: Vector2,label: String,col: Color) -> void:
    var center:=Node3D.new()
    add_child(center)
    var site:=p+Vector2(4.5,0) if label in ["CARGO PICKUP","DELIVERY"] else p+Vector2(0,4.0)
    center.global_position=ground(site)
    box_mesh(center,Vector3(0,0.72,0),Vector3(0.11,1.45,0.11),Color("#76654a"))
    box_mesh(center,Vector3(0,1.42,0),Vector3(1.20,0.37,0.09),col.darkened(0.35))
    var t:=Label3D.new()
    t.text=label
    t.font_size=34
    t.pixel_size=0.009
    t.billboard=BaseMaterial3D.BILLBOARD_ENABLED
    t.outline_size=8
    t.modulate=col
    t.position=Vector3(0,1.48,0)
    center.add_child(t)

func build_corral() -> void:
    # Open-front low wooden enclosure, no invisible blocking walls.
    for side in [-1.0,1.0]:
        for i in range(5):
            var p:=corral+Vector2(side*4.8,-4.8+float(i)*2.4)
            var post:=Node3D.new()
            add_child(post)
            post.global_position=ground(p)
            box_mesh(post,Vector3(0,0.54,0),Vector3(0.12,1.08,0.12),Color("#927c57"))
            if i<4:
                box_mesh(post,Vector3(0,0.66,1.2),Vector3(0.08,0.10,2.40),Color("#a68b60"))
    for i in range(5):
        var post:=Node3D.new()
        add_child(post)
        post.global_position=ground(corral+Vector2(-4.8+float(i)*2.4,4.8))
        box_mesh(post,Vector3(0,0.54,0),Vector3(0.12,1.08,0.12),Color("#927c57"))
        if i<4: box_mesh(post,Vector3(1.2,0.66,0),Vector3(2.4,0.10,0.08),Color("#a68b60"))

func player_pos() -> Vector2:
    var p: Vector3=world.vehicle.global_position if world.seated else world.player.global_position
    return Vector2(p.x,p.z)

func target() -> Vector2:
    if kind=="delivery": return pickup if stage==0 else dropoff
    if kind=="herd": return pasture if stage==0 else corral
    return Vector2.ZERO

func objective() -> String:
    if kind=="delivery": return "Pick up cargo" if stage==0 else "Deliver cargo"
    if kind=="herd": return "Meet flock on foot" if stage==0 else "Guide flock to corral"
    return "No active contract"

func refresh_marker() -> void:
    marker.visible=kind!=""
    cargo.visible=kind=="delivery" and stage==1
    if marker.visible:
        marker.global_position=ground(target())
        beacon.text=objective()

func start_contract(which: String) -> bool:
    if kind!="" or not which in ["delivery","herd"]:
        notice="Finish or cancel current contract"
        return false
    kind=which
    stage=0
    if kind=="herd": reset_flock()
    notice="Contract accepted"
    refresh_marker()
    return true

func cancel() -> void:
    kind=""
    stage=0
    notice="Contract canceled; no payment"
    refresh_marker()

func flock_at_corral() -> int:
    var count:=0
    for animal in sheep:
        var p:=Vector2(animal.global_position.x,animal.global_position.z)
        if p.distance_to(corral)<=HERD_RADIUS: count+=1
    return count

func advance() -> bool:
    if kind=="":
        notice="Choose a contract"
        return false
    if kind=="delivery":
        if not world.seated or not world.park_ready() or player_pos().distance_to(target())>DELIVERY_RADIUS:
            notice="Drive to the marker and park"
            return false
        if stage==0:
            stage=1
            notice="Cargo loaded; drive to delivery"
            refresh_marker()
            return true
    else:
        if world.seated or player_pos().distance_to(target())>HERD_RADIUS+2.0:
            notice="Walk to the flock/corral"
            return false
        if stage==0:
            stage=1
            notice="Lead flock slowly to the corral"
            refresh_marker()
            return true
        if flock_at_corral()!=FLOCK:
            notice="Wait for all six sheep"
            return false
    if not economy.reward(kind):
        notice=economy.notice
        return false
    kind=""
    stage=0
    notice="Contract completed; wallet credited"
    refresh_marker()
    return true

func tick(dt: float) -> void:
    if kind!="herd" or stage!=1 or world.seated: return
    var p:=player_pos()
    for i in range(sheep.size()):
        var animal:=sheep[i]
        var a:=Vector2(animal.global_position.x,animal.global_position.z)
        if a.distance_to(p)>18.0: continue
        var angle:=float(i)*TAU/float(FLOCK)
        var goal:=p+Vector2.from_angle(angle)*(2.1+float(i%2)*0.6)
        var delta:=goal-a
        if delta.length()>0.25:
            var next:=a.move_toward(goal,dt*2.4)
            animal.global_position=ground(next)
            animal.rotation.y=lerp_angle(animal.rotation.y,atan2(-delta.x,-delta.y),clampf(dt*6.0,0,1))
