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
    add_child(w)
    for i in 12: await get_tree().physics_frame
    var r=w.ikhtamir
    var v=w.vehicle
    check(w.career.data.model==1 and not v.allow_save and r.position().distance_to(w.career.SITES.Town)<1,"isolated LC80 start")
    check(w.career.target=="Fuel" and w.career.SITES.Plot==r.CAMP,"demo homestead and GPS")
    r.buy()
    check(w.life.cash==10000,"no remote purchase")
    v.position=w.ground(w.career.SITES.Fuel)
    v.linear_velocity=Vector3.RIGHT
    r.buy()
    check(w.life.cash==10000,"no moving purchase")
    v.linear_velocity=Vector3.ZERO
    v.motor.stop_engine()
    var initial_fuel:float=v.condition.fuel
    var cost=w.household.fuel_price()
    w.drive_hud.perform("Context")
    r.buy()
    check(w.life.cash==10000-cost and is_equal_approx(v.condition.fuel,initial_fuel+20.0) and r.stage==r.Stage.EAST,"pay once via HUD")
    v.position=w.ground(r.CAMP)
    r.tick()
    check(r.stage==r.Stage.EAST,"camp shortcut rejected")
    for offset in [12,6,1,-2,-8]:
        v.position=w.ground(r.FORD+Vector2(offset,0))
        v.water_depth=v.SurfaceProfile.water_depth(v.position)
        r.tick()
    check(r.stage==r.Stage.HOME and w.career.target=="Plot","wet ford and west bank")
    v.position=w.ground(r.CAMP+Vector2(9,0))
    r.tick()
    check(r.stage==r.Stage.DONE and not w.gps,"park at camp")
    get_tree().quit(failures)
