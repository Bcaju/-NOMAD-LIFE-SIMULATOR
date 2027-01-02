extends SceneTree
const Scene=preload("res://immersion.tscn")
const Economy=preload("res://nomad_economy.gd")
const SAVE: String="user://reborn-28-camp-test.cfg"
var world: Node3D
var car: RigidBody3D
var ui: Control
var checks:=0
var fails:=0

func _initialize() -> void: call_deferred("run")
func check(ok: bool,msg: String) -> void:
    checks+=1
    if not ok:
        fails+=1
        push_error(msg)

func ticks(n: int) -> void:
    for i in range(n): await physics_frame
func phone(key: String) -> void:
    var p: Vector2=ui.scaled_rect(ui.phone_button(key)).get_center()
    ui.route_touch(90,true,p)
    ui.route_touch(90,false,p)
func move_car(p: Vector2) -> void:
    car.place_at(p.x,p.y,0)
    await ticks(100)
func run() -> void:
    if FileAccess.file_exists(SAVE): DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
    var old:=Economy.new()
    old.initialize()
    old.wallet=8700
    var s: Dictionary=old.snapshot()
    for k in ["fuel_ml","home_ml","cans20","cans40"]: s.erase(k)
    var cfg:=ConfigFile.new()
    cfg.set_value("profile","schema",1)
    cfg.set_value("profile","state",s)
    cfg.save(SAVE)
    var e:=Economy.new()
    e.initialize(SAVE)
    check(e.save_ok and e.wallet==8700 and e.fuel_ml==25000 and e.profile_id==old.profile_id,"2.7 save migrated without balance loss")
    check(e.buy_can(20) and e.wallet==6300 and e.cans20==1,"20L cost and inventory")
    check(e.buy_can(40) and e.wallet==1500 and e.cans40==1,"40L cost and inventory")
    check(not e.buy_can(20) and not e.buy_can(10),"Insufficient funds and invalid can rejected")
    check(e.unload_cans() and e.home_ml==60000 and e.cans20+e.cans40==0,"Sealed cans -> home stock")
    check(e.refill() and e.fuel_ml==60000 and e.home_ml==25000,"Tank capacity and stock conservation")
    check(not e.refill() and not e.unload_cans(),"No duplication on repeated action")
    e.burn(30.0,0.0,800,false)
    check(e.fuel_ml<60000,"Idle fuel burn")
    var fuel:=e.fuel_ml
    e.burn(30.0,1.0,3000,true)
    check(fuel-e.fuel_ml>20,"Under load burns more than idle")
    e.checkpoint(12.0)
    var restored:=Economy.new()
    restored.initialize(SAVE)
    check(restored.fuel_ml==e.fuel_ml and restored.home_ml==e.home_ml and restored.wallet==e.wallet,"Fuel checkpoint survives reload")
    var invalid:=restored.snapshot()
    invalid.fuel_ml=60001
    check(not restored.valid_data(invalid),"Overflowed tank rejected")
    var bad:=Economy.new()
    bad.initialize()
    bad.save_path="user://missing-rb28-dir/profile.cfg"
    check(not bad.buy_can(20) and bad.wallet==10000 and bad.cans20==0,"Failed save rolls back can purchase")
    world=Scene.instantiate()
    root.add_child(world)
    world.clock_running=false
    world.set_touch(true)
    car=world.vehicle
    ui=world.touch_ui
    car.override_controls=true
    car.test_controls=Vector3(0,0,1)
    await ticks(95)
    var c: Node3D=world.camp
    var eco: RefCounted=world.economy
    check(c.ger.is_inside_tree() and c.store.is_inside_tree() and c.building_colliders.size()>=4,"3D camp & sum buildings with real collision")
    check(c.home.distance_to(c.sum_center)>300,"Two geographically separate locations")
    print("CAMP terrain: home=",c.home," slope=",world.surface_normal(c.home.x,c.home.y)," sum=",c.sum_center," slope=",world.surface_normal(c.sum_center.x,c.sum_center.y))
    ui.open_phone("home")
    phone("APP_CAMP")
    check(ui.phone_page=="camp","Camp app opens from home")
    phone("BUY_20")
    check(eco.wallet==10000 and eco.cans20==0,"Remote purchase blocked")
    phone("SUM_NAV")
    check(ui.phone_page=="map" and ui.phone_map.waypoint.is_equal_approx(c.sum_center),"Sum destination routes on map")
    phone("CLOSE")
    await move_car(c.sum_center)
    check(world.park_ready(),"Car parked at sum")
    check(not c.purchase(20),"Engine-on supply blocked")
    check(car.toggle_engine() and not car.engine_running,"Switch engine off at sum")
    ui.open_phone("camp")
    phone("BUY_20")
    phone("BUY_40")
    check(eco.wallet==2800 and eco.cans20==1 and eco.cans40==1,"Actual app purchases cans")
    check(c.cans[0].visible and c.cans[1].visible and not c.cans[2].visible,"Visible roof cargo follows inventory")
    var before: float=car.mass
    await ticks(3)
    check(car.mass>=before and car.mass>1540+45,"Car mass includes fuel and cargo")
    phone("UNLOAD")
    check(eco.home_ml==0,"Cannot unload at store")
    phone("CAMP_NAV")
    check(ui.phone_map.waypoint.is_equal_approx(c.home),"Home destination routes on map")
    phone("CLOSE")
    await move_car(c.home)
    check(world.park_ready(),"Car parked at camp")
    ui.open_phone("camp")
    phone("UNLOAD")
    check(eco.home_ml==60000 and eco.cans20+eco.cans40==0 and not c.cans[0].visible,"Home unload removes cargo from roof")
    check(c.stock_cans[0].visible and c.stock_cans[2].visible,"Home can storage visible")
    phone("REFILL")
    check(eco.fuel_ml==60000 and eco.home_ml<60000,"Actual app fuels car from home stock")
    phone("CLOSE")
    eco.fuel_ml=1
    check(car.toggle_engine(),"Start with remaining fuel")
    await ticks(400)
    check(eco.fuel_ml==0 and not car.engine_running and not car.toggle_engine(),"Fuel exhaustion prevents ignition")
    world.reset_immersion()
    check(not car.engine_running and eco.fuel_ml==0,"Reset does not create fuel")
    car.engine_running=false
    car.engine_audio.update_engine(0.1,0,0,false,false)
    await process_frame
    OS.delay_msec(100)
    world.queue_free()
    await process_frame
    OS.delay_msec(100)
    print("REBORN 2.8 camp & fuel checks: ","PASS" if fails==0 else "FAIL"," (",checks," checks)")
    quit(0 if fails==0 else 1)
