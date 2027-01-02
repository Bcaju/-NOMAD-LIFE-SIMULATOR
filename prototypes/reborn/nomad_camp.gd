extends Node3D
# Two fictional settlements built in the same simulated valley.
var world: Node3D
var home: Vector2
var sum_center: Vector2
var ger: Node3D
var store: Node3D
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
    var workshop:=site(sum_center+Vector2(7,10),"Workshop")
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
    cylinder(parent,Vector3(0,-0.10,0),r+0.13,r+0.13,0.62,WOOD)
    cylinder(parent,Vector3(0,0.95,0),r,r,1.9,CREAM)
    cylinder(parent,Vector3(0,2.43,0),r+0.08,0.50,1.12,CREAM)
    cylinder(parent,Vector3(0,3.01,0),0.54,0.54,0.16,BLUE)
    for y in [0.24,0.86,1.66]:
        cylinder(parent,Vector3(0,y,0),r+0.018,r+0.018,0.075,BLUE)
    for i in range(8):
        var a:=float(i)*TAU/8.0
        var beam:=box(parent,Vector3(sin(a)*r,0.9,cos(a)*r),Vector3(0.08,1.63,0.06),CREAM.darkened(0.16))
        beam.rotation.y=a
    box(parent,Vector3(0,0.92,r+0.035),Vector3(1.20,1.84,0.13),WOOD)
    box(parent,Vector3(0,0.88,r+0.115),Vector3(1.02,1.59,0.07),RED)
    for y in [0.36,1.33]:
        box(parent,Vector3(0,y,r+0.16),Vector3(0.86,0.09,0.04),BLUE)
    box(parent,Vector3(0.35,0.93,r+0.20),Vector3(0.07,0.10,0.09),IRON)
    cylinder(parent,Vector3(-0.6,3.16,0),0.075,0.075,0.85,IRON)
    var shape:=CylinderShape3D.new()
    shape.radius=r
    shape.height=2.1
    collider(parent,Vector3(0,0.95,0),shape)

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
