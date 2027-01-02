extends SceneTree
const SCENE=preload("res://immersion.tscn")
var world: Node3D
var car: RigidBody3D
var ui: Control
var failures:=0

func _initialize() -> void: call_deferred("run")

func ticks(n: int,cmd: Vector3=Vector3(0,0,1)) -> void:
    car.test_controls=cmd
    for i in range(n): await physics_frame

func capture(view: String) -> void:
    for i in range(4): await process_frame
    await RenderingServer.frame_post_draw
    var im:=root.get_texture().get_image()
    if im==null or im.is_empty() or im.save_png("user://reborn-hud-"+view+".png")!=OK:
        failures+=1
        push_error("Capture failed: "+view)

func tap(r: Rect2) -> void:
    ui.route_touch(50,true,r.get_center())
    ui.route_touch(50,false,r.get_center())

func action(k: String) -> void:
    tap(ui.action_rect(ui.ACTIONS.find(k)))

func run() -> void:
    if DisplayServer.get_name()=="headless":
        push_error("Actual rendered viewport required")
        quit(1)
        return
    world=SCENE.instantiate()
    root.add_child(world)
    car=world.vehicle
    world.clock_running=false
    world.set_world_hour(12.75)
    world.set_graphics_profile(2)
    world.set_touch(true)
    ui=world.touch_ui
    car.override_controls=true
    await ticks(62)
    # Drive with three genuinely different touch handlers.
    car.override_controls=false
    ui.route_touch(1,true,ui.pedal_rect("GAS").get_center())
    await ticks(90)
    await capture("joystick")
    ui.release_all()
    ui.set_steering_mode(1)
    ui.route_touch(1,true,ui.pedal_rect("GAS").get_center())
    ui.route_touch(2,true,ui.arrow_rect(-1).get_center())
    await ticks(12)
    await capture("arrows")
    ui.release_all()
    ui.set_steering_mode(2)
    var c: Vector2=ui.joystick_center()
    var d: float=ui.RADIUS*ui.scale_factor()
    ui.route_touch(1,true,c+Vector2(d,0))
    ui.route_drag(1,c+Vector2(d*0.90,d*0.43),Vector2(-d*0.1,d*0.43))
    ui.route_touch(2,true,ui.pedal_rect("GAS").get_center())
    await ticks(24)
    await capture("wheel")
    ui.release_all()
    action("C")
    action("C")
    ui.set_steering_mode(1)
    ui.route_touch(1,true,ui.pedal_rect("GAS").get_center())
    await ticks(28)
    await capture("cockpit")
    ui.release_all()
    action("S")
    await ticks(7)
    await capture("settings")
    tap(ui.close_rect())

    world.reset_immersion()
    car.override_controls=true
    await ticks(65)
    action("F")
    tap(ui.panel_rect(0))
    tap(ui.panel_rect(4))
    await ticks(45)
    await capture("body")
    tap(ui.panel_rect(0))
    tap(ui.panel_rect(4))
    tap(ui.close_rect())
    await ticks(50)
    action("E")
    if world.seated:
        failures+=1
        push_error("Exit did not work")
    else:
        var side: float=signf((world.player.global_position-car.global_position).dot(car.global_basis.x))
        world.walk_yaw=car.heading-side*PI*0.5
        var center: Vector2=ui.joystick_center()
        ui.route_touch(1,true,center-Vector2(0,43)*ui.scale_factor())
        await ticks(108)
        await capture("walk")
        ui.release_all()

    world.reset_immersion()
    await ticks(60)
    world.set_world_hour(19.65)
    action("H")
    tap(ui.signal_rect(ui.SIGNALS.find("HAZARD")))
    car.override_controls=false
    ui.set_steering_mode(2)
    ui.route_touch(1,true,ui.pedal_rect("GAS").get_center())
    await ticks(37)
    # Capture only while both real hazard lamps and their HUD indicators are active.
    var tries:=0
    while not car.signal_lit and tries<65:
        await ticks(1)
        tries+=1
    await capture("night")
    ui.release_all()
    print("REBORN Mobile HUD captures: ","PASS" if failures==0 else "FAIL")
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
    quit(0 if failures==0 else 1)
