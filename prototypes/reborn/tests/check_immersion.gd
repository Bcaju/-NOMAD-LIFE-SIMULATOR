extends SceneTree
const SCENE=preload("res://immersion.tscn")
var world: Node3D
var car: RigidBody3D
var failures:=0
var checks:=0

func _initialize() -> void:
    call_deferred("run")

func check(condition: bool,message: String) -> void:
    checks+=1
    if not condition:
        failures+=1
        push_error(message)

func ticks(n: int) -> void:
    for i in range(n):
        await physics_frame

func run() -> void:
    world=SCENE.instantiate()
    root.add_child(world)
    car=world.vehicle
    world.clock_running=false
    car.override_controls=true
    car.test_controls=Vector3(0,0,1)
    await ticks(110)
    check(world.seated and car.occupied and not world.player.active,"Starts seated; walker disabled")
    check(car.model.panels.size()==6 and car.model.panels_closed(),"Six closed articulated panels")
    check(car.engine_audio.idle_player.stream.loop_end==48000 and car.engine_audio.load_player.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"Two seamless engine loops")
    car.engine_audio.update_engine(1.0,2800,1,true,false)
    check(car.engine_audio.pitch>2.0 and car.engine_audio.blend>0.9,"RPM and load change pitch/crossfade")
    check(car.engine_audio.idle_player.playing and car.engine_audio.load_player.playing,"Audio voices playing")
    check(car.toggle_engine() and not car.engine_running,"Ignition off")
    car.test_controls=Vector3(1,0,0)
    await ticks(70)
    check(car.controls().z==1 and car.speed_kph()<1.3,"Ignition off prevents acceleration")
    check(not car.engine_audio.idle_player.playing and not car.engine_audio.load_player.playing,"Audio stops with engine")
    check(car.toggle_engine() and car.engine_running,"Start engine")
    car.test_controls=Vector3(0,0,1)
    for key in car.model.PANEL_ORDER:
        check(world.toggle_panel(key),"Open "+key)
    await ticks(65)
    for key in car.model.PANEL_ORDER:
        check(car.model.panels[key].rotation.length()>0.8,"Physical visual hinge rotates: "+key)
    car.test_controls=Vector3(1,0,0)
    await ticks(60)
    check(car.controls().z==1 and car.speed_kph()<1.3,"Open panel interlock")
    for key in car.model.PANEL_ORDER:
        check(world.toggle_panel(key),"Close "+key)
    check(not car.model.panels_closed(),"Interlock remains during closing")
    car.test_controls=Vector3(0,0,1)
    await ticks(65)
    check(car.model.panels_closed(),"All hinges closed")
    check(world.try_exit(),"Safe exit on roadway")
    await ticks(10)
    check(not world.seated and world.player.active and not car.occupied and world.player.collision_layer==8,"Walker collision active and car parked")
    check(car.model.panel_open("driver") or car.model.panel_open("passenger"),"Door opens on exit")
    check(not car.toggle_engine(),"Cannot remotely start/stop")
    var start: Vector3=world.player.global_position
    world.player.motion_override=true
    world.player.test_motion=Vector2(-1,0) if start.x<car.global_position.x else Vector2(1,0)
    await ticks(100)
    var distance: float=world.player.global_position.distance_to(start)
    print("Walk: ",distance," m")
    check(distance>2.0,"Walking uses physical movement")
    check(not world.try_enter(),"Distant entry rejected")
    check(not world.toggle_panel("hood"),"Distant panel operation rejected")
    world.player.test_motion=Vector2.ZERO
    world.player.global_position=start
    await ticks(8)
    check(world.try_enter(),"Re-enter near door")
    check(world.seated and not world.player.active and world.player.collision_layer==0 and car.occupied,"Seated / capsule disabled")
    await ticks(70)
    world.set_touch(true)
    await process_frame
    var ui: Control=world.touch_ui
    var center: Vector2=ui.joystick_center()
    check(ui.route_touch(1,true,center+Vector2(-42,0)),"Joystick first finger")
    check(ui.route_touch(2,true,ui.pedal_rect("GAS").get_center()),"Gas second finger")
    check(ui.drive_vector().x==1 and ui.drive_vector().y>0.5,"Simultaneous gas and steering")
    check(ui.route_touch(3,true,ui.pedal_rect("BRAKE").get_center()) and ui.drive_vector().z==1,"Independent brake finger")
    ui.route_touch(3,false,Vector2.ZERO)
    ui.route_touch(1,false,Vector2.ZERO)
    car.override_controls=false
    await ticks(155)
    print("Touch throttle: ",car.speed_kph()," km/h")
    check(car.speed_kph()>8.0,"Touch input actually accelerates vehicle")
    check(not world.try_exit(),"Moving exit rejected")
    check(not world.toggle_panel("hood"),"Moving panel operation rejected")
    ui.release_all()
    check(ui.drive_vector()==Vector3.ZERO and ui.walk_vector()==Vector2.ZERO,"Release clears all fingers and values")
    world.reset_immersion()
    car.override_controls=true
    car.test_controls=Vector3(0,0,1)
    await ticks(100)
    check(world.seated and car.engine_running and car.model.panels_closed() and car.speed_kph()<1.3,"Reset stable, seated, closed and engine running")
    world.set_touch(false)
    print("REBORN Immersion checks: ","PASS" if failures==0 else "FAIL"," (",checks," checks)")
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
