extends SceneTree
const PRO=preload("res://pro.tscn")
const ClimbSite=preload("res://pro_climb_site.gd")
var world: Node3D
var car: RigidBody3D
var failures:=0

func _initialize() -> void:
    call_deferred("run")

func ticks(n: int,cmd: Vector3=Vector3.ZERO) -> void:
    car.test_controls=cmd
    for i in range(n):
        await physics_frame

func settle(x: float,z: float,h: float) -> void:
    car.place_at(x,z,h)
    world.camera_initialized=false
    await ticks(40,Vector3(0,0,1))

func road(z: float) -> void:
    var x: float=world.road_x(z)
    await settle(x,z,-atan2(world.road_x(z-1)-x,1.0))

func capture(name_hint: String) -> void:
    for i in range(4):
        await process_frame
    await RenderingServer.frame_post_draw
    var im:=root.get_texture().get_image()
    if im==null or im.is_empty() or im.save_png("user://reborn-pro-"+name_hint+".png")!=OK:
        failures+=1
        push_error("Capture failed: "+name_hint)

func exterior(offset: Vector3,target: Vector3,view: String,fov: float=66.0) -> void:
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

func lighting_sample() -> float:
    for i in range(5):
        await process_frame
    await RenderingServer.frame_post_draw
    var im:=root.get_texture().get_image()
    var sum:=0.0
    var count:=0
    for y in range(260,470,5):
        for x in range(400,560,5):
            var color:=im.get_pixel(x,y)
            sum+=color.get_luminance()
            count+=1
    return sum/maxi(1,count)

func run() -> void:
    if DisplayServer.get_name()=="headless":
        push_error("Capture requires renderer")
        quit(1)
        return
    world=PRO.instantiate()
    root.add_child(world)
    car=world.vehicle
    car.override_controls=true
    world.clock_running=false
    world.set_world_hour(12.75)
    world.set_graphics_profile(2)
    await road(30.0)
    await exterior(Vector3(-5.0,2.45,-5.5),Vector3(0,0.12,0),"exterior",59.0)
    await exterior(Vector3(4.7,1.70,5.1),Vector3(0,0.1,0.1),"rear",60.0)
    await exterior(Vector3(-2.25,-0.48,-2.4),Vector3(-0.62,-0.42,-1.05),"suspension",55.0)

    await road(95.0)
    world.set_graphics_profile(1)
    world.camera_mode=2
    await ticks(42,Vector3(1,0,0))
    await capture("cockpit")
    world.camera_mode=0
    await ticks(24,Vector3(1,0,0))
    var site: Dictionary=ClimbSite.find_site(world)
    if site.is_empty():
        failures+=1
        push_error("Missing climb site")
    else:
        var p: Vector3=site.position
        var up: Vector3=site.up
        car.low_range=true
        await settle(p.x,p.z,atan2(-up.x,-up.z))
        await ticks(85,Vector3(1,0,0))
    await capture("climb")
    car.low_range=false
    world.set_weather(2,true)
    await road(-30.0)
    await ticks(48,Vector3(1,0,0))
    await capture("rain")
    world.set_season(3,true)
    world.set_weather(0,true)
    await road(45.0)
    await ticks(38,Vector3(1,0,0))
    await capture("snow")
    world.set_season(1,true)
    world.set_weather(0,true)
    world.set_world_hour(0.0)
    await road(95.0)
    world.camera_mode=1
    car.lights_on=false
    await ticks(12,Vector3(0,0,1))
    var dark_luma:=await lighting_sample()
    car.lights_on=true
    await ticks(12,Vector3(0,0,1))
    var lit_luma:=await lighting_sample()
    print("Headlamp image region luma: off ",dark_luma," on ",lit_luma)
    if lit_luma<dark_luma+0.02:
        failures+=1
        push_error("Headlamp beam does not sufficiently illuminate preview")
    await capture("night")
    print("REBORN Pro captures: ","PASS" if failures==0 else "FAIL")
    quit(0 if failures==0 else 1)
