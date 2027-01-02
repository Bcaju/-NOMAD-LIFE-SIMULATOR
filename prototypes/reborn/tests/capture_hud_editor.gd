extends SceneTree
const SCENE=preload("res://immersion.tscn")
var world: Node3D
var car: RigidBody3D
var ui: Control
var failures:=0

func _initialize() -> void: call_deferred("run")

func ticks(n: int) -> void:
    for i in range(n): await physics_frame

func capture(view: String) -> void:
    for i in range(3): await process_frame
    await RenderingServer.frame_post_draw
    var im:=root.get_texture().get_image()
    if im==null or im.is_empty() or im.save_png("user://reborn-26-"+view+".png")!=OK:
        failures+=1
        push_error("Capture failed: "+view)

func tap(r: Rect2) -> void:
    ui.route_touch(70,true,r.get_center())
    ui.route_touch(70,false,r.get_center())

func logical_tap(r: Rect2) -> void: tap(ui.scaled_rect(r))

func action(k: String) -> void: tap(ui.action_rect(ui.ACTIONS.find(k)))

func drag_control(key: String,target: Vector2) -> void:
    var start: Vector2=ui.element_screen_rect(key).get_center()
    var dest: Vector2=target*ui.scale_factor()
    ui.route_touch(21,true,start)
    ui.route_drag(21,dest,dest-start)
    ui.route_touch(21,false,dest)

func run() -> void:
    if DisplayServer.get_name()=="headless":
        push_error("Actual rendered viewport required")
        quit(1)
        return
    world=SCENE.instantiate()
    root.add_child(world)
    car=world.vehicle
    world.clock_running=false
    world.set_graphics_profile(2)
    world.set_world_hour(12.75)
    world.set_touch(true)
    ui=world.touch_ui
    car.override_controls=true
    car.test_controls=Vector3(0,0,1)
    await ticks(55)
    await capture("default")
    action("S")
    await capture("settings")
    logical_tap(ui.settings_edit_rect())
    drag_control("GAS",Vector2(ui.logical_size().x-86,308))
    logical_tap(ui.editor_button("+"))
    logical_tap(ui.editor_button("+"))
    drag_control("STEER",Vector2(128,385))
    logical_tap(ui.editor_button("+"))
    if not ui.layout_valid():
        failures+=1
        push_error("Customized layout collision")
    await capture("editor")
    logical_tap(ui.editor_button("SAVE"))
    car.override_controls=false
    ui.route_touch(1,true,ui.pedal_rect("GAS").get_center())
    await ticks(87)
    await capture("custom")
    ui.release_all()
    action("C")
    action("C")
    await ticks(8)
    await capture("cockpit")
    action("C")
    action("P")
    var start: Vector2=ui.player_location()
    var target_z: float=clampf(start.y-240,-500,500)
    var dest:=Vector2(world.road_x(target_z),target_z)
    var pos: Vector2=ui.phone_map.to_screen(dest,ui.phone_area())
    logical_tap(Rect2(pos-Vector2.ONE,Vector2.ONE*2))
    if not ui.phone_map.has_waypoint:
        failures+=1
        push_error("GPS waypoint failed")
    await capture("map")
    logical_tap(ui.phone_button("ZOOM+"))
    logical_tap(ui.phone_button("ZOOM+"))
    logical_tap(ui.phone_button("CENTER"))
    await capture("zoom")
    logical_tap(ui.phone_button("VEHICLE"))
    await capture("vehicle")
    logical_tap(ui.phone_button("CLOSE"))
    print("REBORN 2.6 captures: ","PASS" if failures==0 else "FAIL")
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
