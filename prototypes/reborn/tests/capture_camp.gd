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
    if shot==null or shot.is_empty() or shot.save_png("user://reborn-28-"+key+".png")!=OK:
        fails+=1
        push_error("Capture failed: "+key)
func phone(key: String) -> void:
    var p: Vector2=ui.scaled_rect(ui.phone_button(key)).get_center()
    ui.route_touch(90,true,p)
    ui.route_touch(90,false,p)
func move_car(p: Vector2,yaw: float) -> void:
    car.place_at(p.x,p.y,yaw)
    world.camera_initialized=false
    await ticks(100)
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
    var c: Node3D=world.camp
    var e: RefCounted=world.economy
    # Chase camera facing fictional village.
    await move_car(c.sum_center+Vector2(-2,6),-PI*0.25)
    check(world.park_ready(),"Park at sum")
    await capture("sum")
    check(car.toggle_engine(),"Engine off")
    ui.open_phone("camp")
    phone("BUY_20")
    phone("BUY_40")
    check(e.cans20==1 and e.cans40==1,"Actual purchase")
    await capture("supply")
    phone("CAMP_NAV")
    check(ui.phone_map.has_waypoint and ui.phone_map.waypoint.is_equal_approx(c.home),"Home GPS")
    await capture("gps")
    phone("CLOSE")
    await capture("cargo")
    # Park at camp; the scene is the normal in-game walk/drive view.
    await move_car(c.home+Vector2(-1,6),-PI*0.25)
    await capture("camp")
    ui.open_phone("camp")
    phone("UNLOAD")
    check(e.home_ml==60000 and e.cans20+e.cans40==0,"Home unload")
    await capture("storage")
    phone("REFILL")
    check(e.fuel_ml==60000,"Refill tank")
    phone("CLOSE")
    check(car.toggle_engine(),"Start after refill")
    world.camera_mode=2
    world.camera_initialized=false
    await ticks(25)
    await capture("cockpit")
    world.camera_mode=0
    check(world.try_exit(),"Walk near ger")
    var p: Vector2=c.home+Vector2(0,6.5)
    world.player.global_position=Vector3(p.x,world.surface_height(p.x,p.y)+0.04,p.y)
    world.walk_yaw=-PI*0.25
    world.walk_pitch=-0.05
    world.camera_initialized=false
    world.set_world_hour(17.4)
    await ticks(22)
    await capture("ger")
    car.engine_running=false
    car.engine_audio.update_engine(0.1,0,0,false,false)
    await process_frame
    OS.delay_msec(150)
    world.queue_free()
    await process_frame
    OS.delay_msec(100)
    print("REBORN 2.8 camp captures: ","PASS" if fails==0 else "FAIL")
    quit(0 if fails==0 else 1)
