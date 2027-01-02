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
    for i in range(3):
        await process_frame
    await RenderingServer.frame_post_draw
    var im:=root.get_texture().get_image()
    if im==null or im.is_empty() or im.save_png("user://reborn-realism-"+view+".png")!=OK:
        failures+=1
        push_error("Capture failed: "+view)

func exterior(offset: Vector3,target: Vector3,view: String,fov: float=52.0) -> void:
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
        push_error("Actual rendered viewport required")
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
    await ticks(66)
    await exterior(Vector3(-3.65,1.75,-4.45),Vector3(0,0.16,-0.10),"exterior",51)
    await exterior(Vector3(3.5,1.25,4.35),Vector3(0,0.18,0.38),"rear",51)
    world.toggle_panel("driver")
    world.toggle_panel("rear_left")
    world.toggle_panel("cargo")
    await ticks(45)
    await exterior(Vector3(-3.1,1.62,2.5),Vector3(-0.25,0.26,0.60),"interior",54)
    car.model.close_panels()
    world.toggle_panel("hood")
    await ticks(46)
    await exterior(Vector3(-1.85,2.1,-2.9),Vector3(0,0.38,-1.25),"hood",51)
    car.model.close_panels()
    await ticks(45)
    if not world.try_exit():
        failures+=1
        push_error("Exit position unavailable")
    await ticks(38)
    # Showcase the actual character from the front with the parked vehicle behind.
    world.set_process(false)
    world.drive_ui.hide()
    var p: Vector3=world.player.global_position
    var toward_camera: Vector3=-car.global_basis.x*2.2-car.global_basis.z*2.1
    if (p-car.global_position).dot(car.global_basis.x)>0:
        toward_camera=car.global_basis.x*2.2-car.global_basis.z*2.1
    world.player.avatar.rotation.y=atan2(-toward_camera.x,-toward_camera.z)
    world.camera.position=p+toward_camera+Vector3.UP*1.45
    world.camera.fov=43
    world.camera.look_at(p+Vector3.UP*0.95,Vector3.UP)
    await capture("traveler")
    world.drive_ui.show()
    world.set_process(true)
    world.camera_initialized=false
    world.set_touch(true)
    world.player.motion_override=true
    var side: float=signf((p-car.global_position).dot(car.global_basis.x))
    world.walk_yaw=car.heading-side*PI*0.5
    world.player.test_motion=Vector2(0,1)
    await ticks(90)
    await capture("walk")
    world.player.test_motion=Vector2.ZERO
    world.set_touch(false)
    world.reset_immersion()
    await ticks(65)
    world.camera_mode=2
    await ticks(38,Vector3(1,0,0))
    world.message_time=0.0
    await capture("cockpit")
    world.camera_mode=0
    world.set_touch(true)
    car.override_controls=false
    await process_frame
    var ui: Control=world.touch_ui
    ui.route_touch(1,true,ui.joystick_center()+Vector2(12,0))
    ui.route_touch(2,true,ui.pedal_rect("GAS").get_center())
    await ticks(40)
    await capture("mobile")
    ui.release_all()
    print("REBORN Realism captures: ","PASS" if failures==0 else "FAIL")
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
