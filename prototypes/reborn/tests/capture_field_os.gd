extends SceneTree
const Scene=preload("res://immersion.tscn")
var world: Node3D
var car: RigidBody3D
var ui: Control
var fails:=0

func _initialize() -> void: call_deferred("run")

func ticks(count: int) -> void:
    for i in range(count): await physics_frame

func action(key: String) -> void:
    var p: Vector2=ui.action_rect(ui.ACTIONS.find(key)).get_center()
    ui.route_touch(90,true,p)
    ui.route_touch(90,false,p)

func phone(key: String) -> void:
    var p: Vector2=ui.scaled_rect(ui.phone_button(key)).get_center()
    ui.route_touch(90,true,p)
    ui.route_touch(90,false,p)

func capture(key: String) -> void:
    for i in range(4): await process_frame
    await RenderingServer.frame_post_draw
    var shot:=root.get_texture().get_image()
    if shot==null or shot.is_empty() or shot.save_png("user://reborn-27-"+key+".png")!=OK:
        fails+=1
        push_error("Screenshot failed: "+key)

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
    await ticks(64)
    action("P")
    await capture("home")
    phone("PROFILE")
    phone("NAME_Steppe")
    await capture("profile")
    phone("BANK")
    phone("TO_SAVINGS")
    phone("AMOUNT_1000")
    phone("TRANSFER")
    phone("FROM_SAVINGS")
    phone("AMOUNT_500")
    phone("TRANSFER")
    await capture("bank")
    phone("MARKET")
    phone("BUY_sand")
    phone("USE_sand")
    if world.economy.active!="sand":
        fails+=1
        push_error("Edition did not activate")
    await capture("garage")
    phone("WORK")
    phone("DELIVERY")
    phone("ADVANCE")
    if world.activities.kind!="delivery" or world.activities.stage!=1:
        fails+=1
        push_error("Cargo pickup failed")
    await capture("contracts")
    phone("NAV")
    await capture("route")
    phone("CLOSE")
    car.override_controls=false
    ui.route_touch(1,true,ui.pedal_rect("GAS").get_center())
    await ticks(78)
    await capture("delivery")
    ui.release_all()
    # Set up next real activity at its location without using fake UI renders.
    car.override_controls=true
    car.test_controls=Vector3(0,0,1)
    var target: Vector2=world.activities.dropoff
    car.place_at(target.x,target.y,0.0)
    await ticks(84)
    action("P")
    phone("WORK")
    phone("ADVANCE")
    phone("HERD")
    phone("CLOSE")
    world.reset_immersion()
    await ticks(70)
    if not world.try_exit():
        fails+=1
        push_error("Exit for flock failed")
    else:
        var farm: Vector2=world.activities.pasture
        var p:=farm+Vector2(0,5.4)
        world.player.global_position=Vector3(p.x,world.surface_height(p.x,p.y)+0.04,p.y)
        world.walk_yaw=0.0
        world.walk_pitch=-0.12
        world.camera_initialized=false
        if not world.activities.advance():
            fails+=1
            push_error("Herd assignment not active")
        await ticks(18)
        await capture("flock")
    print("REBORN 2.7 field OS captures: ","PASS" if fails==0 else "FAIL")
    car.horn_player.stop()
    car.engine_running=false
    car.engine_audio.update_engine(0.1,0,0,false,false)
    await process_frame
    OS.delay_msec(150)
    await process_frame
    world.queue_free()
    await process_frame
    OS.delay_msec(100)
    await process_frame
    quit(0 if fails==0 else 1)
