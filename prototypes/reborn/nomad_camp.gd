extends Node3D
# Two fictional settlements built in the same simulated valley.
var world: Node3D
var home: Vector2
var sum_center: Vector2
var ger: Node3D
var store: Node3D
var workshop: Node3D
var workshop_point: Vector2
var ger_door: Node3D
var ger_door_body: StaticBody3D
var ger_inside_light: OmniLight3D
var ger_radius:=3.05
var home_stock: Node3D
var cargo_cans: Node3D
var cans: Array[Node3D]=[]
var stock_cans: Array[Node3D]=[]
var building_colliders: Array[StaticBody3D]=[]
var materials: Dictionary={}
var unit_box:=BoxMesh.new()
const RADIUS:=12.0
const CREAM:=Color("#e4dac5")
const BLUE:=Color("#376371")
const WOOD:=Color("#826445")
const RED:=Color("#aa5338")
const IRON:=Color("#434d4a")

func setup(owner: Node3D) -> void:
    world=owner
    unit_box.size=Vector3.ONE
    home=Vector2(world.road_x(172.0)+12.0,172.0)
    sum_center=Vector2(world.road_x(-185.0)+13.0,-185.0)
    ger=site(home+Vector2(6.0,0),"FamilyGer")
    # Seat the felt floor above uneven terrain across the entire footprint.
    var high:=ger.position.y
    var low:=ger.position.y
    for x in range(-7,8):
        for z in range(-7,8):
            var offset:=Vector2(x,z)*0.45
            if offset.length()>ger_radius+0.20: continue
            var h: float=world.surface_height(ger.position.x+offset.x,ger.position.z+offset.y)
            high=maxf(high,h)
            low=minf(low,h)
    ger.position.y=high+0.04
    var foundation_depth:=ger.position.y-low+0.40
    cylinder(ger,Vector3(0,-0.12-foundation_depth*0.5,0),ger_radius+0.12,ger_radius+0.12,foundation_depth,WOOD)
    build_ger(ger,3.05)
    var shed:=site(home+Vector2(7.0,8.0),"FuelShed")
    build_shed(shed)
    home_stock=Node3D.new()
    shed.add_child(home_stock)
    home_stock.position=Vector3(-1.18,0.12,-0.3)
    for i in range(6):
        stock_cans.append(can(home_stock,Vector3((i%3)*0.48,0,(i/3)*0.53)))
    var home_sign:=site(home+Vector2(-3.0,0),"CampSign")
    build_sign(home_sign,"FAMILY CAMP")
    for i in range(7):
        fence(home+Vector2(11.5,-8+i*2.3),0)
    for i in range(5):
        fence(home+Vector2(10-i*2.3,-8),PI*0.5)
    store=site(sum_center+Vector2(6,0),"SumSupplyStore")
    building(store,Vector3(7.4,3.0,5.4),CREAM,RED,"SUM SUPPLIES")
    workshop=site(sum_center+Vector2(7,10),"Workshop")
    workshop_point=sum_center+Vector2(2,10)
    building(workshop,Vector3(5.0,2.6,4.0),Color("#c4b08c"),BLUE,"WORKSHOP")
    build_sign(site(sum_center+Vector2(-4,0),"SumSign"),"SUM CENTER")
    # Real visible carried containers tied to the existing roof rack.
    cargo_cans=Node3D.new()
    world.vehicle.model.shell.add_child(cargo_cans)
    cargo_cans.position=Vector3(0,2.28,-0.28)
    box(cargo_cans,Vector3(0,-0.03,0.21),Vector3(1.0,0.06,0.76),IRON)
    for i in range(4):
        cans.append(can(cargo_cans,Vector3((i%2-0.5)*0.46,0,(i/2)*0.43)))
    refresh()

func site(p: Vector2,label: String) -> Node3D:
    var node:=Node3D.new()
    node.name=label
    add_child(node)
    node.position=Vector3(p.x,world.surface_height(p.x,p.y),p.y)
    return node

func mat(col: Color) -> StandardMaterial3D:
    if not materials.has(col):
        var m:=StandardMaterial3D.new()
        m.albedo_color=col
        m.roughness=0.89
        materials[col]=m
    return materials[col]

func mesh(parent: Node3D,m: Mesh,p: Vector3,c: Color) -> MeshInstance3D:
    var n:=MeshInstance3D.new()
    n.mesh=m
    n.material_override=mat(c)
    parent.add_child(n)
    n.position=p
    return n

func box(parent: Node3D,p: Vector3,size: Vector3,c: Color) -> MeshInstance3D:
    var n:=mesh(parent,unit_box,p,c)
    n.scale=size
    return n

func cylinder(parent: Node3D,p: Vector3,bottom: float,top: float,h: float,c: Color) -> MeshInstance3D:
    var m:=CylinderMesh.new()
    m.top_radius=top
    m.bottom_radius=bottom
    m.height=h
    m.radial_segments=32
    return mesh(parent,m,p,c)

func collider(parent: Node3D,p: Vector3,shape: Shape3D) -> void:
    var body:=StaticBody3D.new()
    body.collision_layer=2
    body.collision_mask=0
    parent.add_child(body)
    body.position=p
    var cs:=CollisionShape3D.new()
    cs.shape=shape
    body.add_child(cs)
    building_colliders.append(body)

func build_ger(parent: Node3D,r: float) -> void:
    # Floor and segmented round walls, with a real opening on the south side.
    cylinder(parent,Vector3(0,-0.06,0),r+0.13,r+0.13,0.62,WOOD)
    var floor_shape:=CylinderShape3D.new()
    floor_shape.radius=r
    floor_shape.height=0.46
    collider(parent,Vector3(0,0.01,0),floor_shape)
    const N:=32
    var width:=2.0*r*sin(PI/N)
    for i in range(N):
        var a:=TAU*float(i)/N
        if i in [0,1,N-1]: continue
        var center:=Vector3(sin(a)*r,1.17,cos(a)*r)
        var wall:=box(parent,center,Vector3(width+0.04,1.9,0.12),CREAM)
        wall.rotation.y=a
        var shape:=BoxShape3D.new()
        shape.size=Vector3(width+0.05,1.90,0.12)
        collider(parent,center,shape)
        building_colliders.back().rotation.y=a
        for h in [0.46,1.08,1.85]:
            var stripe:=box(parent,center+Vector3(0,h-1.17,0)+Vector3(sin(a),0,cos(a))*0.07,Vector3(width+0.05,0.055,0.040),BLUE)
            stripe.rotation.y=a
        # Timber lattice inside.
        for sign_value in [-1.0,1.0]:
            var lattice:=box(parent,center-Vector3(sin(a),0,cos(a))*0.085,Vector3(0.035,1.88,0.042),WOOD)
            lattice.rotation=Vector3(0,a,sign_value*0.27)
    # Hollow felt cone, rendered from both sides with no flat underside cap.
    var roof:=CylinderMesh.new()
    roof.bottom_radius=r+0.08
    roof.top_radius=0.50
    roof.height=1.12
    roof.radial_segments=32
    roof.cap_bottom=false
    roof.cap_top=false
    var roof_node:=mesh(parent,roof,Vector3(0,2.64,0),CREAM)
    var roof_felt:=mat(CREAM).duplicate() as StandardMaterial3D
    roof_felt.cull_mode=BaseMaterial3D.CULL_DISABLED
    roof_node.material_override=roof_felt
    cylinder(parent,Vector3(0,3.21,0),0.54,0.54,0.16,BLUE)
    for side in [-1.0,1.0]:
        box(parent,Vector3(side*0.68,1.21,r+0.035),Vector3(0.14,1.98,0.17),WOOD)
    box(parent,Vector3(0,2.19,r+0.035),Vector3(1.48,0.18,0.19),WOOD)
    ger_door=Node3D.new()
    parent.add_child(ger_door)
    ger_door.position=Vector3(-0.59,0.23,r+0.10)
    box(ger_door,Vector3(0.59,0.93,0),Vector3(1.15,1.86,0.10),RED)
    for y in [0.35,1.3]:
        box(ger_door,Vector3(0.59,y,0.06),Vector3(0.98,0.08,0.04),BLUE)
    box(ger_door,Vector3(1.02,0.94,0.09),Vector3(0.065,0.10,0.09),IRON)
    var door_shape:=BoxShape3D.new()
    door_shape.size=Vector3(1.15,1.86,0.10)
    collider(ger_door,Vector3(0.59,0.93,0),door_shape)
    ger_door_body=building_colliders.back()
    # Stepped entrance, felt rugs, bed, painted chest, stove and tea table.
    box(parent,Vector3(0,0.14,r+0.45),Vector3(1.46,0.28,0.85),WOOD)
    cylinder(parent,Vector3(0,0.255,0),2.67,2.67,0.035,Color("#9c4735"))
    cylinder(parent,Vector3(0,0.278,0),2.13,2.13,0.018,Color("#b9884f"))
    cylinder(parent,Vector3(0,0.29,0),1.80,1.80,0.013,Color("#713e35"))
    for i in range(16):
        var a:=TAU*i/16.0
        var border:=box(parent,Vector3(sin(a)*2.33,0.30,cos(a)*2.33),Vector3(0.16,0.015,0.32),CREAM)
        border.rotation.y=a
    for side in [-1.0,1.0]:
        box(parent,Vector3(side*2.0,0.53,-0.28),Vector3(0.75,0.49,1.94),WOOD)
        box(parent,Vector3(side*2.0,0.82,-0.28),Vector3(0.77,0.15,1.83),Color("#c5a17d"))
        box(parent,Vector3(side*2.0,0.91,-0.91),Vector3(0.63,0.13,0.44),CREAM)
        box(parent,Vector3(side*2.0,0.91,0.18),Vector3(0.77,0.08,0.92),BLUE)
        var bed_shape:=BoxShape3D.new()
        bed_shape.size=Vector3(0.76,0.72,1.94)
        collider(parent,Vector3(side*2.0,0.6,-0.28),bed_shape)
    box(parent,Vector3(0,0.66,-2.02),Vector3(1.42,0.78,0.61),RED)
    for side in [-1.0,1.0]:
        box(parent,Vector3(side*0.36,0.64,-1.70),Vector3(0.58,0.55,0.035),BLUE)
        box(parent,Vector3(side*0.36,0.64,-1.675),Vector3(0.32,0.25,0.03),WOOD)
    cylinder(parent,Vector3(0,0.66,-0.35),0.42,0.42,0.74,IRON)
    cylinder(parent,Vector3(0,1.47,-0.35),0.08,0.08,1.40,IRON)
    cylinder(parent,Vector3(0,2.83,-0.35),0.08,0.08,1.45,IRON)
    var stove_shape:=CylinderShape3D.new()
    stove_shape.radius=0.42
    stove_shape.height=0.76
    collider(parent,Vector3(0,0.66,-0.35),stove_shape)
    box(parent,Vector3(0,0.77,1.05),Vector3(0.85,0.10,0.62),WOOD)
    for x in [-0.35,0.35]:
        for z in [0.83,1.27]: box(parent,Vector3(x,0.49,z),Vector3(0.065,0.56,0.065),WOOD)
    cylinder(parent,Vector3(0.19,0.90,1.04),0.105,0.09,0.17,CREAM)
    cylinder(parent,Vector3(-0.19,0.86,1.04),0.16,0.14,0.075,BLUE)
    var table_shape:=BoxShape3D.new()
    table_shape.size=Vector3(0.86,0.60,0.62)
    collider(parent,Vector3(0,0.52,1.05),table_shape)
    # Roof rafters and center ring.
    for i in range(16):
        var a:=TAU*i/16.0
        var p1:=Vector3(sin(a)*2.89,2.1,cos(a)*2.89)
        var p2:=Vector3(sin(a)*0.49,3.13,cos(a)*0.49)
        var beam:=box(parent,(p1+p2)*0.5,Vector3(0.045,p1.distance_to(p2),0.065),WOOD)
        beam.basis=Basis(Quaternion(Vector3.UP,(p2-p1).normalized()))
    ger_inside_light=OmniLight3D.new()
    parent.add_child(ger_inside_light)
    ger_inside_light.position=Vector3(0,2.46,0.1)
    ger_inside_light.light_color=Color("#ffe5b8")
    ger_inside_light.light_energy=1.65
    ger_inside_light.omni_range=5.0
    ger_inside_light.shadow_enabled=false

func build_shed(parent: Node3D) -> void:
    box(parent,Vector3(0,0.10,0),Vector3(3.5,0.20,2.8),WOOD)
    for side in [-1.0,1.0]:
        for z in [-1.25,1.25]:
            box(parent,Vector3(side*1.58,1.08,z),Vector3(0.16,2.2,0.16),WOOD)
    box(parent,Vector3(0,1.08,-1.25),Vector3(3.32,2.0,0.13),WOOD)
    box(parent,Vector3(0,2.25,0),Vector3(3.7,0.18,3.0),BLUE)
    var shape:=BoxShape3D.new()
    shape.size=Vector3(3.32,2.0,0.13)
    collider(parent,Vector3(0,1.08,-1.25),shape)

func building(parent: Node3D,size: Vector3,wall: Color,roof: Color,title: String) -> void:
    box(parent,Vector3(0,-0.07,0),Vector3(size.x+0.2,0.62,size.z+0.2),WOOD)
    box(parent,Vector3(0,size.y/2,0),size,wall)
    for side in [-1.0,1.0]:
        var slab:=box(parent,Vector3(side*size.x/4.0,size.y+0.42,0),Vector3(size.x/2.0+0.37,0.16,size.z+0.5),roof)
        slab.rotation.z=-side*0.19
    box(parent,Vector3(0,0.98,size.z/2+0.05),Vector3(1.1,1.96,0.13),BLUE)
    for side in [-1.0,1.0]:
        box(parent,Vector3(side*size.x*0.30,1.65,size.z/2+0.07),Vector3(1.40,1.11,0.12),WOOD)
        box(parent,Vector3(side*size.x*0.30,1.65,size.z/2+0.14),Vector3(1.22,0.92,0.05),Color("#719ba2"))
        box(parent,Vector3(side*size.x*0.30,1.65,size.z/2+0.18),Vector3(0.07,0.92,0.04),CREAM)
    box(parent,Vector3(0,size.y-0.36,size.z/2+0.10),Vector3(size.x*0.68,0.46,0.13),BLUE)
    label(parent,title,Vector3(0,size.y-0.36,size.z/2+0.19),0.009)
    var shape:=BoxShape3D.new()
    shape.size=size
    collider(parent,Vector3(0,size.y/2,0),shape)

func label(parent: Node3D,value: String,p: Vector3,pix: float) -> void:
    var t:=Label3D.new()
    t.text=value
    t.font_size=48
    t.pixel_size=pix
    t.outline_size=4
    t.modulate=Color("#f9efd7")
    parent.add_child(t)
    t.position=p

func build_sign(parent: Node3D,value: String) -> void:
    box(parent,Vector3(0,0.85,0),Vector3(0.13,1.7,0.13),WOOD)
    box(parent,Vector3(0,1.62,0),Vector3(2.12,0.4,0.10),BLUE)
    label(parent,value,Vector3(0,1.62,0.07),0.006)

func fence(p: Vector2,angle: float) -> void:
    var n:=site(p,"Fence")
    n.rotation.y=angle
    box(n,Vector3(0,0.65,0),Vector3(0.11,1.3,0.11),WOOD)
    for h in [0.48,0.96]:
        box(n,Vector3(0,h,1.15),Vector3(0.075,0.12,2.3),WOOD)
    var shape:=BoxShape3D.new()
    shape.size=Vector3(0.15,1.3,2.3)
    collider(n,Vector3(0,0.65,1.15),shape)

func can(parent: Node3D,p: Vector3) -> Node3D:
    var n:=Node3D.new()
    parent.add_child(n)
    n.position=p
    box(n,Vector3(0,0.19,0),Vector3(0.29,0.38,0.19),RED)
    box(n,Vector3(0,0.43,0),Vector3(0.20,0.07,0.075),IRON)
    box(n,Vector3(-0.10,0.41,0),Vector3(0.055,0.08,0.08),IRON)
    box(n,Vector3(0.10,0.41,0),Vector3(0.055,0.08,0.08),IRON)
    return n

func refresh() -> void:
    for i in range(cans.size()):
        cans[i].visible=i<world.economy.cans20+world.economy.cans40
        cans[i].scale=Vector3(1.0,1.0,1.0) if i<world.economy.cans20 else Vector3(1.2,1.28,1.15)
    for i in range(stock_cans.size()):
        stock_cans[i].visible=i<ceili(float(world.economy.home_ml)/20000.0)

func near(p: Vector2) -> bool:
    return world.seated and world.park_ready() and world.activities.player_pos().distance_to(p)<=RADIUS

func purchase(litres: int) -> bool:
    if not near(sum_center) or world.vehicle.engine_running:
        world.economy.notice="Park at sum center and switch engine off"
        return false
    var ok: bool=world.economy.buy_can(litres)
    refresh()
    return ok

func unload() -> bool:
    if not near(home) or world.vehicle.engine_running:
        world.economy.notice="Park at camp and switch engine off"
        return false
    var ok: bool=world.economy.unload_cans()
    refresh()
    return ok

func refill() -> bool:
    if not near(home) or world.vehicle.engine_running:
        world.economy.notice="Park at camp and switch engine off"
        return false
    var ok: bool=world.economy.refill()
    refresh()
    return ok

func ger_inside() -> bool:
    if world.seated: return false
    var local: Vector3=ger.to_local(world.player.global_position)
    return Vector2(local.x,local.z).length()<ger_radius-0.28 and local.y<1.3

func ger_entry() -> bool:
    if world.seated: return false
    var local: Vector3=ger.to_local(world.player.global_position)
    if not ger_inside() and Vector2(local.x,local.z-ger_radius).length()>3.2:
        world.economy.notice="Walk to the ger door"
        return false
    var inside:=ger_inside()
    ger_door.rotation.y=-PI*0.60
    ger_door_body.collision_layer=0
    if inside:
        var out: Vector3=ger.to_global(Vector3(0,0,ger_radius+1.0))
        out.y=world.surface_height(out.x,out.z)+0.05
        world.player.global_position=out
        world.walk_yaw=PI
        ger_door.rotation.y=0.0
        ger_door_body.collision_layer=2
    else:
        world.player.global_position=ger.to_global(Vector3(0,0.30,ger_radius-0.62))
        world.walk_yaw=0.0
    world.player.velocity=Vector3.ZERO
    world.camera_initialized=false
    return true

func home_activity(key: String) -> bool:
    if not ger_inside():
        world.economy.notice="Enter the ger on foot"
        return false
    var ok: bool=world.economy.home_action(key)
    if ok and key=="rest":
        world.set_world_hour(fposmod(world.world_hour+6.0,24.0))
    return ok

func buy_food(key: String) -> bool:
    if not near(sum_center) or world.vehicle.engine_running:
        world.economy.notice="Park at sum center and turn off ignition"
        return false
    return world.economy.buy_supplies(key)

func service_vehicle() -> bool:
    if not near(workshop_point) or world.vehicle.engine_running:
        world.economy.notice="Park at workshop and turn off ignition"
        return false
    return world.economy.repair()
