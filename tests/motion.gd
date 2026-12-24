extends Node
var failures := 0

func _ready() -> void:
    for target in ["D","R"]:
        var w = preload("res://scenes/world/open_world_v7.tscn").instantiate()
        add_child(w)
        var v = w.vehicle
        w.terrain.vehicle = v
        var pad = v.mobile_controls
        v.transmission.switch(v,true)
        for i in range(100): await get_tree().physics_frame
        var origin: Vector3 = v.position
        var forward: Vector3 = v.basis.z
        var ok: bool = v.transmission.select_range(v,target)
        pad.begin_touch(4,pad.gas_area.position+Vector2(30,1))
        for i in range(180):
            await get_tree().physics_frame
        var travel: float = (v.position-origin).dot(forward)
        ok = ok and (travel>3 if target=="D" else travel< -3)
        print("PASS: " if ok else "FAIL: ",target," signed travel ",travel," m")
        if not ok: failures += 1
        w.queue_free()
        await get_tree().process_frame
    get_tree().quit(failures)
