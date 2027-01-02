extends SceneTree
const Scene=preload("res://immersion.tscn")
var world: Node3D
var ui: Control
var fails:=0
func _initialize() -> void: call_deferred("run")
func tap(key: String) -> void:
    var p: Vector2=ui.scaled_rect(ui.phone_button(key)).get_center()
    ui.route_touch(74,true,p)
    ui.route_touch(74,false,p)
func frames(n: int) -> void:
    for i in range(n): await process_frame
func capture(key: String) -> void:
    await frames(8)
    await RenderingServer.frame_post_draw
    var image:=root.get_texture().get_image()
    if image==null or image.is_empty() or image.save_png("user://reborn-31-"+key+".png")!=OK:
        fails+=1
        push_error("Could not capture "+key)
func view_at(p: Vector2,h: float,target: Vector2,elev: float) -> void:
    world.set_process(false)
    world.camera.global_position=Vector3(p.x,world.surface_height(p.x,p.y)+h,p.y)
    world.camera.look_at(Vector3(target.x,world.surface_height(target.x,target.y)+elev,target.y))
    world.camera.fov=64
    ui.queue_redraw()
func run() -> void:
    if DisplayServer.get_name()=="headless":
        push_error("Actual renderer required")
        quit(1)
        return
    world=Scene.instantiate()
    root.add_child(world)
    world.set_touch(true)
    world.clock_running=false
    world.set_graphics_profile(2)
    world.set_world_hour(14.25)
    ui=world.touch_ui
    var car: RigidBody3D=world.vehicle
    var phone: Node3D=world.field_phone
    car.override_controls=true
    car.test_controls=Vector3(0,0,1)
    car.place_at(world.road_x(-211),-211,PI)
    world.camera_initialized=false
    for i in range(60): await physics_frame
    ui.open_phone("home")
    phone.tick(.5,true)
    await capture("held")
    tap("APP_STYLE")
    tap("STYLE_SLATE")
    phone.tick(.5,true)
    await capture("device")
    tap("HOME")
    tap("APP_POWER")
    world.economy.phone_charge=6350
    car.engine_running=true
    tap("CHARGE")
    await capture("power")
    tap("HOME")
    tap("APP_NETWORK")
    tap("SAT_CAR")
    tap("SAT_HOME")
    tap("NET_SAT")
    await capture("network")
    tap("HOME")
    tap("APP_CAMERA")
    tap("PHOTO_CAPTURE")
    for i in range(180):
        if not phone.photo_busy: break
        await process_frame
    if phone.photos.is_empty() or phone.preview==null:
        fails+=1
        push_error("No actual PNG from camera viewport")
    await capture("gallery")
    tap("CLOSE")
    phone.tick(.5,false)
    world.camera_mode=2
    world.camera_initialized=false
    await frames(16)
    await capture("cabin")
    world.camera_mode=0
    world.camera_initialized=false
    await frames(12)
    var c: Vector2=world.camp.sum_center
    view_at(c+Vector2(-10,-26),12,c+Vector2(13,0),2)
    await capture("sum")
    var h: Vector2=world.camp.home
    view_at(h+Vector2(16,47),16,h+Vector2(20,-4),1)
    await capture("neighbors")
    car.engine_running=false
    car.engine_audio.update_engine(.1,0,0,false,false)
    world.queue_free()
    await process_frame
    print("REBORN 3.1 Field screenshots: ","PASS" if fails==0 else "FAIL")
    quit(0 if fails==0 else 1)
