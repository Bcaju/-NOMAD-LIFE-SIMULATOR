extends SceneTree
const Scene=preload("res://immersion.tscn")
const Economy=preload("res://nomad_economy.gd")
const SAVE: String="user://reborn-27-economy-test.cfg"
const BAD: String="user://reborn-27-invalid-test.cfg"
var world: Node3D
var car: RigidBody3D
var ui: Control
var checks:=0
var failures:=0

func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
    checks+=1
    if not ok:
        failures+=1
        push_error(label)

func ticks(count: int) -> void:
    for i in range(count): await physics_frame

func tap(r: Rect2) -> void:
    var p: Vector2=ui.scaled_rect(r).get_center()
    ui.route_touch(91,true,p)
    ui.route_touch(91,false,p)

func action(key: String) -> void:
    var p: Vector2=ui.action_rect(ui.ACTIONS.find(key)).get_center()
    ui.route_touch(91,true,p)
    ui.route_touch(91,false,p)

func phone(key: String) -> void: tap(ui.phone_button(key))

func move_car(p: Vector2) -> void:
    car.place_at(p.x,p.y,0.0)
    await ticks(85)

func move_player(p: Vector2) -> void:
    world.player.global_position=Vector3(p.x,world.surface_height(p.x,p.y)+0.06,p.y)

func run() -> void:
    for f in [SAVE,BAD]:
        if FileAccess.file_exists(f): DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
    world=Scene.instantiate()
    root.add_child(world)
    world.clock_running=false
    world.set_touch(true)
    car=world.vehicle
    car.override_controls=true
    car.test_controls=Vector3(0,0,1)
    ui=world.touch_ui
    var e: RefCounted=world.economy
    var j: Node3D=world.activities
    e.save_path=SAVE
    check(e.persist(),"Initial persistent profile")
    var id: String=e.profile_id
    await ticks(110)
    check(e.wallet==10000 and e.savings==0 and e.owned==["pine"],"Initial economy and starter edition")
    check(j.sheep.size()==6 and j.sheep.all(func(a): return a.is_inside_tree()),"Six real scene animals")
    action("P")
    check(ui.phone_page=="home" and ui.drive_vector().z==1,"New phone opens home and brakes vehicle")
    phone("APP_BANK")
    check(ui.phone_page=="bank","Home app opens bank")
    phone("TO_SAVINGS")
    phone("AMOUNT_1000")
    phone("TRANSFER")
    check(e.wallet==9000 and e.savings==1000 and e.wallet+e.savings==10000,"Transfer targets actual balances")
    phone("FROM_SAVINGS")
    phone("AMOUNT_2500")
    phone("TRANSFER")
    check(e.wallet==9000 and e.savings==1000,"Overdraw rejected")
    phone("AMOUNT_500")
    phone("TRANSFER")
    check(e.wallet==9500 and e.savings==500,"Withdraw from savings")
    check(not e.transfer(-100,true) and not e.transfer(100000,true),"Invalid and insufficient transfer rejected")
    check(e.ledger[0].amount==500 and e.ledger[0].label=="From savings","Real transaction ledger")
    phone("PROFILE")
    phone("NAME_Steppe")
    check(e.callsign=="Steppe" and e.profile_id==id,"Callsign updates stable local profile")
    phone("MARKET")
    phone("BUY_sand")
    check(e.wallet==3000 and "sand" in e.owned,"Buy edition charges wallet")
    check(not e.buy("sand") and not e.buy("slate") and e.wallet==3000,"Duplicate/insufficient purchase rejected")
    phone("USE_sand")
    check(e.active=="sand" and car.model.paint.albedo_color.is_equal_approx(Color(e.CATALOG.sand.color)),"Owned edition visibly changes actual car")
    check(not e.sell("sand") and not e.sell("pine"),"Cannot sell active or starter vehicle")
    phone("USE_pine")
    phone("SELL_sand")
    check(e.wallet==7550 and not "sand" in e.owned and e.active=="pine","Resale credits exact value")
    phone("CLOSE")
    check(ui.menu=="" and ui.drive_vector()==Vector3.ZERO,"Phone exit restores drive")
    # Reconstruct a separate profile instance from the actual save, not a memory snapshot.
    var restored:=Economy.new()
    restored.initialize(SAVE)
    check(restored.save_ok and restored.profile_id==id and restored.wallet==7550 and restored.savings==500 and restored.callsign=="Steppe","Local profile, balances and identity survive reload")
    check(restored.ledger==e.ledger and restored.owned==e.owned,"Ledger and ownership persist")
    var wrong:=Economy.new()
    var bad:=ConfigFile.new()
    bad.set_value("profile","schema",1)
    bad.set_value("profile","state",{"wallet":-5})
    bad.save(BAD)
    wrong.initialize(BAD)
    check(not wrong.save_ok and not wrong.transfer(500,true) and wrong.wallet==10000,"Invalid save cannot mint/overwrite funds")
    var fail:=Economy.new()
    fail.initialize()
    fail.save_path="user://missing-test-dir-27/profile.cfg"
    check(not fail.transfer(500,true) and fail.wallet==10000 and fail.savings==0,"Failed persistence rolls back transaction")
    # Delivery job, real cargo marker attached to vehicle, actual location requirements.
    action("P")
    phone("APP_WORK")
    phone("DELIVERY")
    check(j.kind=="delivery" and j.stage==0 and ui.phone_map.has_waypoint and ui.phone_map.waypoint.distance_to(j.pickup)<0.1,"Contract sets actual pickup GPS")
    check(not j.start_contract("herd"),"Cannot stack multiple jobs")
    phone("ADVANCE")
    check(j.stage==1 and j.cargo.visible and ui.phone_map.waypoint.distance_to(j.dropoff)<0.1,"Parked pickup visibly loads cargo and updates GPS")
    check(not j.advance() and e.wallet==7550,"Cannot collect delivery reward far from destination")
    phone("NAV")
    check(ui.phone_page=="map","Contract GPS opens navigation")
    var route: PackedVector2Array=ui.phone_map.road_route(world,ui.player_location())
    check(route.size()>5 and route[0].distance_to(ui.player_location())<0.1 and route[-1].distance_to(j.dropoff)<0.1,"Route endpoints match player and job")
    check(ui.phone_map.route_length(route)>=ui.waypoint_distance()-0.1,"Road route not shorter than straight distance")
    for i in range(1,route.size()-1): check(absf(route[i].x-world.road_x(route[i].y))<0.001,"Road samples follow generated road")
    check(ui.clip_line(Vector2(-5,20),Vector2(30,20),Rect2(0,0,25,25)).size()==2,"Clipped route visible within map")
    phone("CLOSE")
    await move_car(j.dropoff)
    action("P")
    phone("WORK")
    phone("ADVANCE")
    check(j.kind=="" and not j.cargo.visible and e.wallet==9350 and e.deliveries==1,"Real destination completes and pays exactly once")
    check(not j.advance() and e.wallet==9350,"Repeat completion rejected")
    phone("CLOSE")
    world.reset_immersion()
    await ticks(100)
    # Herd job must be on foot at pasture, then guide actual animals to corral.
    action("P")
    phone("WORK")
    phone("HERD")
    check(j.kind=="herd" and not j.advance(),"Cannot gather flock from car")
    phone("CLOSE")
    check(world.try_exit(),"Exit before herd activity")
    move_player(j.pasture)
    check(j.advance() and j.stage==1,"Gather flock while physically near pasture on foot")
    var animal_start: Vector3=j.sheep[0].global_position
    move_player(j.corral)
    check(not j.advance(),"Cannot finish before animals arrive")
    for i in range(1,19):
        move_player(j.pasture.lerp(j.corral,float(i)/18.0))
        for k in range(8): j.tick(0.18)
    for i in range(30): j.tick(0.18)
    check(j.sheep[0].global_position.distance_to(animal_start)>10,"Sheep really follow walker")
    check(j.flock_at_corral()==6,"All six animals reach corral")
    action("P")
    phone("WORK")
    phone("ADVANCE")
    check(j.kind=="" and e.wallet==11750 and e.herd_contracts==1,"Herd contract pays once; real flock")
    phone("DELIVERY")
    phone("CANCEL_JOB")
    check(j.kind=="" and e.wallet==11750 and not j.cargo.visible,"Cancel gives no rewards")
    var final_profile:=Economy.new()
    final_profile.initialize(SAVE)
    check(final_profile.wallet==11750 and final_profile.deliveries==1 and final_profile.herd_contracts==1,"Job rewards persist")
    phone("CLOSE")
    for f in [SAVE,BAD]:
        if FileAccess.file_exists(f): DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
    print("REBORN 2.7 economy & field OS checks: ","PASS" if failures==0 else "FAIL"," (",checks," checks)")
    car.engine_running=false
    car.engine_audio.update_engine(0.1,0,0,false,false)
    await process_frame
    OS.delay_msec(150)
    await process_frame
    world.queue_free()
    await process_frame
    OS.delay_msec(100)
    await process_frame
    quit(0 if failures==0 else 1)
