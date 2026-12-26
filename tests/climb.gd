extends Node

const Fleet = preload("res://scripts/frontier/career.gd")

func _ready():
    var ramp := StaticBody3D.new()
    var shape := CollisionShape3D.new()
    shape.shape = BoxShape3D.new()
    shape.shape.size = Vector3(140,1,200)
    shape.position.y = -0.5
    ramp.add_child(shape)
    ramp.rotation_degrees.x = -18
    add_child(ramp)
    var cars := []
    for i in Fleet.FLEET.size():
        var car = preload("res://scenes/vehicles/uaz.tscn").instantiate()
        car.transform = ramp.transform * Transform3D(Basis.IDENTITY,Vector3(i*12-36,0.8,0))
        add_child(car)
        car.drive_power = Fleet.POWER[i]
        car.condition.select_model(i)
        car.transmission.switch(car,true)
        car.motor.start_engine()
        cars.append(car)
    for frame in 60: await get_tree().physics_frame
    var starts := []
    for car in cars:
        starts.append(car.position)
        car.transmission.select_range(car,"D")
        car.mobile_controls.set_physics_process(false)
        car.mobile_controls.set_process(false)
        car.mobile_controls.gas = 1
    for frame in 240: await get_tree().physics_frame
    var failed := false
    for i in cars.size():
        var car = cars[i]
        var distance:float = (car.position-starts[i]).dot(ramp.basis.z)
        var ok:bool = distance > 2 and car.motor.running and car.motor.gear > 0
        print("PASS: " if ok else "FAIL: ", "grade ",Fleet.FLEET[i]," ",distance," m")
        if not ok: failed = true
    get_tree().quit(int(failed))
