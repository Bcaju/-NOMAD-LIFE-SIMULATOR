extends RefCounted

const Forms=preload("res://scripts/steppe/forms.gd")
const WHITE:=Color("#ece8db")
const INK:=Color("#232930")
const AMBER:=Color("#ffad28")
const STEEL:=Color("#959fa3")

static func bridge(parent:Node3D) -> void:
    var deck:=StaticBody3D.new()
    deck.name="ValleyBridge"
    deck.position=Vector3(-360,-2.49,0)
    parent.add_child(deck)
    var f=Forms.new()
    var slab:=CollisionShape3D.new()
    slab.name="Deck"
    slab.shape=BoxShape3D.new()
    slab.shape.size=Vector3(28,.36,7.4)
    slab.position.y=-.18
    deck.add_child(slab)
    f.box(Vector3(0,-.18,0),slab.shape.size,STEEL)
    f.box(Vector3(0,.006,0),Vector3(28,.012,6.6),Color("#41454a"))
    for lane in [-3,0,3]:
        f.box(Vector3(0,.018,lane),Vector3(28,.012,.13),WHITE)
    for pier in [-9,9]:
        f.box(Vector3(pier,-1.55,0),Vector3(.74,2.4,6.5),STEEL)

    for side in [-1,1]:
        var z:float=side*3.39
        for i in 15:
            var post:=Vector3(i*2-14,.48,z)
            f.box(post,Vector3(.16,1.04,.19),STEEL)
            if i%2==0: f.box(post+Vector3.UP*.53,Vector3(.18,.1,.21),AMBER)
        for h in [.39,.89]:
            f.box(Vector3(0,h,z),Vector3(28,.12,.15),STEEL)
        f.box(Vector3(0,.084,z),Vector3(28,.17,.32),WHITE)
        var rail:=CollisionShape3D.new()
        rail.shape=BoxShape3D.new()
        rail.shape.size=Vector3(28,1.02,.32)
        rail.position=Vector3(0,.51,z)
        deck.add_child(rail)
        for i in 14:
            f.box(Vector3(i*2-13,.09,z),Vector3(.99,.18,.33),INK)
    f.finish(deck,"bridge",210)

static func post(f,p:Vector3) -> void:
    f.box(p+Vector3.UP*.34,Vector3(.16,1.02,.16),WHITE)
    f.box(p+Vector3.UP*.71,Vector3(.17,.22,.17),INK)
    f.box(p+Vector3.UP*.71,Vector3(.084,.085,.18),AMBER)

static func build(t,body:StaticBody3D,key:Vector2i) -> void:
    var o:=body.position
    if o.z>=-100 or absf(o.x+50)>100: return
    var f=Forms.new()
    var count:=0
    for i in 5:
        var z:=o.z+i*20.+10.
        var center:float=t.road_center(z)
        for side in [-1,1]:
            var x:float=center+side*4.16
            if x<o.x or x>=o.x+100 or t.SurfaceProfile.Roads.near(Vector2(x,z),5.): continue
            var p:=Vector3(x,t.terrain_height(x,z),z)-o
            post(f,p)
            count+=1
            if side==-1 and z in [-3310.,-3590.,-3770.]:
                f.box(p+Vector3.UP*1.23,Vector3(.075,2.5,.075),STEEL)
                f.box(p+Vector3.UP*2.25,Vector3(1.96,.68,.08),WHITE)
                f.box(p+Vector3.UP*2.25,Vector3(1.89,.61,.09),Color("#145890"))
                var sign:=Label3D.new()
                sign.text="ДАВАА" if z==-3590 else "ДАВАА  ↑" if z==-3310 else "УРУУ  ↓"
                sign.position=p+Vector3(0,2.25,.055)
                sign.font_size=50
                sign.pixel_size=.007
                sign.outline_size=0
                sign.visibility_range_end=90
                body.add_child(sign)
    if count>0:
        f.finish(body,"posts",180).name="RoadPosts"
