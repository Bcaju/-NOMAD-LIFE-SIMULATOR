extends SceneTree
const SCENE=preload("res://immersion.tscn")
var failures:=0
var checks:=0
var world: Node3D
var car: RigidBody3D
var ui: Control

func _initialize() -> void:
    call_deferred("run")

func check(condition: bool,message: String) -> void:
    checks+=1
    if not condition:
        failures+=1
        push_error(message)

func ticks(n: int) -> void:
    for i in range(n): await physics_frame

func tap(r: Rect2,index: int=80) -> void:
    ui.route_touch(index,true,r.get_center())
    ui.route_touch(index,false,r.get_center())

func action(key: String) -> void:
    tap(ui.action_rect(ui.ACTIONS.find(key)))

func signal_button(key: String) -> void:
    tap(ui.signal_rect(ui.SIGNALS.find(key)))

func run() -> void:
    world=SCENE.instantiate()
    root.add_child(world)
    world.clock_running=false
    car=world.vehicle
    car.override_controls=true
    car.test_controls=Vector3(0,0,1)
    await ticks(110)
    world.set_touch(true)
    await process_frame
    ui=world.touch_ui
    check(ui.visible and not world.drive_status.get_parent().visible and not world.compact_help.get_parent().visible,"Only the mobile HUD is shown")
    check(ui.size.x>0 and ui.size.y>0,"HUD follows viewport")
    var bounds:=Rect2(Vector2.ZERO,ui.size)
    for i in range(ui.ACTIONS.size()):
        var r: Rect2=ui.action_rect(i)
        check(bounds.encloses(r),"Toolbar button is inside viewport")
    var gauge: Vector2=ui.gauge_center()
    check(gauge.x<ui.size.x*0.5-100*ui.scale_factor(),"Instrument cluster stays off the vehicle centerline")
    var gauge_bounds:=Rect2(gauge-Vector2.ONE*77*ui.scale_factor(),Vector2.ONE*154*ui.scale_factor())
    for i in range(ui.SIGNALS.size()):
        check(not gauge_bounds.intersects(ui.signal_rect(i)),"Signal controls clear the instrument cluster")
        check(not ui.signal_rect(i).intersects(ui.pedal_rect("REV")),"Signal controls clear reverse pedal")
    # Independent controls and actual joystick behavior.
    var c: Vector2=ui.joystick_center()
    check(ui.route_touch(1,true,c+Vector2(-43,0)*ui.scale_factor()),"Pointer steers")
    check(ui.route_touch(2,true,ui.pedal_rect("GAS").get_center()),"Second pointer presses accelerator")
    check(ui.drive_vector().x==1 and ui.drive_vector().y>0.5,"Independent gas/steering")
    check(ui.route_touch(3,true,ui.pedal_rect("BRAKE").get_center()),"Third pointer brakes")
    check(ui.drive_vector().z==1,"Brake active alongside gas")
    ui.route_touch(1,false,c)
    check(ui.drive_vector().y==0 and ui.drive_vector().x==1,"Releasing steering leaves gas held")
    ui.release_all()
    check(ui.drive_vector()==Vector3.ZERO,"Release clears held controls")

    action("S")
    check(ui.menu=="settings" and ui.drive_vector().z==1,"Settings interlock")
    tap(ui.option_rect(0,1))
    check(ui.steering_mode==1,"Arrow mode selected")
    tap(ui.option_rect(1,0))
    check(absf(ui.hud_opacity-0.48)<0.01,"Opacity setting applied")
    tap(ui.option_rect(2,0))
    check(world.graphics_profile==0,"Actual low graphics profile applied")
    tap(ui.option_rect(3,0,2))
    check(not ui.show_map,"Map hidden")
    tap(ui.option_rect(3,1,2))
    check(ui.show_map,"Map shown")
    tap(ui.close_rect())
    check(ui.menu=="","Settings closed")
    ui.route_touch(1,true,ui.arrow_rect(-1).get_center())
    ui.route_touch(2,true,ui.pedal_rect("REV").get_center())
    check(ui.drive_vector()==Vector3(-1,1,0),"Arrow plus reverse works")
    ui.route_touch(3,true,ui.arrow_rect(1).get_center())
    check(ui.drive_vector().y==0,"Opposite arrows cancel")
    ui.release_all()
    action("S")
    tap(ui.option_rect(0,2))
    tap(ui.close_rect())
    check(ui.steering_mode==2,"Wheel selected")
    c=ui.joystick_center()
    var d: float=ui.RADIUS*ui.scale_factor()
    ui.route_touch(1,true,c+Vector2(d,0))
    ui.route_drag(1,c+Vector2(0,d),Vector2(-d,d))
    check(ui.drive_vector().y < -0.6,"Wheel angular drag produces steering")
    ui.route_touch(2,true,ui.pedal_rect("GAS").get_center())
    check(ui.drive_vector().x==1 and ui.drive_vector().y< -0.6,"Wheel and accelerator independent")
    ui.route_touch(1,false,c)
    check(ui.drive_vector().y==0,"Wheel returns to center")
    ui.release_all()

    action("H")
    check(car.lights_on,"Light button toggles real headlamps")
    action("Q")
    check(car.low_range,"4L selected")
    action("Q")
    check(not car.low_range,"4H restored")
    signal_button("LEFT")
    await ticks(5)
    check(car.signal_mode==-1 and car.model.indicator_materials[0].emission_energy_multiplier>1 and car.model.indicator_materials[1].emission_energy_multiplier<1,"Left indicator activates only left material")
    await ticks(30)
    check(not car.signal_lit and car.model.indicator_materials[0].emission_energy_multiplier<1,"Indicator physically blinks off")
    signal_button("HAZARD")
    await ticks(5)
    check(car.signal_mode==2 and car.model.indicator_materials[0].emission_energy_multiplier>1 and car.model.indicator_materials[1].emission_energy_multiplier>1,"Hazards light both sides")
    signal_button("RIGHT")
    await ticks(5)
    check(car.signal_mode==1 and car.model.indicator_materials[1].emission_energy_multiplier>1 and car.model.indicator_materials[0].emission_energy_multiplier<1,"Right indicator")
    signal_button("RIGHT")
    check(car.signal_mode==0,"Indicator toggles off")
    signal_button("HORN")
    check(car.horn_count==1 and car.horn_player.playing and car.horn_player.stream.data.size()>1000,"Real original horn audio triggered")
    action("G")
    check(not car.engine_running,"Ignition button works")
    action("G")
    check(car.engine_running,"Ignition restarts")

    action("F")
    check(ui.menu=="vehicle","Body panel controls open")
    tap(ui.panel_rect(4))
    await ticks(48)
    check(car.model.panel_open("hood") and car.model.panels.hood.rotation.length()>0.8,"Hood menu operates actual hinge")
    tap(ui.panel_rect(4))
    tap(ui.close_rect())
    await ticks(48)
    check(car.model.panels_closed(),"Hood closes")
    # Chase orbit drag changes real camera, camera button cycles views.
    world.update_drive_camera(0.1)
    var cam_before: Vector3=world.camera.global_position
    ui.route_touch(11,true,Vector2(490,220)*ui.scale_factor())
    ui.route_drag(11,Vector2(610,220)*ui.scale_factor(),Vector2(120,0)*ui.scale_factor())
    ui.route_touch(11,false,Vector2.ZERO)
    world.update_drive_camera(1.0)
    check(absf(world.look_yaw)>0.5 and world.camera.global_position.distance_to(cam_before)>1.0,"Chase orbit swipe actually changes camera")
    action("C")
    check(world.camera_mode==1,"Camera changes hood view")
    action("C")
    check(world.camera_mode==2,"Camera changes cockpit")
    action("C")
    check(world.camera_mode==0,"Camera returns chase")
    action("E")
    await ticks(8)
    check(not world.seated and world.player.active,"Exit icon exits vehicle")
    c=ui.joystick_center()
    ui.route_touch(1,true,c+Vector2(-43,0)*ui.scale_factor())
    check(ui.walk_vector().x< -0.5,"Walking always has joystick independent of steering mode")
    ui.release_all()
    action("R")
    check(ui.menu=="reset","Reset confirmation shown")
    tap(ui.option_rect(1,0,2))
    check(not world.seated and ui.menu=="","Cancel preserves position")
    action("R")
    tap(ui.option_rect(1,1,2))
    await ticks(95)
    check(world.seated and car.engine_running and car.model.panels_closed(),"Confirmed reset works")
    car.override_controls=false
    ui.set_steering_mode(1)
    ui.route_touch(2,true,ui.pedal_rect("GAS").get_center())
    await ticks(155)
    check(car.speed_kph()>8.0,"Mobile pedal accelerates vehicle")
    ui.release_all()
    world.set_touch(false)
    check(not ui.visible and world.drive_status.get_parent().visible,"Desktop status restored")
    print("REBORN Mobile HUD checks: ","PASS" if failures==0 else "FAIL"," (",checks," checks)")
    car.horn_player.stop()
    car.engine_running=false
    car.engine_audio.update_engine(0.1,0,0,false,false)
    await process_frame
    OS.delay_msec(180)
    await process_frame
    world.queue_free()
    await process_frame
    OS.delay_msec(100)
    await process_frame
    quit(0 if failures==0 else 1)
