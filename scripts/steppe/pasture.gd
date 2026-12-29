extends Node3D

const WOOD:=Color("#83472c")
const DARK:=Color("#241d23")
const GOLD:=Color("#efac39")
const CREAM:=Color("#f4e3bc")
const RED:=Color("#a33924")
const BLUE:=Color("#194568")
const SKIN:=Color("#bf8057")
var f=preload("res://scripts/steppe/forms.gd").new()
var w
var heads:=[]
var rest_y:=[]
var joints:=[]
var sleeves:=[]
var beacon:MeshInstance3D
var crossing:Array[Node3D]=[]
var crossing_time:=0.0
var smoke: CPUParticles3D
var timer:=0.0
var grazing:=[]
var team:=[]

func erase_parts(parent:Node3D) -> void:
    for child in parent.get_children():
        if child is MeshInstance3D: child.hide()

func pivot(parent:Node3D,p:Vector3) -> Node3D:
    var node:=Node3D.new()
    parent.add_child(node)
    node.position=p
    return node

func setup(world) -> void:
    w=world
    person()
    camp()
    for sheep in w.sheep: animal(sheep,"sheep")
    for i in w.animals.size(): animal(w.animals[i],["goat","horse","cow","camel"][i])
    animal(w.rider.horse,"horse")
    animal(w.dog,"dog")
    animal(w.wild,"horse")
    if w.career.priced_start:
        w.household.s.Deel=true
        w.household.s.Hat=true
        w.household.s.Boots=true
        for i in 2:
            var goat:=Node3D.new()
            add_child(goat)
            goat.position=w.ground(w.career.SITES.Plot+Vector2(4+i*1.6,7))
            team.append(goat)
            animal(goat,"goat")
    valley()
    pass_cairn()

func person() -> void:
    var body=w.rider.body
    erase_parts(body)
    erase_parts(w.region.face)
    for item in w.clothing.values(): erase_parts(item)
    for arm in w.region.arms: erase_parts(arm)
    for i in 2:
        var side:=i*2-1
        var leg=w.rider.legs[i]
        erase_parts(leg)
        f.oval(Vector3(0,-0.22,0),Vector3(0.19,0.55,0.21),Color("#2f3540"))
        f.part("coat",Vector3(0,-0.48,0),Vector3(0.164,0.36,0.19),DARK)
        f.oval(Vector3(0,-0.63,-0.055),Vector3(0.18,0.15,0.32),DARK)
        f.finish(leg,"trousers")
        f.part("tube",Vector3(0,-0.36,0),Vector3(0.19,0.07,0.215),WOOD)
        f.oval(Vector3(0,-0.604,-0.16),Vector3(0.176,0.105,0.18),WOOD,-0.3)
        sleeves.append(f.finish(leg,"boot"))
        var arm=w.region.arms[i]
        arm.position=Vector3(side*0.278,1.322,0)
        f.oval(Vector3(0,-0.19,0),Vector3(0.192,0.52,0.231),BLUE)
        f.part("coat",Vector3(0,-0.411,-0.052),Vector3(0.186,0.29,0.19),BLUE,Vector3(0.29,0,0))
        f.part("tube",Vector3(0,-0.50,-0.078),Vector3(0.19,0.035,0.194),GOLD,Vector3(0.29,0,0))
        f.oval(Vector3(0,-0.585,-0.11),Vector3(0.12,0.19,0.14),SKIN)
        f.finish(arm,"sleeve")
    f.oval(Vector3(0,1.11,0),Vector3(0.585,0.799,0.405),BLUE)
    f.part("tube",Vector3(0,0.838,0),Vector3(0.49,0.25,0.37),BLUE)
    f.part("tube",Vector3(0,1.458,0),Vector3(0.194,0.185,0.2),SKIN)
    f.oval(Vector3(0,1.623,-0.023),Vector3(0.32,0.388,0.331),SKIN)
    f.oval(Vector3(0,1.68,0.031),Vector3(0.345,0.365,0.302),DARK)
    f.oval(Vector3(0,1.6,-0.186),Vector3(0.059,0.082,0.07),SKIN)
    for side in [-1,1]:
        f.oval(Vector3(side*0.156,1.598,0),Vector3(0.054,0.103,0.069),SKIN)
        f.oval(Vector3(side*0.064,1.634,-0.174),Vector3(0.045,0.023,0.02),DARK)
        f.box(Vector3(side*0.066,1.665,-0.17),Vector3(0.067,0.012,0.014),DARK,side*0.1)
    f.finish(body,"herder")
    var coat=w.clothing.Deel
    f.part("coat",Vector3(0,0.717,0),Vector3(0.704,0.594,0.507),BLUE)
    f.part("tube",Vector3(0,0.433,0),Vector3(0.708,0.032,0.512),GOLD)
    f.part("tube",Vector3(0,0.951,0),Vector3(0.578,0.127,0.425),GOLD)
    f.part("tube",Vector3(0,1.441,0),Vector3(0.27,0.08,0.286),BLUE)
    f.box(Vector3(0.068,1.242,-0.201),Vector3(0.018,0.394,0.021),GOLD,0.49)
    f.finish(coat,"deel")
    f.part("tube",Vector3(0,1.757,0),Vector3(0.446,0.109,0.438),DARK)
    f.part("cone",Vector3(0,1.901,0),Vector3(0.397,0.208,0.39),RED)
    f.part("tube",Vector3(0,1.812,0),Vector3(0.404,0.022,0.397),GOLD)
    f.oval(Vector3(0,2.005,0),Vector3.ONE*0.062,RED)
    f.finish(w.clothing.Hat,"hat")
    f.oval(Vector3(0,1.496,0.147),Vector3(0.235,0.442,0.174),DARK)
    f.finish(w.clothing.Hair,"hair")

func animal(root:Node3D,kind:String) -> void:
    erase_parts(root)
    var wool:=kind=="sheep"
    var horse:=kind=="horse"
    var camel:=kind=="camel"
    var dog:=kind=="dog"
    var cow:=kind=="cow"
    var tint:Color={"horse":WOOD,"camel":Color("#c68a4a"),"cow":Color("#702e18"),"dog":DARK,"sheep":CREAM,"goat":Color("#a58462")}[kind]
    var face:Color=DARK if wool or dog else tint
    var height:=0.86 if camel else (0.68 if horse else (0.55 if cow else 0.386))
    var length:=1.67 if horse or camel or cow else 0.97
    var broad:=0.76 if cow else (0.655 if horse or camel else 0.478)
    var y:=height+broad*0.41
    var z:=length*0.372
    var tall:=0.83 if camel else (0.52 if horse else 0.203)
    root.scale=Vector3.ONE*(1.27 if camel else (0.92 if kind=="goat" else 1.0))
    if not f.meshes.has(kind):
        f.oval(Vector3(0,y,0),Vector3(broad,broad*1.08,length),tint)
        f.oval(Vector3(0,y+tall*0.41,-z),Vector3(broad*0.59,tall+0.36,broad*0.7),tint,-0.44)
        f.oval(Vector3(0,y-0.05,length*0.49),Vector3(0.103,0.61 if horse else 0.33,0.133),face if not horse else DARK,-0.26)
        if wool:
            for i in 5: f.oval(Vector3(0,y+0.065,i*0.153-0.31),Vector3(0.52,0.496,0.36),CREAM)
        if camel:
            for i in [-1,1]: f.oval(Vector3(0,y+0.307,i*0.295),Vector3(0.449,0.57,0.477),tint)
        if cow:
            for s in [-1,1]:
                f.oval(Vector3(s*0.282,y,-0.19),Vector3(0.232,0.58,0.45),CREAM)
                f.oval(Vector3(s*0.281,y+0.091,0.312),Vector3(0.191,0.324,0.357),CREAM)
        if horse:
            f.oval(Vector3(0,y+0.32,0),Vector3(0.719,0.21,0.854),RED)
            f.oval(Vector3(0,y+0.394,0),Vector3(0.592,0.164,0.507),DARK)
            f.oval(Vector3(0,y+0.31,-0.484),Vector3(0.154,0.707,0.211),DARK,-0.43)
    f.finish(root,kind,118)
    var skull:=pivot(root,Vector3(0,y+tall,-z-0.139))
    if not f.meshes.has(kind+"head"):
        var scale_head:=1.34 if horse or cow or camel else 1.0
        f.oval(Vector3.ZERO,Vector3(0.306,0.33,0.39)*scale_head,face)
        f.oval(Vector3(0,-0.071,-0.17)*scale_head,Vector3(0.203,0.238,0.337)*scale_head,face,-0.45)
        f.oval(Vector3(0,-0.133,-0.294)*scale_head,Vector3(0.195,0.113,0.106)*scale_head,WOOD if dog else DARK)
        for s in [-1,1]:
            f.oval(Vector3(s*0.116,0.031,-0.124)*scale_head,Vector3.ONE*0.052,DARK if not dog else GOLD)
            f.oval(Vector3(s*0.129,0.13,0.021)*scale_head,Vector3(0.093,0.21,0.07),face)
            if cow or kind=="goat": f.part("cone",Vector3(s*0.151,0.228,0),Vector3(0.083,0.254,0.093),CREAM,Vector3(0.32,0,-s*0.43))
        if dog: f.part("tube",Vector3(0,-0.088,0.06),Vector3(0.42,0.064,0.38),RED)
    f.finish(skull,kind+"head",75)
    var legs:=[]
    for i in 4:
        var joint:=pivot(root,Vector3((-1 if i%2==0 else 1)*broad*0.28,height,(-1 if i<2 else 1)*z*0.83))
        if not f.meshes.has(kind+"leg"):
            f.oval(Vector3(0,-height*0.18,0),Vector3(0.157,height*0.99,0.197),tint)
            f.part("tube",Vector3(0,-height*0.679,0),Vector3(0.08,height*0.56,0.094),WOOD if dog else face)
            f.oval(Vector3(0,-height+0.046,-0.024),Vector3(0.112,0.117,0.149),DARK)
        f.finish(joint,kind+"leg",110)
        legs.append(joint)
    joints.append(legs)
    heads.append(skull)
    rest_y.append(skull.position.y)
    grazing.append(root)

var paddock:Dictionary={}
var walking_horses:Dictionary={}
var forage_time:=0.

func forage(dt:float) -> void:
    forage_time+=dt
    walking_horses.clear()
    for horse in paddock:
        var origin:Vector2=paddock[horse]
        var phase:=forage_time*.24+origin.x
        var offset:=clampf(sin(phase)*2.,-1.,1.)
        if absf(offset)<1.:
            walking_horses[horse]=true
            horse.rotation.y=PI if cos(phase)>0 else 0.
        horse.position=w.ground(origin+Vector2(0,offset*1.75))

var stray:Node3D
var patrol:=0.

func _process(dt:float) -> void:
    if stray:
        if w.actor().position.distance_squared_to(Vector3(-419,0,91))<110.*110.: forage(dt)
        patrol+=dt*.22
        stray.position=w.ground(Vector2(62.8,-94+11*sin(patrol)))
        stray.rotation.y=PI if cos(patrol)>0 else 0.
    var rider=w.rider
    beacon.visible=w.household.s.lamp and w.household.s.power>0 and not w.household.inside
    if not crossing.is_empty(): cross_road(dt)
    smoke.emitting = w.household.s.heat>0 and not Settings.values.performance_mode and w.actor().position.distance_squared_to(w.camp.position)<32400
    if rider.walking and not rider.mounted:
        var opening:float=w.garage.entry_time
        rider.body.position.y=-0.22*clampf(opening/0.85,0,1)
    for boot in sleeves: boot.visible=w.clothing.Boots.visible
    var holding:bool=w.journey.HAND in w.journey.place
    if rider.mounted: rider.body.position.y=0.735
    var seated:bool=w.household.inside and w.household.s.Chair
    if seated:
        rider.body.position=w.chair.position+Vector3(0,-0.08,0.16)
        rider.body.rotation=Vector3(0.05,PI,0)
    elif rider.walking and not rider.mounted and not w.household.inside:
        rider.body.position.y+=0.042*absf(sin(rider.stride))*minf(1,rider.velocity.length()/5)
    var swing:=sin(rider.stride)*minf(1,rider.velocity.length()*0.16)
    for i in 2:
        w.region.arms[i].rotation.x=0.85 if rider.mounted else (0.23 if holding and i==1 else -rider.legs[i].rotation.x)
        w.region.arms[i].rotation.z=(i*2-1)*(0.19 if holding or rider.mounted else 0.065)
        if seated:
            rider.legs[i].rotation=Vector3(0.94,0,(i*2-1)*0.12)
            w.region.arms[i].rotation.x=0.52
        elif rider.mounted: rider.legs[i].rotation=Vector3(0.51,(i*2-1)*-0.32,(i*2-1)*0.51)
        else:
            rider.legs[i].rotation.z=0
            rider.legs[i].rotation.y=0
    if rider.mounted:
        for i in 4: joints[w.sheep.size()+w.animals.size()][i].rotation.x=swing*(0.7 if i in [0,3] else -0.7)
    timer+=dt
    if timer<0.08: return
    var elapsed:=timer
    timer=0
    for i in team.size(): team[i].visible=w.career.data.animals[0]>i+1
    for i in grazing.size():
        var root:Node3D=grazing[i]
        if root==rider.horse or not root.visible or root.position.distance_squared_to(w.actor().position)>3600: continue
        var moving:bool=(w.following and i<w.life.herd) or root==w.dog or root==w.wild or root==stray or walking_horses.has(root)
        var t:float=w.life.clock+i*3.42
        heads[i].rotation.x=lerpf(heads[i].rotation.x,0.08 if moving else minf(0,sin(t*0.69))*1.06,0.23)
        var drink:=Vector2(root.position.x+120,root.position.z-220).length()<36
        var bend:=0.0 if moving else (1.0 if drink else maxf(0,-sin(t*0.69)))
        heads[i].position.y=lerpf(heads[i].position.y,rest_y[i]*(1.0-0.58*bend),minf(1,elapsed*4))
        if drink and not moving: heads[i].rotation.x=-0.93
        if moving and root!=w.wild and root!=stray and not paddock.has(root):
            var to:Vector3=w.actor().position-root.position
            if to.length_squared()>0.3: root.rotation.y=atan2(-to.x,-to.z)
        for k in 4: joints[i][k].rotation.x=sin(t*9)*(0.47 if k in [0,3] else -0.47) if moving else 0.0

func camp() -> void:
    # Felt seams, blue bands and painted lintel wrap the existing ger.
    for i in 32:
        var a:=TAU*i/32
        var outward:=Vector3(sin(a),0,cos(a))
        if i%2==0:
            f.part("box",outward*2.9+Vector3.UP,Vector3(0.025,1.95,0.019),Color("#c9bda6"),Vector3(0,a,0))
        f.part("box",outward*2.913+Vector3.UP*1.967,Vector3(0.588,0.115,0.025),BLUE,Vector3(0,a,0))
        f.part("box",outward*2.938+Vector3.UP*1.967,Vector3(0.091,0.091,0.019),CREAM,Vector3(0,a,PI/4))
        if i%4==0:
            f.part("box",outward*1.77+Vector3.UP*2.58,Vector3(0.047,0.034,2.62),Color("#907153"),Vector3(0.45,a,0))
    for s in [-1,1]:
        f.box(Vector3(s*0.58,0.935,2.995),Vector3(0.093,1.87,0.126),RED)
        for y in [0.44,1.17]:
            f.box(Vector3(s*0.241,y,2.984),Vector3(0.411,0.575,0.034),GOLD)
            f.box(Vector3(s*0.241,y,3.009),Vector3(0.349,0.495,0.033),RED)
            f.box(Vector3(s*0.241,y,3.037),Vector3(0.173,0.173,0.025),GOLD,PI/4)
    f.box(Vector3(0,1.767,3),Vector3(1.198,0.13,0.161),RED)
    f.box(Vector3(0,0.093,3.18),Vector3(1.293,0.177,0.498),WOOD)
    f.part("tube",Vector3(0,3.65,0),Vector3(0.17,1.7,0.17),DARK)
    f.finish(w.camp,"ger",148)
    # Batch furnishings so the interior adds a single static mesh.
    f.box(Vector3(0,0.012,0.15),Vector3(5.5,0.018,3.7),RED)
    f.box(Vector3(0,0.025,0.15),Vector3(5.24,0.014,3.45),GOLD)
    f.box(Vector3(0,0.036,0.15),Vector3(5.1,0.012,3.31),BLUE)
    for side in [-1,1]:
        f.box(Vector3(side*3.4,0.26,-1),Vector3(1.2,0.52,3.5),WOOD)
        f.box(Vector3(side*3.4,0.58,-1),Vector3(1.17,0.16,3.44),RED)
        f.oval(Vector3(side*3.4,0.75,-2.2),Vector3(0.87,0.24,0.55),CREAM)
        f.box(Vector3(side*1.74,0.46,-4.05),Vector3(2.12,0.92,0.77),WOOD)
        for i in 3:
            var x:float=side*1.74+(i-1)*0.67
            f.box(Vector3(x,0.48,-3.65),Vector3(0.61,0.76,0.045),RED)
            f.box(Vector3(x,0.48,-3.61),Vector3(0.21,0.21,0.04),GOLD,PI/4)
        f.part("tube",Vector3(side*1.18,1.9,-2.7),Vector3(0.15,3.8,0.15),RED)
    f.part("tube",Vector3(0,2.55,-2.2),Vector3(0.2,2.55,0.2),DARK)
    f.finish(w.interior,"furniture")
    smoke = CPUParticles3D.new()
    smoke.position = Vector3.UP*4.5
    smoke.emitting = false
    smoke.amount = 22
    smoke.lifetime = 3.4
    smoke.direction = Vector3.UP
    smoke.gravity = Vector3(0.57,0.24,0.09)
    smoke.spread = 18
    smoke.initial_velocity_min = 0.7
    smoke.initial_velocity_max = 1.2
    var puff := SphereMesh.new()
    puff.radial_segments = 8
    puff.rings = 4
    var mist := StandardMaterial3D.new()
    mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mist.vertex_color_use_as_albedo = true
    puff.material = mist
    smoke.mesh = puff
    smoke.color_ramp = Gradient.new()
    smoke.color_ramp.colors = PackedColorArray([Color(0.62,0.65,0.71,0.25),Color(0.85,0.89,0.94,0)])
    smoke.scale_amount_curve = Curve.new()
    smoke.scale_amount_curve.add_point(Vector2(0,0.18))
    smoke.scale_amount_curve.add_point(Vector2(1,1))
    w.camp.add_child(smoke)
    beacon=MeshInstance3D.new()
    var bulb:=SphereMesh.new()
    bulb.radius=0.19
    bulb.height=0.38
    var light:=StandardMaterial3D.new()
    light.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    light.albedo_color=Color("#ffdf95")
    bulb.material=light
    beacon.mesh=bulb
    beacon.position=Vector3(0,2.35,3.5)
    beacon.hide()
    w.camp.add_child(beacon)
    var barn=w.buildings.Barn
    erase_parts(barn)
    for i in 36:
        var x:=-3.45+i*0.195
        var col:=WOOD.lightened((i%5)*0.039)
        for s in [-1,1]:
            f.box(Vector3(x,1.46,s*3.12),Vector3(0.19,3.49,0.168),col)
            f.box(Vector3(s*3.45,1.46,x*0.9),Vector3(0.12,3.49,0.19),col)
    for i in [-1,1]:
        f.box(Vector3(i*1.85,3.61,0),Vector3(4.06,0.18,7.14),Color("#3d4a4b"),-i*0.26)
        f.box(Vector3(i*0.75,1.34,3.254),Vector3(1.46,2.71,0.12),WOOD.darkened(0.31))
        f.box(Vector3(i*0.75,1.34,3.352),Vector3(0.104,2.88,0.096),WOOD,i*0.46)
    for i in 18:
        f.part("tube",Vector3(-2.64+i%6*0.25,0.11+floori(i/6.0)*0.225,3.705),Vector3(0.23,0.93,0.23),WOOD.lightened(0.09*(i%3)),Vector3(PI/2,0,0))
    f.finish(barn,"timber",135)
    var yard:=pivot(w.camp,Vector3.ZERO)
    for i in 12:
        f.box(Vector3(-6+i*1.3,0.58,-5.4),Vector3(0.128,1.28,0.13),WOOD)
    for y in [0.43,0.95]: f.box(Vector3(1.15,y,-5.4),Vector3(14.6,0.11,0.097),WOOD)
    for i in 5:
        var p:=Vector3(-4.4+(i%3)*1.16,0.319+floori(i/3.0)*0.61,0.41)
        f.box(p,Vector3(1.134,0.605,0.819),Color("#c09746"))
        for s in [-1,1]: f.box(p+Vector3(s*0.317,0,0),Vector3(0.033,0.62,0.839),WOOD)
    for x in [4.1,6.2]: f.part("tube",Vector3(x,0.97,2),Vector3(0.144,2.1,0.144),WOOD)
    f.box(Vector3(5.18,1.42,2),Vector3(2.51,0.109,0.107),WOOD)
    f.finish(yard,"yard",100)
    var inside=w.interior
    for side in [-1,1]:
        f.box(Vector3(side*3.42,0.32,-1.36),Vector3(1.47,0.62,3),WOOD)
        f.box(Vector3(side*3.42,0.678,-1.36),Vector3(1.43,0.19,2.94),RED)
        f.oval(Vector3(side*3.42,0.856,-2.45),Vector3(1.133,0.212,0.573),CREAM)
        f.box(Vector3(side*1.32,0.48,-4.32),Vector3(2.06,0.955,0.9),RED)
        for x in [-0.45,0.45]: f.box(Vector3(side*1.32+x,0.48,-3.84),Vector3(0.448,0.448,0.032),GOLD,PI/4)
    f.box(Vector3(1.87,0.684,0.459),Vector3(1.44,0.084,1.05),WOOD)
    for x in [1.3,2.44]:
        for z in [0.12,0.8]: f.box(Vector3(x,0.332,z),Vector3(0.112,0.664,0.112),WOOD)
    f.part("tube",Vector3(0,2.61,-2),Vector3(0.182,3.3,0.182),DARK)
    f.box(Vector3(0,0.66,-1.489),Vector3(0.52,0.347,0.04),DARK)
    f.finish(inside,"furnishings",25)

func valley() -> void:
    if w.career.SITES.Plot.y<10000: return
    for i in 11:
        var z:=1037.0+1263*i
        var p:Vector3=w.ground(Vector2(w.terrain.road_center(z)+(44 if i%2 else -55),z))
        var outpost:=pivot(self,p)
        if not f.meshes.has("outpost"):
            f.part("tube",Vector3.UP*0.9,Vector3(6,2.4,6),CREAM)
            f.part("cone",Vector3.UP*2.76,Vector3(6.22,1.45,6.22),CREAM)
            f.part("tube",Vector3.UP*1.97,Vector3(6.04,0.135,6.04),BLUE)
            f.box(Vector3(0,0.85,2.99),Vector3(1.02,1.7,0.18),RED)
            f.box(Vector3(1,3.31,0),Vector3(0.115,1.89,0.115),DARK)
        f.finish(outpost,"outpost",260)
    for i in 17:
        var offset:=Vector2(-31+i*3.64,-29-absf(sin(i*2.43))*18)
        var tree:=pivot(self,w.ground(w.career.SITES.Plot+offset))
        tree.scale=Vector3.ONE*(1+0.35*cos(i*8.1))
        if not f.meshes.has("pine"):
            f.part("tube",Vector3.UP*1.31,Vector3(0.27,3.0,0.27),WOOD)
            for j in 3: f.part("cone",Vector3.UP*(2.36+j*1.34),Vector3(3.2-j*0.64,3.21,3.2-j*0.64),Color("#274732").lightened(0.052*j))
        f.finish(tree,"pine",125)

func ford() -> void:
    stray=pivot(self,w.ground(Vector2(62.8,-94)))
    stray.name="StreetDog"
    animal(stray,"dog")
    var bank:=pivot(self,Vector3.ZERO)
    bank.name="IkhtamirFord"
    var wildlife:=preload("res://scripts/steppe/valley_life.gd").new()
    wildlife.name="ValleyLife"
    add_child(wildlife)
    wildlife.setup(w)
    for i in 4:
        var x:float=-284.0+i*1.6
        var ewe:=pivot(bank,w.ground(Vector2(x,w.terrain.trip_center(x)-8-i)))
        animal(ewe,"sheep")
        crossing.append(ewe)
    var ger:=pivot(bank,w.ground(Vector2(-443,96)))
    ger.rotation.y=PI/2
    f.part("tube",Vector3.UP*0.85,Vector3(6,2.4,6),CREAM)
    f.part("cone",Vector3.UP*2.75,Vector3(6.22,1.45,6.22),CREAM)
    for h in [0.25,1.25,1.97]:
        f.part("tube",Vector3.UP*h,Vector3(6.04,0.09,6.04),BLUE)
    f.box(Vector3(0,0.87,3),Vector3(1.22,1.76,0.19),RED)
    for side in [-1,1]:
        f.box(Vector3(side*0.26,0.85,3.11),Vector3(0.46,1.58,0.05),Color("#de7223"))
    f.box(Vector3(1,3.31,0),Vector3(0.115,1.89,0.115),DARK)
    f.finish(ger,"fordGer",170)
    for p in [Vector2(-413,91),Vector2(-419,94),Vector2(-425,89)]:
        var horse:=pivot(bank,w.ground(p))
        paddock[horse]=p
        horse.rotation.y=sin(p.x)*PI
        animal(horse,"horse")
    for z in [85,97]:
        var prev:=Vector3.ZERO
        for i in 10:
            var post:Vector3=w.ground(Vector2(-431+i*2.6,z))
            f.box(post+Vector3.UP*0.58,Vector3(0.14,1.54,0.14),WOOD)
            if i>0:
                for h in [0.46,1.05]:
                    f.box((prev+post)*0.5+Vector3.UP*h,Vector3(prev.distance_to(post),0.11,0.08),WOOD,atan2(post.y-prev.y,2.6))
            prev=post
    f.finish(bank,"paddock",145)
    var rng:=RandomNumberGenerator.new()
    rng.seed=8026
    var grove:=MultiMesh.new()
    grove.transform_format=MultiMesh.TRANSFORM_3D
    grove.use_colors=true
    grove.mesh=w.terrain.khangai.meshes[1]
    grove.instance_count=36
    for i in grove.instance_count:
        var x:=rng.randf_range(-456,-359)
        var z:float=w.terrain.trip_center(x)+rng.randf_range(23,46)*(1 if i%2 else -1)
        var base:Vector3=w.ground(Vector2(x,z))
        var h:=rng.randf_range(.54,1.18)
        var b:=Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3(h,h,h))
        grove.set_instance_transform(i,Transform3D(b,base))
        grove.set_instance_color(i,[Color(1.6,.86,.32),Color(.65,.85,.72),Color(1.48,1.15,.47)][i%3])
    var trees:=MultiMeshInstance3D.new()
    trees.name="AutumnLarches"
    trees.multimesh=grove
    trees.visibility_range_end=180
    trees.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    bank.add_child(trees)
    riverbank(bank,rng)

func riverbank(bank:Node3D,rng:RandomNumberGenerator) -> void:
    # Keep the central crossing clear. Bake scenery into one mesh per bank.
    var wind:=ShaderMaterial.new()
    wind.shader=preload("res://assets/textures/terrain/reeds.gdshader")
    var budget:=42 if Settings.values.performance_mode else 120
    for side in [-1,1]:
        for i in budget:
            var z:=90.0+rng.randf_range(3.8,28)*(1 if i%2 else -1)
            var x:float=-360+12*sin(z*0.015)+side*rng.randf_range(3.3,7.8)
            var base:Vector3=w.ground(Vector2(x,z))
            if i%3==0:
                base.y=maxf(base.y,-3.89)
                var size:=rng.randf_range(0.22,0.86)
                var stone:Color=[Color("#655952"),Color("#938273"),Color("#4d5354")][i%5%3]
                f.oval(base,Vector3(size,size*0.6,size*1.21),stone,rng.randf_range(-0.5,0.5))
            else:
                base.y=maxf(base.y,-3.88)
                for stem in 5:
                    var h:=rng.randf_range(0.24,0.63)
                    f.part("box",base+Vector3((stem-2)*0.063,h*0.38,rng.randf_range(-0.08,0.08)),
                        Vector3(0.028,h,0.024),Color("#ae8c49").darkened(stem*0.06),
                        Vector3(rng.randf_range(-0.3,0.3),0,(2-stem)*0.24),true)
                if i%4==1:
                    var stalk:=base+Vector3(.04,0,.05)
                    var h:=.76+.13*sin(i*2.4)
                    f.part("box",stalk+Vector3.UP*h*.46,Vector3(.019,h,.019),Color("#7f893e"),Vector3.ZERO,true)
                    f.part("tube",stalk+Vector3.UP*h,Vector3(.052,.19,.052),Color("#66391d"),Vector3.ZERO,true)
        # Keep gravel in the existing bank batch, away from the wheel path.
        for patch in (5 if Settings.values.performance_mode else 14):
            var z:=90.+rng.randf_range(2.6,15.)*(1 if patch%2 else -1)
            for pebble in 6:
                var y:=z+rng.randf_range(-.45,.45)
                var x:float=-360+12*sin(y*.015)+side*rng.randf_range(3.76,4.65)
                var p:Vector3=w.ground(Vector2(x,y))
                p.y=maxf(-3.82,p.y)
                var d:=rng.randf_range(.075,.28)
                f.oval(p,Vector3(d,d*.55,d*.86),Color("#a08e79").darkened(.09*pebble))
        var shore:=f.finish(bank,"shore"+str(side),90)
        if not Settings.values.performance_mode: shore.material_override=wind

func cross_road(dt:float) -> void:
    if crossing_time>=18: return
    var car:Vector3=w.vehicle.position
    if crossing_time==0:
        if Vector2(car.x+282,car.z-w.terrain.trip_center(-282)).length()>58: return
        w.tell("Зам дээр мал байна • Хурдаа сааруул")
    crossing_time+=dt
    for i in crossing.size():
        var ewe:=crossing[i]
        var x:=ewe.position.x
        var z:float=w.terrain.trip_center(x)
        var offset:=ewe.position.z-z
        if offset>=9: continue
        if absf(car.x-x)<9 and offset < -3.3: continue
        ewe.rotation.y=PI
        ewe.position=w.ground(Vector2(x,ewe.position.z+dt*1.65))

func pass_cairn() -> void:
    var z:float=w.career.SITES.Pass.y
    var point:=Vector2(w.terrain.road_center(z)+8.5,z)
    var mound:=pivot(self,w.ground(point))
    mound.name="PassOvoo"
    for tier in 4:
        var count:=12-tier*3
        var r:=1.05-tier*0.26
        for i in count:
            var angle:=float(i)*TAU/count+tier*0.72
            var p:=Vector3(r*cos(angle),0.13+tier*0.28,r*sin(angle))
            f.oval(p,Vector3(0.64,0.43,0.58),Color("#756f66").lightened((i%3)*0.1))
    f.box(Vector3.UP*1.52,Vector3(0.086,3.1,0.086),WOOD)
    for i in 5:
        f.box(Vector3(0.38,2.83-i*0.22,0),Vector3(0.87,0.11,0.05),Color("#187bdf") if i%2==0 else CREAM,-0.12*i)
    f.finish(mound,"pass-cairn",130)
