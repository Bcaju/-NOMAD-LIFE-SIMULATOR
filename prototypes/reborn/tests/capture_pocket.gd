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
func capture(key: String) -> void:
    for i in range(7): await process_frame
    await RenderingServer.frame_post_draw
    var image:=root.get_texture().get_image()
    if image==null or image.is_empty() or image.save_png("user://reborn-30-"+key+".png")!=OK:
        fails+=1
        push_error("Could not capture "+key)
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
    world.vehicle.override_controls=true
    world.vehicle.test_controls=Vector3(0,0,1)
    for i in range(65): await physics_frame
    ui.open_phone()
    await capture("aura")
    tap("APP_STYLE")
    await capture("devices")
    tap("STYLE_SLATE")
    tap("HOME")
    await capture("ridge")
    tap("APP_MAP")
    var dest:=Vector2(world.road_x(-160),-160)
    var p: Vector2=ui.phone_map.to_screen(dest,ui.phone_area())*ui.scale_factor()
    ui.route_touch(44,true,p)
    ui.route_touch(44,false,p)
    await capture("maps")
    tap("BANK")
    tap("AMOUNT_500")
    tap("TRANSFER")
    await capture("bank")
    tap("MARKET")
    tap("FLEET_PAGE")
    await capture("fleet")
    tap("VEHICLE")
    await capture("vehicle")
    tap("CAMP")
    tap("SERVICE_PAGE")
    await capture("services")
    ui.close_menu()
    world.vehicle.engine_running=false
    world.vehicle.engine_audio.update_engine(.1,0,0,false,false)
    await process_frame
    world.queue_free()
    await process_frame
    print("REBORN 3.0 Pocket screenshots: ","PASS" if fails==0 else "FAIL")
    quit(0 if fails==0 else 1)
