extends Node

func _ready() -> void:
    if OS.get_environment("NOMAD_TEST")!="1":
        get_tree().quit(1)
        return
    get_tree().set_meta("showroom_launch",{"kind":"ikhtamir","model":1,"place":"Town"})
    var w=preload("res://scenes/world/open_world_v7.tscn").instantiate()
    add_child(w)
    var v=w.vehicle
    v.position=w.ground(Vector2(-334,1.35))+Vector3.UP*.74
    v.rotation.y=-PI/2
    w.terrain.vehicle=v
    w.terrain.update_chunks(v.position)
    var pad=v.mobile_controls
    pad.set_physics_process(false)
    pad.set_process(false)
    pad.braking=1
    for i in 60: await get_tree().physics_frame
    v.transmission.switch(v,true)
    v.motor.start_engine()
    v.transmission.select_range(v,"D")
    pad.braking=0
    var dry:=true
    for frame in 1200:
        pad.gas=1 if v.linear_velocity.length()<7 else 0
        await get_tree().physics_frame
        if v.water_depth>0 or absf(v.position.z)>2.5: dry=false
        if v.position.x< -386: break
    var ok:bool=dry and v.position.x< -386
    print("PASS: " if ok else "FAIL: ","LC80 crosses bridge in lane without entering water ",v.position)
    get_tree().quit(0 if ok else 1)
