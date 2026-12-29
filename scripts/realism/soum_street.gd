extends StaticBody3D

const Forms=preload("res://scripts/steppe/forms.gd")
const TRIM:=Color("#f4eedc")
const IRON:=Color("#455259")
const WOOD:=Color("#93623c")
var forms=Forms.new()
var glass=Forms.new()
var lights:Array[OmniLight3D]=[]

func solid(p:Vector3,size:Vector3) -> void:
    var shape:=CollisionShape3D.new()
    shape.shape=BoxShape3D.new()
    shape.shape.size=size
    shape.position=p
    add_child(shape)

func fence(p:Vector3,length:int,along_x:bool) -> void:
    var axis:=Vector3.RIGHT if along_x else Vector3.BACK
    var dims:=Vector3(.49,1.54,.09) if along_x else Vector3(.09,1.54,.49)
    for side in [-1,1]:
        for y in [.36,1.19]:
            forms.box(p+Vector3.UP*y+axis.rotated(Vector3.UP,PI/2)*.055*side,Vector3(length,.09,.04) if along_x else Vector3(.04,.09,length),WOOD.darkened(.3))
    for i in length*2:
        var at:=p+axis*(i*.5+.25-length*.5)
        forms.box(at+Vector3.UP*.77,dims,WOOD.darkened(.04*(i%4)))
    for i in range(0,length+1,2):
        forms.box(p+axis*(i-length*.5)+Vector3.UP*.84,Vector3(.16,1.68,.16),IRON)
    solid(p+Vector3.UP*.77,Vector3(length,1.54,.14) if along_x else Vector3(.14,1.54,length))

func house(z:float,tint:Color) -> void:
    var base:=Vector3(85,0,z)
    forms.box(base+Vector3.UP*1.6,Vector3(7,3.2,9),Color("#cfab79"))
    solid(base+Vector3.UP*1.6,Vector3(7,3.2,9))
    for side in [-1,1]:
        forms.part("box",base+Vector3(0,3.93,side*2.45),Vector3(7.9,.17,5.25),tint,Vector3(side*.32,0,0))
        var win:=base+Vector3(-3.54,1.73,side*2.47)
        forms.box(win,Vector3(.13,1.51,1.64),TRIM)
        for half in [-1,1]:
            glass.box(win+Vector3(-.08,0,half*.37),Vector3(.06,1.26,.65),Color.WHITE)
    for i in 10:
        forms.box(base+Vector3(0,3.25+i*.15,0),Vector3(7,.16,9.-i*.9),WOOD)
    forms.box(base+Vector3(2,4.4,1.6),Vector3(.48,2.2,.48),IRON)
    forms.box(base+Vector3(-3.56,1.1,0),Vector3(.16,2.2,1.28),tint)
    forms.box(base+Vector3(-3.91,.12,0),Vector3(.8,.24,1.7),IRON)
    for side in [-1,1]:
        fence(Vector3(83,0,z+side*8),18,true)
        fence(Vector3(74,0,z+side*5),6,false)
    fence(Vector3(92,0,z),16,false)

func build(world) -> void:
    name="SoumStreet"
    position.y=world.ground(Vector2(20,-80)).y
    for i in 3:
        house(-101.+18*i,[Color("#934332"),Color("#317380"),Color("#415e47")][i])
    # Power line on the north pavement. Sag each span, keeping the poles off the road.
    for i in 5:
        var pole:=Vector3(30+i*15,0,-128)
        forms.box(pole+Vector3.UP*3.5,Vector3(.2,7,.2),IRON)
        forms.box(pole+Vector3.UP*6.7,Vector3(.13,.16,1.8),WOOD)
        forms.box(pole+Vector3(0,5.42,.87),Vector3(.11,.12,1.8),IRON)
        glass.box(pole+Vector3(0,5.3,1.7),Vector3(.67,.18,.39),Color.WHITE)
        if i%2==1:
            var light:=OmniLight3D.new()
            light.position=pole+Vector3(0,5.,2.)
            light.light_color=Color("#ffd59a")
            light.omni_range=16
            light.light_energy=4
            light.hide()
            add_child(light)
            lights.append(light)
        for side in [-1,1]:
            var anchor:=pole+Vector3(0,6.9,.68*side)
            forms.box(anchor,Vector3(.13,.28,.13),TRIM)
            if i==4: continue
            for j in 6:
                var a:=anchor+Vector3(j*2.5,-.56*sin(j*PI/6.),0)
                var b:=anchor+Vector3((j+1)*2.5,-.56*sin((j+1)*PI/6.),0)
                forms.box((a+b)*.5,Vector3(a.distance_to(b),.038,.038),IRON,atan2(b.y-a.y,2.5))
    # Raised paving and a bus shelter outside the school.
    forms.box(Vector3(61,.055,-129.5),Vector3(64,.11,4),Color("#adaba3"))
    for x in [49.,53.]:
        forms.box(Vector3(x,1.35,-129),Vector3(.11,2.7,1.75),IRON)
    forms.box(Vector3(51,2.71,-129),Vector3(4.6,.19,2.35),Color("#157284"))
    forms.box(Vector3(51,.51,-129.4),Vector3(4,.16,.62),WOOD)
    solid(Vector3(51,1.35,-129),Vector3(4,2.7,1.75))
    if world.terrain.trip_road:
        for x in [49,55,58,63]:
            var bollard:=Vector3(x,.36,-112.55)
            forms.part("tube",bollard,Vector3(.17,.72,.17),IRON)
            forms.part("tube",bollard+Vector3.UP*.23,Vector3(.18,.11,.18),TRIM)
            solid(bollard,Vector3(.18,.72,.18))
    forms.finish(self,"street",218)
    glass.finish(self,"windows",165).material_override=world.terrain.window_glass

func set_night(night:bool) -> void:
    for light in lights: light.visible=night and not Settings.values.performance_mode
