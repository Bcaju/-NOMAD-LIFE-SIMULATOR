extends Node
const Roads=preload("res://scripts/world/soum_roads.gd")
const Atlas=preload("res://scripts/frontier/atlas.gd")

func _ready() -> void:
    if OS.get_environment("NOMAD_TEST")!="1":
        get_tree().quit(1)
        return
    get_tree().set_meta("showroom_launch",{"kind":"free","model":1,"place":"Town"})
    var w=preload("res://scenes/world/open_world_v7.tscn").instantiate()
    add_child(w)
    var v=w.vehicle
    var places:={}
    for site in Atlas.DATA["Архангай"][1]: places[site[0]]=Atlas.locate(site)
    var start:Vector2=places["Их тамир"]
    var end:Vector2=places["Эрдэнэбулган"]
    var connected:=true
    for p in Roads.points:
        if not Roads.near(p): connected=false
    for edge in Roads.links:
        var a:=Vector2(edge.x,edge.y)
        var b:=Vector2(edge.z,edge.w)
        var steps:=ceili(a.distance_to(b)/3)
        for i in steps:
            var p:=a.lerp(b,float(i)/steps)
            if not v.SurfaceProfile.paved(p.x,p.y): connected=false
    print("Roads ",Roads.points.size()," / ",Roads.links.size()," stride ",Roads.stride)
    if not connected or Roads.points.size()!=339:
        print("FAIL: settlement links")
        get_tree().quit(1)
        return
    print("PASS: asphalt across settlement network")
    v.position=w.ground(start)+Vector3.UP*0.75
    v.rotation.y=atan2(end.x-start.x,end.y-start.y)
    w.terrain.vehicle=v
    w.terrain.update_chunks(v.position)
    for i in 60: await get_tree().physics_frame
    var pad=v.mobile_controls
    pad.set_physics_process(false)
    pad.set_process(false)
    v.transmission.switch(v,true)
    v.motor.start_engine()
    v.transmission.select_range(v,"D")
    var paved:=true
    for frame in 2400:
        await get_tree().physics_frame
        var p:=Vector2(v.position.x,v.position.z)
        var delta:=end-p
        if not Roads.near(p): paved=false
        pad.steering_input=clampf(2*wrapf(atan2(delta.x,delta.y)-v.rotation.y,-PI,PI),-1,1)
        pad.gas=1 if v.linear_velocity.length()<8 else 0
        if frame%300==0: print(frame," ",v.position)
        if delta.length()<6 and paved:
            print("PASS: LC80 Ikhtamir to Erdenebulgan on asphalt")
            get_tree().quit()
            return
    print("FAIL: LC80 route ",v.position," paved ",paved)
    get_tree().quit(1)
