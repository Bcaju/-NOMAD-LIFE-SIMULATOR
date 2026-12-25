extends Node3D

var w
var people: Array[Node3D] = []
var lamps: Array[OmniLight3D] = []
var phase := 0.0
var center:Vector3
const STEEL := Color("#344554")
const JADE := Color("#20837c")

func setup(scene) -> void:
    w=scene
    center=w.ground(Vector2(20,-85))
    var arch:Vector3 = w.ground(w.career.SITES.Wash)
    for s in [-1,1]:
        w.block(self,arch+Vector3(s*2.65,1.85,0),Vector3(0.38,3.7,5.5),STEEL)
        for z in [-2,2]:
            w.block(self,arch+Vector3(s*2.38,1.76,z),Vector3(0.22,3.52,0.32),JADE)
    w.block(self,arch+Vector3.UP*3.85,Vector3(5.8,0.54,5.8),JADE)
    for s in [-1,1]:
        var label := Label3D.new()
        label.text="УГААЛГА   •   ₮200"
        label.position=arch+Vector3(0,3.85,2.97*s)
        label.rotation.y=PI if s<0 else 0
        label.pixel_size=0.011
        label.visibility_range_end=86
        add_child(label)
    for i in 4:
        var p:Vector3=w.ground(Vector2(2 if i%2==0 else 38,-99 if i<2 else -62))
        w.block(self,p+Vector3.UP*2.9,Vector3(0.14,5.8,0.14),STEEL)
        w.block(self,p+Vector3.UP*5.8,Vector3(0.68,0.16,0.68),Color.LIGHT_YELLOW)
        var bulb := OmniLight3D.new()
        bulb.position=p+Vector3.UP*5.4
        bulb.omni_range=15
        bulb.light_color=Color("#ffe1aa")
        bulb.light_energy=4
        bulb.hide()
        add_child(bulb)
        lamps.append(bulb)
        var person := Node3D.new()
        add_child(person)
        people.append(person)
        w.block(person,Vector3.UP*1.08,Vector3(0.51,0.78,0.35),[Color.MAROON,JADE,Color.ROYAL_BLUE,Color.PERU][i])
        w.block(person,Vector3.UP*1.63,Vector3.ONE*0.327,Color.TAN)
        for s in [-1,1]:
            var hip := Node3D.new()
            hip.position=Vector3(s*0.133,0.79,0)
            person.add_child(hip)
            w.block(hip,Vector3.DOWN*0.39,Vector3(0.193,0.78,0.227),STEEL)
    for i in 3:
        var base:Vector3=w.ground(Vector2(54,-101+i*18))
        for j in 3:
            var ger := MeshInstance3D.new()
            var mesh := CylinderMesh.new()
            mesh.bottom_radius=[4.3,4.45,0.71][j]
            mesh.top_radius=[4.3,0.82,0.71][j]
            mesh.height=[2.2,1.52,0.21][j]
            mesh.radial_segments=24
            ger.mesh=mesh
            ger.position=base+Vector3.UP*[1.1,2.96,3.8][j]
            ger.material_override=StandardMaterial3D.new()
            ger.material_override.albedo_color=Color.FLORAL_WHITE if j<2 else Color.STEEL_BLUE
            add_child(ger)
        w.block(self,base+Vector3(-4.28,0.92,0),Vector3(0.23,1.84,1.31),Color.CHOCOLATE)
        for s in [-1,1]:
            for y in [0.48,1.06]:
                w.block(self,base+Vector3(0,y,s*7),Vector3(15,0.14,0.14),Color.SADDLE_BROWN)
            for x in range(-7,8,3):
                w.block(self,base+Vector3(x,0.65,s*7),Vector3(0.17,1.3,0.17),Color.SADDLE_BROWN)
    civic_building("Сургууль", Vector2(40,-137), Color("#c78b51"), 7)
    civic_building("Эмнэлэг", Vector2(62,-137), Color("#4f998c"), 5)
    civic_building("Банк", Vector2(80,-137), Color("#486985"), 4)
    for bot in w.traffic:
        for s in [-1,1]:
            for end in [-1,1]:
                w.block(bot,Vector3(s*0.86,0.32,end*1.28),Vector3(0.27,0.57,0.55),Color.BLACK)
                w.block(bot,Vector3(s*0.61,0.65,end*2.02),Vector3(0.35,0.16,0.05),Color.RED if end<0 else Color.IVORY)

func civic_building(title: String, location: Vector2, trim: Color, bays: int) -> void:
    var building := StaticBody3D.new()
    building.name = title
    add_child(building)
    building.position = w.ground(location)
    var width := bays * 2.0
    var size := Vector3(width, 4, 7)
    w.block(building, Vector3.UP * 2, size, Color("#e2d7bb"))
    var collision := CollisionShape3D.new()
    var shell := BoxShape3D.new()
    shell.size = size
    collision.shape = shell
    collision.position.y = 2
    building.add_child(collision)
    w.block(building, Vector3.UP * 4, Vector3(width+0.6,0.35,7.6), trim)
    for bay in bays:
        var x := 2.0 * bay - width / 2 + 1
        if bay == 0:
            w.block(building, Vector3(x,1.1,3.53),Vector3(1.25,2.2,0.12),trim)
        else:
            w.block(building, Vector3(x,1.95,3.53),Vector3(1.45,1.25,0.12),Color("#536d79"))
    var sign := Label3D.new()
    sign.text = title
    sign.position = Vector3(0,3.45,3.57)
    sign.pixel_size = 0.013
    sign.modulate = Color("#26333c")
    sign.visibility_range_end = 90
    building.add_child(sign)

func _process(dt:float) -> void:
    if w==null: return
    visible=w.actor().position.distance_squared_to(center)<220*220
    if not visible: return
    phase+=dt
    for i in people.size():
        var a:=phase*0.21+i*1.74
        var person:=people[i]
        person.position=center+Vector3(16 if i%2 else 7,0,10*sin(a))
        person.rotation.y=PI if cos(a)<0 else 0.0
        for j in 2: person.get_child(j+2).rotation.x=sin(phase*6+j*PI)*0.46*cos(a)
        lamps[i].visible=not Settings.values.performance_mode and w.get_node("World/Sun").light_energy<0.32
