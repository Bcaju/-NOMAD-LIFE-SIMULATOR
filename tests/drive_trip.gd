extends Node
var failures:=0
func check(ok:bool,label:String) -> void:
    print("PASS: " if ok else "FAIL: ",label)
    if not ok: failures+=1

func _ready() -> void:
    if OS.get_environment("NOMAD_TEST")!="1":
        get_tree().quit(1)
        return
    get_tree().set_meta("showroom_launch",{"kind":"ikhtamir","model":4,"place":"Town"})
    var w=preload("res://scenes/world/open_world_v7.tscn").instantiate()
    await get_tree().process_frame
    get_tree().root.add_child(w)
    get_tree().current_scene=w
    for i in 60: await get_tree().physics_frame
    var r=w.ikhtamir
    var v=w.vehicle
    var controls=v.mobile_controls
    controls.set_physics_process(false)
    controls.set_process(false)
    v.transmission.switch(v,true)
    v.motor.start_engine()
    v.transmission.select_range(v,"D")
    for frame in 9000:
        await get_tree().physics_frame
        var offset:Vector2=w.map.destination-r.position()
        var speed:float=v.linear_velocity.length()
        var angle:=wrapf(atan2(offset.x,offset.y)-v.rotation.y,-PI,PI)
        controls.steering_input=clampf(angle*2,-1,1)
        var stopping:bool=r.stage in [r.Stage.PUMP,r.Stage.HOME] and offset.length()<7
        var limit:=5.0 if absf(angle)>0.4 or offset.length()<25 else 10.0
        controls.gas=1 if speed<limit and not stopping else 0
        controls.braking=1 if stopping or speed>limit+2 else 0
        if frame%600==0: print("Trip ",frame," ",r.stage," ",v.position)
        if stopping and speed<0.3 and r.stage==r.Stage.PUMP:
            v.motor.stop_engine()
            w.drive_hud.perform("Context")
            v.motor.start_engine()
            v.transmission.select_range(v,"D")
        if r.stage==r.Stage.DONE: break
    print("Trip distance ",r.driven," m")
    check(r.stage==r.Stage.DONE,"LC80 drives to camp using pedals and steering")
    check(r.driven>480 and r.driven<650,"LC80 trip within expected distance")
    get_tree().quit(failures)
