extends SceneTree
# Eight actual viewport captures; no generated or composited screenshot substitutes.
const DRIVE=preload("res://drive.tscn")
var world: Node3D
var car: CharacterBody3D
var failures:=0

func _initialize() -> void:
    call_deferred("run")

func settle(x: float,z: float,heading: float) -> void:
    car.place_at(x,z,heading)
    car.test_controls=Vector3(0,0,1)
    world.camera_initialized=false
    for i in range(22):
        await physics_frame

func capture(label: String) -> void:
    for i in range(4):
        await process_frame
    await RenderingServer.frame_post_draw
    var image:=root.get_texture().get_image()
    if image==null or image.is_empty() or image.save_png("user://reborn-drive-"+label+".png")!=OK:
        failures+=1
        push_error("Capture failed: "+label)

func run() -> void:
    if DisplayServer.get_name()=="headless":
        push_error("Capture requires a renderer")
        quit(1)
        return
    world=DRIVE.instantiate()
    root.add_child(world)
    car=world.vehicle
    car.override_controls=true
    world.clock_running=false
    world.set_world_hour(12.75)
    await settle(world.road_x(95),95,-atan2(world.road_x(94)-world.road_x(95),1))
    car.test_controls=Vector3(1,0,0)
    for i in range(34):
        await physics_frame
    await capture("chase")
    world.hood_view=true
    await capture("hood")
    world.hood_view=false
    car.test_controls=Vector3(0,0,1)
    await settle(world.road_x(30),30,-atan2(world.road_x(29)-world.road_x(30),1))
    # External three-quarter view of the actual original model, parked on gravel.
    world.set_process(false)
    var p: Vector3=car.global_position
    var f: Vector3=car.forward()
    var right:=Vector3(f.z,0,-f.x)
    world.camera.position=p+f*5.8+right*4.4+Vector3.UP*2.8
    world.camera.look_at(p+Vector3.UP*1.1,Vector3.UP)
    await capture("model")
    world.set_process(true)
    await settle(76.0,-38.0,-0.75)
    world.camera_initialized=false
    await capture("meadow")
    # Find the same unobstructed moderate climb as the headless motion check.
    var found:=false
    for z in range(-360,350,10):
        if found:
            break
        for x in range(75,245,8):
            var n: Vector3=world.surface_normal(x,z,2.0)
            var p2:=Vector3(x,world.surface_height(x,z),z)
            var clear:=true
            var up:=Vector3(-n.x,0,-n.z).normalized()
            var end:=p2+up*14.0
            if n.y<=0.86 or n.y>=0.95 or world.surface_height(end.x,end.z)-p2.y<=2.5:
                continue
            for tree: Vector3 in world.woodland.tree_origins:
                if Vector2(tree.x-p2.x,tree.z-p2.z).length()<13 or Vector2(tree.x-end.x,tree.z-end.z).length()<10:
                    clear=false
                    break
            for rock: Vector3 in world.woodland.outcrop_origins:
                if Vector2(rock.x-p2.x,rock.z-p2.z).length()<16 or Vector2(rock.x-end.x,rock.z-end.z).length()<14:
                    clear=false
                    break
            if clear:
                car.low_range=true
                await settle(p2.x,p2.z,atan2(-up.x,-up.z))
                car.test_controls=Vector3(1,0,0)
                for i in range(40):
                    await physics_frame
                found=true
                break
    if not found:
        failures+=1
        push_error("No unobstructed climb for preview")
    await capture("climb")
    car.low_range=false
    world.set_weather(2,true)
    await settle(world.road_x(-30),-30,-atan2(world.road_x(-31)-world.road_x(-30),1))
    await capture("rain")
    world.set_season(3,true)
    world.set_weather(0,true)
    await settle(world.road_x(45),45,-atan2(world.road_x(44)-world.road_x(45),1))
    await capture("snow")
    world.set_season(1,true)
    world.set_weather(0,true)
    var z_r:=40.0
    var shore: float=world.river_shore_x(z_r,1)
    await settle(shore+3.9,z_r,PI*0.5)
    await capture("river")
    print("REBORN drive captures: ","PASS" if failures==0 else "FAIL")
    quit(0 if failures==0 else 1)
