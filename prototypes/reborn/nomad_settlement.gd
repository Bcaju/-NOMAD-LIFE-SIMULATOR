extends Node3D
# Small fictional Mongolian sum expansion; mesh colliders use the existing ground.
var world: Node3D
var camp: Node3D
var tower: Node3D
var tower_head: Node3D
var buildings: Array[Node3D]=[]
var neighbors: Array[Node3D]=[]
var ambient_sheep: Array[Node3D]=[]
var flock_center: Vector2
var vehicle_dish: Node3D
var home_dish: Node3D
var solar_panel: Node3D
var clock:=0.0

func setup(owner: Node3D) -> void:
    world=owner
    camp=world.camp
    var center: Vector2=camp.sum_center
    # Buildings placed beyond the existing workshop and delivery paths.
    var names: Array[String]=["SCHOOL","CLINIC","COMMUNITY HALL","CO-OP STORAGE"]
    var wall: Array[Color]=[Color("#d7c39a"),Color("#e8e4db"),Color("#c5bca5"),Color("#b8b2a0")]
    var roof: Array[Color]=[Color("#7c4e45"),Color("#546978"),Color("#54715e"),Color("#7d6855")]
    var offsets: Array[Vector2]=[Vector2(21,-12),Vector2(19,2),Vector2(20,17),Vector2(12,-19)]
    for i in range(names.size()):
        var p:=center+offsets[i]
        var n: Node3D=camp.site(p,"Sum_"+names[i].replace(" ","_"))
        n.position.y=site_height(p,Vector2(4,3))
        buildings.append(n)
        var size:=Vector3(7.8,3.1,5.6) if i!=3 else Vector3(6.0,2.7,4.6)
        camp.building(n,size,wall[i],roof[i],names[i])
    # Original tower with lattice supports; one short-range simulated cell site.
    var tower_pos:=center+Vector2(13,27)
    tower=camp.site(tower_pos,"CellTower")
    var height:=14.0
    for side in [-1.0,1.0]:
        for back in [-1.0,1.0]:
            var a:=Vector3(side*.95,.3,back*.95)
            var b:=Vector3(side*.23,height,back*.23)
            beam(tower,a,b,.085,Color("#a4a6a0"))
    for i in range(7):
        var h:=.5+i*2.0
        var w:=lerpf(.94,.28,h/height)
        for side in [-1.0,1.0]:
            beam(tower,Vector3(-w,h,side*w),Vector3(w,h+1.6,side*w*.8),.045,Color("#9b9e9b"))
            beam(tower,Vector3(side*w,h,-w),Vector3(side*w*.8,h+1.6,w),.045,Color("#9b9e9b"))
    tower_head=Node3D.new()
    tower_head.position=Vector3(0,height,0)
    tower.add_child(tower_head)
    for a in [0.0,TAU/3.0,TAU*2.0/3.0]:
        var q:=Vector3(cos(a),0,sin(a))
        var panel: MeshInstance3D=camp.box(tower_head,q*.5,Vector3(.23,1.15,.13),Color("#d2d9dd"))
        panel.rotation.y=-a
    var base_shape:=BoxShape3D.new()
    base_shape.size=Vector3(2.1,1.0,2.1)
    camp.collider(tower,Vector3(0,.5,0),base_shape)
    # Two small neighboring gers, each on an independent terrain-set platform.
    for i in range(2):
        var p: Vector2=camp.home+Vector2(23+i*11,-17+i*7)
        var n: Node3D=camp.site(p,"NeighborGer"+str(i+1))
        n.position.y=site_height(p,Vector2(3,3))
        var rad:=2.45
        var foundation: float=n.position.y-world.surface_height(p.x,p.y)+.32
        camp.cylinder(n,Vector3(0,-foundation*.5,0),rad+.13,rad+.13,foundation,Color("#7d6c54"))
        camp.cylinder(n,Vector3(0,.88,0),rad,rad,1.8,camp.CREAM)
        camp.cylinder(n,Vector3(0,2.15,0),rad+.08,.36,.80,camp.CREAM)
        camp.cylinder(n,Vector3(0,2.57,0),.40,.40,.10,camp.BLUE)
        camp.cylinder(n,Vector3(0,.20,0),rad+.04,rad+.04,.09,camp.BLUE)
        camp.box(n,Vector3(0,.87,rad+.02),Vector3(.88,1.65,.11),camp.RED)
        for sign2 in [-1.0,1.0]:
            camp.box(n,Vector3(sign2*.50,.88,rad+.08),Vector3(.12,1.76,.14),camp.WOOD)
            camp.box(n,Vector3(sign2*.22,.89,rad+.10),Vector3(.26,1.21,.025),camp.BLUE)
        camp.box(n,Vector3(0,1.76,rad+.08),Vector3(1.12,.13,.14),camp.WOOD)
        camp.box(n,Vector3(.25,.86,rad+.145),Vector3(.10,.037,.08),camp.IRON)
        for y in [.43,1.22]:
            camp.cylinder(n,Vector3(0,y,0),rad+.018,rad+.018,.045,Color("#908c79"))
        for a in range(12):
            var ang:=float(a)*TAU/12.0
            var d:=Vector3(cos(ang),0,sin(ang))
            beam(n,d*(rad+.05)+Vector3.UP*1.80,d*.40+Vector3.UP*2.58,.023,Color("#b0a58f"))
        camp.cylinder(n,Vector3(0,2.82,0),.055,.055,.63,camp.IRON)
        camp.cylinder(n,Vector3(0,3.10,0),.12,.10,.055,camp.IRON)
        var shape:=CylinderShape3D.new()
        shape.radius=rad
        shape.height=2.2
        camp.collider(n,Vector3(0,1.0,0),shape)
        neighbors.append(n)
    flock_center=camp.home+Vector2(25,14)
    for i in range(8):
        var animal:=Node3D.new()
        animal.name="GrazingSheep"+str(i)
        add_child(animal)
        var wool:=Color("#e7e0cd").lerp(Color("#b6a991"),float(i%3)*.13)
        world.activities.ellipsoid(animal,Vector3(0,.60,0),Vector3(.66,.59,1.02),wool)
        world.activities.ellipsoid(animal,Vector3(0,.57,-.58),Vector3(.27,.33,.39),Color("#65594c"))
        for a in [-1.0,1.0]:
            world.activities.ellipsoid(animal,Vector3(a*.16,.65,-.49),Vector3(.21,.08,.14),Color("#75675a"))
            for b in [-1.0,1.0]: world.activities.box_mesh(animal,Vector3(a*.21,.20,b*.33),Vector3(.085,.36,.085),Color("#6d6153"))
        ambient_sheep.append(animal)
    # Home solar equipment and visual satellite terminals. Ownership comes from save.
    solar_panel=camp.site(camp.home+Vector2(8.8,-3),"SolarCharger")
    beam(solar_panel,Vector3(0,0,0),Vector3(0,1.1,0),.08,Color("#969993"))
    var slab: MeshInstance3D=camp.box(solar_panel,Vector3(0,1.1,0),Vector3(1.65,.08,1.1),Color("#213852"))
    slab.rotation.x=-.43
    for i in range(5):
        var line: MeshInstance3D=camp.box(slab,Vector3(-.4+i*.2,.51,0),Vector3(.012,.02,1),Color("#96a5ba"))
    home_dish=camp.site(camp.home+Vector2(4,-3),"HomeSatelliteTerminal")
    build_terminal(home_dish,1.0)
    vehicle_dish=Node3D.new()
    vehicle_dish.name="MobileSatelliteTerminal"
    camp.cargo_cans.add_child(vehicle_dish)
    vehicle_dish.position=Vector3(.28,.10,-.12)
    build_terminal(vehicle_dish,.28)
    refresh()
    tick(0.0)
    bake_site_contacts()

func site_height(p: Vector2,half: Vector2) -> float:
    var height: float=world.surface_height(p.x,p.y)
    for x in [-half.x,0.0,half.x]:
        for z in [-half.y,0.0,half.y]:
            height=maxf(height,world.surface_height(p.x+x,p.y+z))
    return height+.05

func beam(parent: Node3D,a: Vector3,b: Vector3,width: float,col: Color) -> void:
    var n: MeshInstance3D=camp.box(parent,(a+b)*.5,Vector3(width,a.distance_to(b),width),col)
    var d: Vector3=(b-a).normalized()
    n.basis=Basis(Quaternion(Vector3.UP,d)).scaled_local(Vector3(width,a.distance_to(b),width))

func build_terminal(parent: Node3D,k: float) -> void:
    camp.cylinder(parent,Vector3(0,.05*k,0),.25*k,.25*k,.1*k,Color("#47525a"))
    camp.cylinder(parent,Vector3(0,.30*k,0),.06*k,.06*k,.50*k,Color("#929da5"))
    var terminal: MeshInstance3D=camp.box(parent,Vector3(0,.61*k,0),Vector3(.63,.05,.40)*k,Color("#e6e6dc"))
    terminal.rotation.x=.36

func tower_tip() -> Vector3: return tower_head.global_position

func refresh() -> void:
    home_dish.visible=world.economy.satellite_home
    vehicle_dish.visible=world.economy.satellite_car

func tick(dt: float) -> void:
    clock+=dt
    for i in range(ambient_sheep.size()):
        var a:=float(i)*1.71
        var angle:=a+clock*.025
        var p:=flock_center+Vector2(cos(angle)*(3.2+i*.25),sin(angle)*4.0)
        var n: Node3D=ambient_sheep[i]
        n.global_position=Vector3(p.x,world.surface_height(p.x,p.y),p.y)
        n.rotation.y=angle+PI*.5
    refresh()

# Static contact AO only; independent of the time-of-day projected tree shadow.
func bake_site_contacts() -> void:
    var tex: ImageTexture=world.contact_shadow_texture
    if tex==null: return
    var img:=tex.get_image()
    if img==null: return
    for n in buildings+[camp.store,camp.workshop]:
        world.stamp_shadow(img,n.global_position,5.0,.34)
    for n in neighbors+[camp.ger]:
        world.stamp_shadow(img,n.global_position,3.8,.34)
    world.stamp_shadow(img,tower.global_position,2.6,.26)
    img.generate_mipmaps()
    tex.update(img)
