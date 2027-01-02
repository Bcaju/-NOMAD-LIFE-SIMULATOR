extends SceneTree
const Scene=preload("res://immersion.tscn")
var world: Node3D
var ui: Control
var fails:=0
func _initialize() -> void: call_deferred("run")
func frames(n: int) -> void:
    for i in range(n): await process_frame
func capture(key: String) -> void:
    await frames(8)
    await RenderingServer.frame_post_draw
    var image:=root.get_texture().get_image()
    if image==null or image.is_empty() or image.save_png("user://reborn-32-"+key+".png")!=OK:
        fails+=1
        push_error("Could not capture "+key)
func tap(p: Vector2) -> void:
    ui.route_touch(84,true,p)
    ui.route_touch(84,false,p)
func physical(key: String) -> void:
    var f: Node3D=world.field_phone
    f.tick(.5,true)
    var pt: Vector2=f.screen_pixel(ui.phone_button(key).get_center())
    tap(pt)
func position_camera(pos: Vector3,target: Vector3,fov: float=55.0) -> void:
    world.set_process(false)
    world.camera.global_position=pos
    world.camera.look_at(target,Vector3.UP)
    world.camera.fov=fov
    ui.queue_redraw()
func car_view(camera_offset: Vector3,key: String) -> void:
    var car: RigidBody3D=world.vehicle
    var center: Vector3=car.global_position
    position_camera(center+camera_offset,center+Vector3.UP*.22,53.0)
    await capture(key)
func parked() -> void:
    world.set_process(true)
    world.camera_mode=0
    world.camera_initialized=false
    var car: RigidBody3D=world.vehicle
    car.place_at(world.road_x(-200),-200,0)
    for i in range(70): await physics_frame
func switch_car(key: String) -> void:
    var e: RefCounted=world.economy
    # Capture-only fixture earns normal contract rewards instead of editing game funds.
    while e.wallet<e.FLEET[key].price:
        e.reward("delivery")
    if not key in e.fleet_owned: e.buy_model(key)
    if not world.select_fleet(key):
        fails+=1
        push_error("Vehicle selection failed "+key)
    await parked()
func run() -> void:
    if DisplayServer.get_name()=="headless":
        push_error("Actual graphics renderer required")
        quit(1)
        return
    world=Scene.instantiate()
    root.add_child(world)
    world.set_touch(true)
    world.set_graphics_profile(2)
    world.clock_running=false
    world.set_world_hour(14.85)
    world.set_quality_shadows(true)
    ui=world.touch_ui
    world.vehicle.override_controls=true
    world.vehicle.test_controls=Vector3(0,0,1)
    await parked()
    await car_view(Vector3(-4.5,1.9,-5.5),"trail")
    await switch_car("khangai")
    await car_view(Vector3(-4.6,1.9,-5.8),"khangai")
    await switch_car("steppe")
    await car_view(Vector3(-4.0,1.5,-5.3),"steppe")
    world.set_process(true)
    world.camera_mode=2
    world.camera_initialized=false
    await frames(18)
    await capture("cabin")
    world.camera_mode=0
    world.camera_initialized=false
    await frames(16)
    ui.open_phone()
    tap(ui.scaled_rect(ui.phone_mode_rect()).get_center())
    world.field_phone.tick(.5,true)
    await frames(20)
    if not ui.phone_3d_mode or world.field_phone.screen_mirror==null:
        fails+=1
        push_error("Live 3D screen not available")
    await capture("pocket")
    physical("APP_CAMERA")
    physical("PHOTO_CAPTURE")
    for i in range(180):
        if not world.field_phone.photo_busy: break
        await process_frame
    if ui.phone_page!="camera" or world.field_phone.photos.is_empty() or world.field_phone.preview==null:
        fails+=1
        push_error("Real 3D camera interaction or image save failed")
    await frames(16)
    await capture("gallery")
    physical("CLOSE")
    if ui.menu!="":
        fails+=1
        push_error("Physical close failed")
    world.field_phone.tick(.5,false)
    var c: Vector2=world.camp.sum_center
    var p:=c+Vector2(-4,27)
    var target:=c+Vector2(19,0)
    position_camera(Vector3(p.x,world.surface_height(p.x,p.y)+5.8,p.y),Vector3(target.x,world.surface_height(target.x,target.y)+1.6,target.y),60)
    await capture("sum")
    var h: Vector2=world.camp.home
    p=h+Vector2(17,29)
    target=h+Vector2(22,0)
    position_camera(Vector3(p.x,world.surface_height(p.x,p.y)+6.3,p.y),Vector3(target.x,world.surface_height(target.x,target.y)+.9,target.y),58)
    await capture("camp")
    world.vehicle.engine_running=false
    world.vehicle.engine_audio.update_engine(.1,0,0,false,false)
    world.queue_free()
    await process_frame
    print("REBORN 3.2 Visual screenshots: ","PASS" if fails==0 else "FAIL")
    quit(0 if fails==0 else 1)
