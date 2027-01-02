extends SceneTree
const Scene=preload("res://immersion.tscn")
var world: Node3D
var car: RigidBody3D
var ui: Control
var fails:=0
func _initialize() -> void: call_deferred("run")
func ticks(n: int) -> void:
    for i in range(n): await physics_frame
func capture(key: String) -> void:
    for i in range(5): await process_frame
    await RenderingServer.frame_post_draw
    var shot:=root.get_texture().get_image()
    if shot==null or shot.is_empty() or shot.save_png("user://reborn-29-"+key+".png")!=OK:
        fails+=1
        push_error("Capture failed: "+key)
func phone(key: String) -> void:
    var p: Vector2=ui.scaled_rect(ui.phone_button(key)).get_center()
    ui.route_touch(90,true,p)
    ui.route_touch(90,false,p)
func park(p: Vector2,yaw: float=0.0) -> void:
    car.place_at(p.x,p.y,yaw)
    world.camera_initialized=false
    await ticks(95)
func check(ok: bool,msg: String) -> void:
    if not ok:
        fails+=1
        push_error(msg)
func run() -> void:
    if DisplayServer.get_name()=="headless":
        push_error("Actual render required")
        quit(1)
        return
    world=Scene.instantiate()
    root.add_child(world)
    car=world.vehicle
    ui=world.touch_ui
    world.clock_running=false
    world.set_graphics_profile(2)
    world.set_world_hour(12.75)
    world.set_touch(true)
    car.override_controls=true
    car.test_controls=Vector3(0,0,1)
    await ticks(65)
    var e: RefCounted=world.economy
    var c: Node3D=world.camp
    # Real mobile app purchase and switch. Fixture rewards use actual economy API.
    e.reward("delivery")
    e.reward("herd")
    ui.open_phone("market")
    phone("FLEET_PAGE")
    await capture("fleet")
    phone("MODEL_khangai")
    phone("MODEL_khangai")
    await ticks(100)
    check(car.vehicle_kind=="khangai","Heavy SUV selected")
    phone("CLOSE")
    world.look_yaw=2.13
    world.camera_initialized=false
    await ticks(14)
    await capture("khangai")
    ui.open_phone("fleet")
    phone("MODEL_steppe")
    phone("MODEL_steppe")
    await ticks(105)
    check(car.vehicle_kind=="steppe","Compact selected")
    phone("CLOSE")
    world.look_yaw=2.13
    world.camera_initialized=false
    await ticks(14)
    await capture("steppe")
    # Show functional body panels for compact.
    world.look_yaw=1.8
    world.look_pitch=-0.06
    world.camera_initialized=false
    world.toggle_panel("driver")
    world.toggle_panel("hood")
    await ticks(55)
    await capture("compact-open")
    car.model.close_panels()
    await ticks(60)
    e.reward("delivery")
    e.use_condition(22)
    await park(c.workshop_point,-PI*0.25)
    world.look_yaw=0
    check(car.toggle_engine(),"Engine off at sum")
    ui.open_phone("service")
    await capture("services")
    phone("REPAIR")
    phone("FOOD")
    phone("TEA")
    phone("CLOSE")
    # Actual first-person interior from the player's eye position.
    await park(c.home+Vector2(0,6.4),-PI*0.25)
    check(world.try_exit(),"Walk at camp")
    world.player.global_position=c.ger.to_global(Vector3(0,0.25,c.ger_radius+0.9))
    world.player.velocity=Vector3.ZERO
    ui.open_phone("life")
    phone("GER_DOOR")
    await ticks(15)
    check(c.ger_inside(),"Player inside ger")
    world.walk_yaw=0.32
    world.walk_pitch=-0.22
    world.camera_initialized=false
    await capture("interior")
    ui.open_phone("life")
    phone("EAT")
    phone("DRINK")
    phone("REST")
    await capture("life")
    phone("PROFILE")
    phone("AUTH_PHONE")
    await capture("account")
    world.account_ui.close_dialog()
    car.engine_running=false
    car.engine_audio.update_engine(0.1,0,0,false,false)
    await process_frame
    OS.delay_msec(150)
    world.queue_free()
    await process_frame
    OS.delay_msec(100)
    print("REBORN 2.9 living captures: ","PASS" if fails==0 else "FAIL")
    quit(0 if fails==0 else 1)
