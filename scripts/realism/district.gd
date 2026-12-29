extends Node3D

var w
var street:=preload("res://scripts/realism/soum_street.gd").new()
var people: Array[Node3D] = []
var lamps: Array[OmniLight3D] = []
var phase := 0.0
var center:Vector3
const STEEL := Color("#344554")
const JADE := Color("#20837c")

func setup(scene) -> void:
    w=scene
    add_child(street)
    street.build(w)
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
        var base:Vector3=w.ground(Vector2(54,[-104,-85,-65][i]))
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
            # The two former fence lines at -76 and -72 straddle the new link.
            if absf(base.z+s*7+76)<5: continue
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

    if w.terrain.trip_road:
        for x in [52,60]:
            var car:=StaticBody3D.new()
            car.name="Parked%d"%x
            add_child(car)
            car.position=w.ground(Vector2(x,-115.7))
            car.rotation.y=PI/2 if x==52 else -PI/2
            var hull:=CollisionShape3D.new()
            hull.shape=BoxShape3D.new()
            car.add_child(hull)
            var f=preload("res://scripts/steppe/forms.gd").new()
            var shell:=preload("res://scripts/vehicles/coach.gd").new()
            shell.name="ParkedShell"
            shell.process_mode=Node.PROCESS_MODE_DISABLED
            shell.position.y=.47
            car.add_child(shell)
            shell.assemble(null,0 if x==52 else 6,null)
            shell.shader.set_shader_parameter("paint",Color("#646948") if x==52 else Color("#194079"))
            for part in shell.find_children("*","MeshInstance3D",true,false):
                part.visibility_range_end=115
            hull.shape.size=Vector3(2.1,2.04,4.3 if x==52 else 4.9)
            hull.position.y=1.07
            for side in [-1,1]:
                for axle in [-1,1]:
                    var hub:=Vector3(.94*side,.425,1.35*axle)
                    for ring in [[.84,.29,0.,Color("#202122")],[.49,.04,.15,Color.SILVER],[.22,.05,.18,STEEL]]:
                        f.part("tube",hub+Vector3.RIGHT*side*ring[2],Vector3(ring[0],ring[1],ring[0]),ring[3],Vector3(0,0,PI/2))
            f.finish(car,car.name,115)
            var pad:=Vector3(0,.019,0)
            f.box(pad,Vector3(5.75,.032,8),Color("#a48765"))
            for side in [-1,1]:
                f.box(pad+Vector3(side,.02,0),Vector3(.33,.01,8),Color("#917557"))
            var rng:=RandomNumberGenerator.new()
            rng.seed=x
            for i in 86:
                var stone:=pad+Vector3(rng.randf_range(-2.8,2.8),.023,rng.randf_range(-3.95,3.95))
                f.box(stone,Vector3(.07,.019,.11)*rng.randf_range(.5,1.6),Color("#c2ab8c") if i%2 else Color("#806950"))
            f.finish(car,"Gravel%d"%x,180)

func civic_building(title: String, location: Vector2, trim: Color, bays: int) -> void:
    var building := StaticBody3D.new()
    building.name = title
    add_child(building)
    building.position = w.ground(location)
    var width := bays * 2.0
    var size := Vector3(width, 4, 7)
    var windows=preload("res://scripts/steppe/forms.gd").new()
    var facade=preload("res://scripts/steppe/forms.gd").new()
    facade.box(Vector3.UP*2,size,Color("#e2d7bb"))
    facade.box(Vector3.UP*0.25,Vector3(width+0.08,0.5,7.08),STEEL)
    facade.box(Vector3.UP*4.3,Vector3(width+0.34,0.4,7.25),STEEL)
    var collision := CollisionShape3D.new()
    var shell := BoxShape3D.new()
    shell.size = size
    collision.shape = shell
    collision.position.y = 2
    building.add_child(collision)
    facade.box(Vector3.UP * 4, Vector3(width+0.6,0.35,7.6), trim)
    for bay in bays:
        var x := 2.0 * bay - width / 2 + 1
        if bay == 0:
            facade.box(Vector3(x,1.1,3.53),Vector3(1.25,2.2,0.12),trim)
        else:
            if bay%2==1:
                windows.box(Vector3(x,1.95,3.596),Vector3(1.39,1.19,.01),Color.WHITE)
            facade.box(Vector3(x,1.95,3.53),Vector3(1.45,1.25,0.12),Color("#536d79"))
            facade.box(Vector3(x,1.95,3.61),Vector3(0.055,1.29,0.06),Color.WHITE)
            facade.box(Vector3(x,2.24,3.61),Vector3(1.47,0.055,0.06),Color.WHITE)
            facade.box(Vector3(x,1.28,3.62),Vector3(1.64,0.09,0.26),STEEL)
    var door:=1.0-width/2
    facade.box(Vector3(door,1.45,3.61),Vector3(0.99,1.13,0.06),STEEL)
    facade.box(Vector3(door,2.42,4.04),Vector3(2.16,0.15,1.24),trim)
    for side in [-1,1]:
        facade.box(Vector3(door+side*0.95,1.2,4.5),Vector3(0.09,2.4,0.09),STEEL)
        facade.box(Vector3(side*(width/2-0.12),2,3.54),Vector3(0.23,4,0.14),trim)
    for step in 3:
        facade.box(Vector3(door,0.055+step*0.11,4.5-step*0.33),Vector3(1.87,0.11,1.0),Color("#8e9596"))
    if title=="Эмнэлэг":
        for dims in [Vector3(0.24,0.78,0.1),Vector3(0.78,0.24,0.1)]:
            facade.box(Vector3(door,3.38,3.6),dims,trim)
    elif title=="Сургууль":
        facade.box(Vector3(door,3.42,3.6),Vector3(0.84,0.84,0.1),Color.WHITE)
        facade.box(Vector3(door,3.56,3.67),Vector3(0.05,0.32,0.04),STEEL)
        facade.box(Vector3(door+0.1,3.42,3.67),Vector3(0.24,0.05,0.04),STEEL)
    else:
        for column in bays:
            facade.box(Vector3(column*2-width/2+0.1,1.65,3.69),Vector3(0.17,3.3,0.25),trim)
    if title=="Сургууль":
        facade.box(Vector3(0,5.88,0),Vector3(width,3.1,7),Color("#edcc9a"))
        for bay in bays:
            var win:=Vector3(2.*bay-width/2+1,5.91,3.55)
            facade.box(win,Vector3(1.6,1.8,.14),Color.WHITE)
            for side in [-1,1]:
                facade.box(win+Vector3(side*.355,0,.09),Vector3(.62,1.57,.07),Color("#436582"))
        facade.box(Vector3(0,7.53,0),Vector3(width+.5,.24,7.6),trim)
        shell.size.y=7.5
        collision.position.y=3.75
    elif title=="Эмнэлэг":
        for side in [-1,1]:
            facade.part("box",Vector3(0,4.97,side*1.9),Vector3(width+.75,.22,4.1),trim,Vector3(side*.28,0,0))
        facade.box(Vector3(0,4.81,0),Vector3(width,.76,2.35),trim)
    var panes:=windows.finish(self,"panes",145)
    panes.position=building.position
    panes.material_override=w.terrain.window_glass
    facade.finish(building,"facade",210)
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
    street.set_night(w.get_node("World/Sun").light_energy<.32)
    phase+=dt
    for i in people.size():
        var a:=phase*0.21+i*1.74
        var person:=people[i]
        person.visible=i<Settings.values.pedestrian_count
        person.position=center+Vector3(16 if i%2 else 7,0,10*sin(a))
        person.rotation.y=PI if cos(a)<0 else 0.0
        if w.terrain.trip_road and i<2:
            var t:=phase*.13+i*PI
            person.position=w.ground(Vector2(70+11*sin(t),-129.4-i*1.2))
            person.rotation.y=PI/2 if cos(t)>0 else -PI/2
            a=t
        for j in 2: person.get_child(j+2).rotation.x=sin(phase*6+j*PI)*0.46*cos(a)
        lamps[i].visible=not Settings.values.performance_mode and w.get_node("World/Sun").light_energy<0.32
