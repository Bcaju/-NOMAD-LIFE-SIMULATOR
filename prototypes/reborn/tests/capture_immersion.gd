extends SceneTree
const SCENE=preload("res://immersion.tscn")
var world: Node3D
var car: RigidBody3D
var failures:=0

func _initialize() -> void:
    call_deferred("run")

func ticks(n: int,cmd: Vector3=Vector3(0,0,1)) -> void:
    car.test_controls=cmd
    for i in range(n):
        await physics_frame

func capture(view: String) -> void:
    for i in range(4):
        await process_frame
    await RenderingServer.frame_post_draw
    var im:=root.get_texture().get_image()
    if im==null or im.is_empty() or im.save_png("user://reborn-immersion-"+view+".png")!=OK:
        failures+=1
        push_error("Capture failed: "+view)

func exterior(offset: Vector3,target: Vector3,view: String,fov: float=63.0) -> void:
    world.set_process(false)
    world.drive_ui.hide()
    world.camera.fov=fov
    var b: Basis=car.global_basis
    var p: Vector3=car.global_position
    world.camera.position=p+b*offset
    world.camera.look_at(p+b*target,Vector3.UP)
    await capture(view)
    world.drive_ui.show()
    world.set_process(true)
    world.camera_initialized=false

func run() -> void:
    if DisplayServer.get_name()=="headless":
        push_error("Actual rendering required")
        quit(1)
        return
    world=SCENE.instantiate()
    root.add_child(world)
    car=world.vehicle
    car.override_controls=true
    world.clock_running=false
    world.set_graphics_profile(2)
    world.set_world_hour(12.75)
    var z:=30.0
    var x: float=world.road_x(z)
    car.place_at(x,z,-atan2(world.road_x(z-1)-x,1.0))
    await ticks(70)
    await exterior(Vector3(-4.8,2.6,-5.1),Vector3(0,0.18,0),"exterior",59)
    for key in ["driver","passenger","rear_left","rear_right"]:
        world.toggle_panel(key)
    await ticks(65)
    await exterior(Vector3(-5.7,2.5,-3.5),Vector3(0,0.18,0),"doors",60)
    car.model.close_panels()
    await ticks(65)
    world.toggle_panel("hood")
    await ticks(65)
    await exterior(Vector3(-2.0,2.35,-3.2),Vector3(0,0.36,-1.2),"hood",56)
    car.model.close_panels()
    await ticks(62)
    world.toggle_panel("cargo")
    await ticks(65)
    await exterior(Vector3(-3.7,2.00,4.4),Vector3(0,0.3,1.0),"cargo",57)
    car.model.close_panels()
    await ticks(65)
    if not world.try_exit():
        failures+=1
        push_error("Exit position unavailable")
    await ticks(65)
    await exterior(Vector3(-5.1,1.7,-3.8),Vector3(-0.7,0.2,0),"traveler",61)
    world.set_touch(true)
    world.player.motion_override=true
    world.player.test_motion=Vector2(0,1)
    await ticks(24)
    world.player.test_motion=Vector2.ZERO
    await capture("walk")
    world.set_touch(false)
    world.reset_immersion()
    await ticks(80)
    world.camera_mode=2
    await ticks(45,Vector3(1,0,0))
    await capture("cockpit")
    world.camera_mode=0
    world.set_touch(true)
    car.override_controls=false
    await process_frame
    var ui: Control=world.touch_ui
    ui.route_touch(1,true,ui.joystick_center()+Vector2(12,0))
    ui.route_touch(2,true,ui.pedal_rect("GAS").get_center())
    await ticks(45)
    await capture("mobile")
    ui.release_all()
    print("REBORN Immersion captures: ","PASS" if failures==0 else "FAIL")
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
