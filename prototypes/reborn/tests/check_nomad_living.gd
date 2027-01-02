extends SceneTree
const Scene=preload("res://immersion.tscn")
const Economy=preload("res://nomad_economy.gd")
const PATH: String="user://reborn-29-living-test.cfg"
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
func park(p: Vector2,yaw: float=0.0) -> void:
    car.place_at(p.x,p.y,yaw)
    await ticks(110)
func run() -> void:
    if FileAccess.file_exists(PATH): DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
    var old:=Economy.new()
    old.initialize()
    old.wallet=9200
    old.home_ml=24000
    var data: Dictionary=old.snapshot()
    for key in ["fleet_owned","active_model","fleet_tanks","fleet_condition","food","tea","rest_level","hunger","warmth"]: data.erase(key)
    var cfg:=ConfigFile.new()
    cfg.set_value("profile","schema",1)
    cfg.set_value("profile","state",data)
    cfg.save(PATH)
    var e:=Economy.new()
    e.initialize(PATH)
    check(e.save_ok and e.wallet==9200 and e.home_ml==24000 and e.active_model=="trail","2.8 profile migrates")
    check(e.buy_model("steppe") and e.wallet==4700 and e.fleet_owned.has("steppe"),"New distinct vehicle purchase")
    check(not e.buy_model("steppe") and not e.buy_model("khangai"),"Duplicate and insufficient purchase blocked")
    e.fuel_ml=13500
    check(e.activate_model("steppe") and e.fuel_ml==20000,"Separate vehicle tank")
    e.fuel_ml=11000
    check(e.activate_model("trail") and e.fuel_ml==13500,"Original tank retained")
    check(e.activate_model("steppe") and e.fuel_ml==11000,"Hatch tank retained")
    e.use_condition(20)
    check(e.repair() and e.wallet==4400 and e.fleet_condition.steppe==100,"Repair charges correct cost")
    check(not e.repair(),"Full condition no charge")
    check(e.buy_supplies("food") and e.food==3 and e.wallet==4050,"Food purchase")
    check(e.home_action("eat") and e.food==2 and e.hunger==100,"Eat consumes food")
    check(e.home_action("tea") and e.tea==1 and e.warmth==100,"Drink consumes tea")
    check(e.home_action("rest") and e.rest_level==100 and e.hunger==90,"Rest restores energy")
    var reload:=Economy.new()
    reload.initialize(PATH)
    check(reload.active_model=="steppe" and reload.wallet==e.wallet and reload.food==e.food and reload.fuel_ml==11000,"Fleet and camp life persisted")
    world=Scene.instantiate()
    root.add_child(world)
    world.clock_running=false
    world.set_touch(true)
    car=world.vehicle
    ui=world.touch_ui
    car.override_controls=true
    car.test_controls=Vector3(0,0,1)
    await ticks(90)
    var eco: RefCounted=world.economy
    ui.open_phone("market")
    phone("FLEET_PAGE")
    check(ui.phone_page=="fleet","Market -> fleet page")
    phone("MODEL_steppe")
    check("steppe" in eco.fleet_owned and eco.wallet==5500,"UI buys compact")
    phone("MODEL_steppe")
    await ticks(120)
    check(eco.active_model=="steppe" and car.vehicle_kind=="steppe" and car.drive_front_only and car.wheel_radius<0.4,"Actual compact body and front drive")
    check(car.model.has_node("FleetBadge") or car.model.shell.has_node("FleetBadge"),"Variant geometry built")
    check(car.grounded_wheels>=3,"Compact wheels contact ground")
    var h: float=car.global_position.y-world.surface_height(car.global_position.x,car.global_position.z)
    check(h>0.42 and h<0.95,"Compact lower ride height")
    world.touch_action("Q")
    check(not car.low_range,"FWD low range disabled")
    phone("CLOSE")
    car.test_controls=Vector3(1,0,0)
    await ticks(125)
    check(car.speed_kph()>4.0,"Compact actually drives")
    car.test_controls=Vector3(0,0,1)
    await ticks(135)
    # Earn two ordinary contract rewards to afford other model; actual contract
    # progression retains its existing independent regression suite.
    eco.reward("delivery")
    eco.reward("herd")
    check(eco.wallet>=8500,"Earned enough for heavy SUV")
    await park(Vector2(world.road_x(95),95))
    ui.open_phone("fleet")
    phone("MODEL_khangai")
    phone("MODEL_khangai")
    await ticks(120)
    check(eco.active_model=="khangai" and car.vehicle_kind=="khangai" and not car.drive_front_only and car.base_mass==2070.0,"Actual larger SUV configuration")
    check(car.grounded_wheels>=3,"SUV wheels contact ground")
    world.touch_action("Q")
    check(car.low_range,"Heavy four wheel drive low range")
    world.touch_action("Q")
    phone("CLOSE")
    car.test_controls=Vector3(1,0,0)
    await ticks(120)
    check(car.speed_kph()>4,"SUV drives")
    car.test_controls=Vector3(0,0,1)
    await ticks(130)
    check(world.activities.cargo.get_parent()==car.model.shell and world.camp.cargo_cans.get_parent()==car.model.shell,"Job and fuel cargo survive switching")
    var c: Node3D=world.camp
    await park(c.sum_center)
    check(car.toggle_engine(),"Ignition off at sum")
    ui.open_phone("camp")
    phone("SERVICE_PAGE")
    var cash: int=eco.wallet
    phone("FOOD")
    check(eco.wallet==cash-350 and eco.food==3,"Store buys food")
    phone("TEA")
    check(eco.wallet==cash-500 and eco.tea==3,"Store buys tea")
    eco.use_condition(15)
    var condition: int=eco.fleet_condition[eco.active_model]
    phone("WORKSHOP_NAV")
    check(ui.phone_page=="map" and ui.phone_map.waypoint.is_equal_approx(c.workshop_point),"Workshop GPS")
    phone("CLOSE")
    await park(c.workshop_point)
    ui.open_phone("service")
    phone("REPAIR")
    check(eco.fleet_condition[eco.active_model]==100 and condition<100 and eco.wallet==cash-500-(100-condition)*15,"Workshop repairs paid condition")
    phone("CLOSE")
    await park(c.home+Vector2(0,6.5))
    check(world.try_exit(),"Walk around camp")
    check(not c.home_activity("eat"),"Camp actions outside blocked")
    world.player.global_position=c.ger.to_global(Vector3(0,0.25,c.ger_radius+0.9))
    world.player.velocity=Vector3.ZERO
    ui.open_phone("life")
    phone("GER_DOOR")
    await ticks(12)
    check(c.ger_inside(),"Actual ger doorway moves player inside")
    check(c.ger_door_body.collision_layer==0,"Door opens physically")
    ui.open_phone("life")
    phone("EAT")
    check(eco.hunger==100 and eco.food==2,"Actual ger meal")
    phone("DRINK")
    check(eco.warmth==100 and eco.tea==2,"Actual ger tea")
    var hour: float=world.world_hour
    phone("REST")
    check(eco.rest_level==100 and is_equal_approx(world.world_hour,fposmod(hour+6.0,24.0)),"Real clock advances six hours")
    phone("GER_DOOR")
    check(not c.ger_inside(),"Exit ger")
    ui.open_phone("profile")
    phone("AUTH_GOOGLE")
    check(world.account_ui.visible and world.account_ui.mode=="google" and not world.account_ui.enabled and world.account_ui.identity=="","Google screen honestly disabled pending deploy")
    world.account_ui.close_dialog()
    phone("AUTH_PHONE")
    check(world.account_ui.visible and world.account_ui.mode=="phone" and world.account_ui.phone.visible,"Phone verification UI exists")
    world.account_ui.apply_response({"status":"verified","provider":"google","account_id":"123456789012345678901234"})
    check(world.account_ui.identity=="","Wrong provider rejected")
    world.account_ui.close_dialog()
    car.engine_running=false
    car.engine_audio.update_engine(0.1,0,0,false,false)
    await process_frame
    OS.delay_msec(150)
    world.queue_free()
    await process_frame
    OS.delay_msec(100)
    print("REBORN 2.9 living & fleet checks: ","PASS" if fails==0 else "FAIL"," (",checks," checks)")
    quit(0 if fails==0 else 1)
