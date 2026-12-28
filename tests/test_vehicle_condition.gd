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
    var ford=Model.new()
    for idx in 7:
        ford.select_model(idx)
        ford.tick_ford(4,0.38,1,true)
        if ford.water_stall!=(idx in [3,4,5]): failures+=1
    ford.select_model(1)
    ford.tick_ford(8,0.38,12,true)
    if ford.ingress!=0: failures+=1
    ford.select_model(6)
    ford.tick_ford(10,0.38,12,false)
    if ford.ingress!=0: failures+=1
    for i in 120: ford.tick_ford(1.0/60,0.38,12,true)
    if ford.can_run() or ford.power_factor()!=0 or ford.ford_status(0.38)=="": failures+=1
    var hp=ford.health
    ford.tick_ford(5,0.9,0,true)
    if ford.health!=hp or ford.can_run(): failures+=1
    ford.tick_ford(3,0,0,false)
    if ford.can_run(): failures+=1
    ford.tick_ford(1,0,0,false)
    if not ford.can_run() or ford.ford_status(0)!="": failures+=1
    print("Vehicle condition failures: ", failures)
    quit(1 if failures else 0)
