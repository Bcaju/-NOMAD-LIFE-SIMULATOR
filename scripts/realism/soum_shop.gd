extends StaticBody3D

const STEEL:=Color("#263f49")
const CREAM:=Color("#f2e3c7")
const GREEN:=Color("#097461")
var f=preload("res://scripts/steppe/forms.gd").new()

func solid(p:Vector3,d:Vector3,c:Color) -> void:
    f.box(p,d,c)
    var shape:=CollisionShape3D.new()
    shape.shape=BoxShape3D.new()
    shape.shape.size=d
    shape.position=p
    add_child(shape)

func label_at(text:String,p:Vector3,scale_:float) -> void:
    var sign:=Label3D.new()
    sign.text=text
    sign.position=p
    sign.pixel_size=scale_
    sign.font_size=48
    sign.outline_size=3
    sign.visibility_range_end=80
    add_child(sign)

func build() -> void:
    name="TownWall"
    solid(Vector3(0,1.8,-3),Vector3(10,3.6,.2),CREAM)
    solid(Vector3(0,3.64,0),Vector3(10.5,.38,6.7),GREEN)
    f.box(Vector3(0,.01,0),Vector3(10,.02,6),Color("#bd956a"))
    for side in [-1,1]:
        solid(Vector3(4.95*side,1.8,0),Vector3(.2,3.6,6),CREAM)
        solid(Vector3(3*side,1.8,3),Vector3(4,3.6,.2),CREAM)
        f.box(Vector3(3*side,1.72,3.12),Vector3(3.45,2.1,.08),Color("#42637b"))
        f.box(Vector3(3*side,1.72,3.19),Vector3(.09,2.1,.06),CREAM)
        f.box(Vector3(3*side,2.83,3.51),Vector3(3.7,.13,.96),GREEN)
        solid(Vector3(4.3*side,1.,0),Vector3(.85,2.,4.6),WOOD)
    f.box(Vector3(0,3.21,3.15),Vector3(10.45,.78,.32),GREEN)
    label_at("ХҮНСНИЙ ДЭЛГҮҮР",Vector3(0,3.21,3.34),.012)
    solid(Vector3(0,.54,-1.1),Vector3(5.8,1.08,.84),GREEN)
    f.box(Vector3(0,1.1,-1.1),Vector3(6,.1,1),CREAM)
    f.box(Vector3(-1,1.34,-1.1),Vector3(.63,.41,.16),STEEL)
    label_at("ХҮНС   •   ₮500",Vector3(0,.78,-.66),.008)
    f.box(Vector3(0,1.6,-2.68),Vector3(8.2,3,.4),WOOD)
    for row in 4:
        var y:=.78+row*.61
        f.box(Vector3(0,y,-2.41),Vector3(8.2,.07,.45),CREAM)
        for col in 18:
            var tint:Color=[Color("#e9bd50"),Color("#ab4133"),Color("#386f90"),CREAM][(row+col/3)%4]
            f.box(Vector3(-3.74+.44*col,y+.24,-2.36),Vector3(.33,.4,.24),tint)
            f.box(Vector3(-3.74+.44*col,y+.23,-2.22),Vector3(.28,.13,.03),CREAM)
    # Clerk behind the till, facing the doorway.
    var skin:=Color("#c38965")
    var apron:=Color("#235079")
    f.part("coat",Vector3(0,1.17,-1.87),Vector3(.55,.64,.37),apron)
    f.oval(Vector3(0,1.64,-1.87),Vector3(.36,.43,.34),skin)
    f.oval(Vector3(0,1.77,-1.92),Vector3(.39,.27,.38),STEEL)
    f.box(Vector3(.1,1.37,-1.69),Vector3(.12,.06,.02),CREAM)
    for side in [-1,1]:
        f.oval(Vector3(.066*side,1.65,-1.71),Vector3(.032,.024,.022),STEEL)
        f.oval(Vector3(.25*side,1.3,-1.68),Vector3(.16,.18,.56),apron,.55)
        f.oval(Vector3(.25*side,1.21,-1.4),Vector3(.14,.11,.18),skin)
        f.box(Vector3(.12*side,.49,-1.87),Vector3(.18,.98,.21),STEEL)
    f.box(Vector3(0,1.56,-1.71),Vector3(.07,.013,.015),WOOD)
    for i in 3:
        var bottle:=Vector3(.83+.19*i,1.31,-1.05)
        f.part("tube",bottle,Vector3(.14,.32,.14),CREAM)
        f.part("tube",bottle+Vector3.UP*.18,Vector3(.08,.05,.08),GREEN)
        f.part("tube",bottle,Vector3(.145,.14,.145),apron)
    f.finish(self,"shop",175)
    var lamp:=OmniLight3D.new()
    lamp.position=Vector3(0,2.8,.3)
    lamp.omni_range=6
    lamp.light_energy=2.4
    lamp.light_color=Color("#ffeac4")
    lamp.visible=not Settings.values.performance_mode
    add_child(lamp)

const WOOD:=Color("#845c3d")
