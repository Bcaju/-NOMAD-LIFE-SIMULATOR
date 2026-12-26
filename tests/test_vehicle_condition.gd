extends SceneTree
const Model = preload("res://scripts/vehicles/vehicle_condition.gd")
func _initialize() -> void:
    var model = Model.new()
    var failures := 0
    model.tick(60.0, false, 0.0, 0.0, 0.0)
    if model.fuel != Model.CAPACITY:
        failures += 1
    model.tick(60.0, true, 1.0, 3000.0, 0.0)
    if model.fuel >= Model.CAPACITY or model.temperature <= 20.0:
        failures += 1
    model.fuel = 0.0
    if model.can_run():
        failures += 1
    model.refuel(1000.0)
    if model.fuel != Model.CAPACITY:
        failures += 1
    model.health = 0.0
    if model.can_run():
        failures += 1
    model.repair()
    if not model.can_run():
        failures += 1
    model.select_model(1)
    if model.economy_display()!="— L/100 km": failures+=1
    model.tick(60,true,0,800,60)
    model.refuel(10)
    model.select_model(1)
    if model.trip_display()!="1.0 km" or model.economy_display()!="2.0 L/100 km": failures+=1
    model.select_model(4)
    if model.trip_km!=0 or model.used_liters!=0: failures+=1
    print("Vehicle condition failures: ", failures)
    quit(1 if failures else 0)
