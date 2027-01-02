extends SceneTree
const SCENE=preload("res://immersion.tscn")
var world: Node3D
var car: RigidBody3D
var ui: Control
var checks:=0
var failures:=0
const SAVE: String="user://reborn-2.6-editor-test.cfg"

func _initialize() -> void: call_deferred("run")

func check(condition: bool,label: String) -> void:
    checks+=1
    if not condition:
        failures+=1
        push_error(label)

func tap(r: Rect2) -> void:
    ui.route_touch(71,true,r.get_center())
    ui.route_touch(71,false,r.get_center())

func logical_tap(r: Rect2) -> void: tap(ui.scaled_rect(r))

func action(k: String) -> void: tap(ui.action_rect(ui.ACTIONS.find(k)))

func drag_control(key: String,target: Vector2,index: int=7) -> void:
    var start: Vector2=ui.element_screen_rect(key).get_center()
    var dest: Vector2=target*ui.scale_factor()
    ui.route_touch(index,true,start)
    ui.route_drag(index,dest,dest-start)
    ui.route_touch(index,false,dest)

func run() -> void:
    if FileAccess.file_exists(SAVE): DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
    world=SCENE.instantiate()
    root.add_child(world)
    car=world.vehicle
    car.override_controls=true
    car.test_controls=Vector3(0,0,1)
    world.clock_running=false
    world.set_touch(true)
    await process_frame
    for i in range(70): await physics_frame
    ui=world.touch_ui
    ui.settings_path=SAVE
    var default_gas: Rect2=ui.pedal_rect("GAS")
    check(ui.layout_valid(),"Default HUD has no collisions")
    action("S")
    logical_tap(ui.settings_edit_rect())
    check(ui.menu=="editor" and ui.drive_vector()==Vector3(0,0,1),"Customize button opens editor, brakes vehicle")
    var point:=Vector2(ui.logical_size().x-90,255)
    drag_control("GAS",point)
    check(ui.pedal_rect("GAS").get_center().distance_to(point*ui.scale_factor())<1.0,"Drag changes actual pedal geometry")
    check(ui.selected=="GAS" and not ui.gas,"Editor never accelerates")
    logical_tap(ui.editor_button("+"))
    check(ui.pedal_rect("GAS").size.x>default_gas.size.x,"Resize changes pedal dimensions")
    var moved: Rect2=ui.pedal_rect("GAS")
    drag_control("GAS",ui.element_rect("MAP").get_center())
    check(ui.pedal_rect("GAS").is_equal_approx(moved),"Collision with map rejected")
    logical_tap(ui.editor_button("CANCEL"))
    check(ui.menu=="" and ui.pedal_rect("GAS").is_equal_approx(default_gas),"Cancel restores draft changes")
    ui.open_editor()
    drag_control("GAS",point)
    logical_tap(ui.editor_button("+"))
    drag_control("STEER",Vector2(120,274))
    logical_tap(ui.editor_button("+"))
    check(ui.layout_valid(),"Customized geometry still does not overlap")
    logical_tap(ui.editor_button("SAVE"))
    check(ui.menu=="" and FileAccess.file_exists(SAVE),"Save persists config file")
    var saved_gas: Rect2=ui.pedal_rect("GAS")
    var saved_steer: Vector2=ui.joystick_center()
    ui.route_touch(1,true,default_gas.get_center())
    check(ui.drive_vector().x==0,"Old pedal position no longer accelerates")
    ui.release_all()
    ui.route_touch(1,true,saved_gas.get_center())
    ui.route_touch(2,true,saved_steer-Vector2(48,0)*ui.scale_factor())
    check(ui.drive_vector().x==1 and ui.drive_vector().y>0.5,"Moved and resized steering plus throttle hit correctly")
    ui.release_all()
    action("S")
    tap(ui.option_rect(0,1))
    tap(ui.option_rect(1,0))
    tap(ui.option_rect(2,0))
    tap(ui.option_rect(3,0,2))
    tap(ui.close_rect())
    ui.layout.items.clear()
    ui.steering_mode=0
    ui.hud_opacity=1.0
    ui.show_map=true
    world.set_graphics_profile(2)
    check(ui.load_preferences(),"Settings reload from disk")
    check(ui.pedal_rect("GAS").is_equal_approx(saved_gas) and ui.joystick_center().distance_to(saved_steer)<1.0,"Layout restored after reload")
    check(ui.steering_mode==1 and absf(ui.hud_opacity-0.48)<0.01 and not ui.show_map and world.graphics_profile==0,"All prefs restored")
    ui.route_touch(1,true,ui.arrow_rect(-1).get_center())
    check(ui.drive_vector().y==1,"Moved arrow hit region works")
    ui.release_all()
    ui.open_editor()
    logical_tap(ui.editor_button("RESET"))
    check(ui.pedal_rect("GAS").is_equal_approx(default_gas),"Reset restores defaults in draft")
    logical_tap(ui.editor_button("CANCEL"))
    check(ui.pedal_rect("GAS").is_equal_approx(saved_gas),"Reset can be canceled")
    ui.open_editor()
    logical_tap(ui.editor_button("RESET"))
    logical_tap(ui.editor_button("SAVE"))
    check(ui.layout.items.is_empty() and ui.load_preferences() and ui.layout.items.is_empty(),"Saved reset persists")
    # Phone uses real coordinate projection and an actual map-generated texture.
    action("P")
    logical_tap(ui.phone_button("MAP"))
    check(ui.menu=="phone" and ui.phone_map.texture!=null,"Offline phone and map open")
    check(ui.drive_vector()==Vector3(0,0,1) and ui.walk_vector()==Vector2.ZERO,"Phone input locks movement")
    var map: Rect2=ui.phone_area()
    var dest:=Vector2(world.road_x(-210),-210)
    var screen: Vector2=ui.phone_map.to_screen(dest,map)
    logical_tap(Rect2(screen-Vector2.ONE,Vector2.ONE*2))
    check(ui.phone_map.has_waypoint and ui.phone_map.waypoint.distance_to(dest)<0.5,"Tap creates correct world-space waypoint")
    check(absf(ui.waypoint_distance()-ui.player_location().distance_to(dest))<0.5,"GPS distance reflects real player location")
    logical_tap(ui.phone_button("ZOOM+"))
    check(ui.phone_map.zoom>1.0,"Zoom works")
    var old: Vector2=ui.phone_map.center
    var start: Vector2=map.get_center()*ui.scale_factor()
    ui.route_touch(4,true,start)
    ui.route_drag(4,start+Vector2(24,0)*ui.scale_factor(),Vector2(24,0)*ui.scale_factor())
    ui.route_touch(4,false,start+Vector2(24,0)*ui.scale_factor())
    check(ui.phone_map.center.distance_to(old)>1.0 and ui.phone_map.waypoint.distance_to(dest)<0.5,"Map pans without changing waypoint")
    logical_tap(ui.phone_button("CENTER"))
    var me: Vector2=ui.phone_map.to_screen(ui.player_location(),map)
    check(map.has_point(me),"Recenter shows player")
    logical_tap(ui.phone_button("VEHICLE"))
    check(ui.phone_page=="vehicle","Vehicle diagnostics page")
    logical_tap(ui.phone_button("BODY"))
    check(ui.menu=="vehicle","Phone opens working body controls")
    tap(ui.close_rect())
    action("P")
    logical_tap(ui.phone_button("MAP"))
    logical_tap(ui.phone_button("CLEAR"))
    check(not ui.phone_map.has_waypoint and ui.waypoint_distance()<0,"Clear waypoint")
    logical_tap(ui.phone_button("CLOSE"))
    check(ui.menu=="" and ui.drive_vector()==Vector3.ZERO,"Phone closes without stuck inputs")
    # Malformed data is safely clamped or rejected.
    var broken:=ConfigFile.new()
    broken.set_value("hud","steering",99)
    broken.set_value("hud","opacity",-30.0)
    broken.set_value("layout","elements",{"GAS":Vector3(99,99,99),"UNKNOWN":Vector3.ONE})
    broken.save(SAVE)
    check(ui.load_preferences() and ui.steering_mode==2 and is_equal_approx(ui.hud_opacity,0.48),"Corrupt settings clamped")
    check(not ui.layout.items.has("UNKNOWN") and Rect2(Vector2.ZERO,ui.size).encloses(ui.pedal_rect("GAS")),"Unknown and out-of-range layout entries safe")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
    print("REBORN HUD editor & GPS checks: ","PASS" if failures==0 else "FAIL"," (",checks," checks)")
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
