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
    print("Vehicle condition failures: ", failures)
    quit(1 if failures else 0)
