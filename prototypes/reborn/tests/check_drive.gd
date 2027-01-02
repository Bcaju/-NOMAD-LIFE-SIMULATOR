extends SceneTree
const DRIVE=preload("res://drive.tscn")
const Surfaces=preload("res://drive_surfaces.gd")
var world: Node3D
var car: CharacterBody3D
var failures:=0

func check(condition: bool,message: String) -> void:
    if not condition:
        failures+=1
        push_error(message)

func _initialize() -> void:
    call_deferred("run")

func ticks(count: int,controls: Vector3=Vector3.ZERO) -> void:
    car.test_controls=controls
    for i in range(count):
        await physics_frame

func settle(x: float,z: float,heading: float) -> void:
    car.place_at(x,z,heading)
    await ticks(45,Vector3(0,0,1))

func on_road(z: float) -> void:
    var x: float=world.road_x(z)
    await settle(x,z,-atan2(world.road_x(z-1)-x,1))

func clear_at(p: Vector3,radius: float) -> bool:
    for other: Vector3 in world.woodland.tree_origins:
        if Vector2(p.x-other.x,p.z-other.z).length()<radius:
            return false
    for other: Vector3 in world.woodland.outcrop_origins:
        if Vector2(p.x-other.x,p.z-other.z).length()<radius+4.0:
            return false
    return true

func run() -> void:
    world=DRIVE.instantiate()
    root.add_child(world)
    car=world.vehicle
    car.override_controls=true
    world.clock_running=false
    await ticks(60)
    check(car.is_on_floor(),"Spawn settles on terrain")
    var pc=world.physics_world
    check(pc.tree_count==world.woodland.tree_origins.size(),"All trunks collidable")
    check(pc.rock_count==world.woodland.outcrop_origins.size(),"All outcrops collidable")
    check(pc.border_count==4,"Playable valley bounded")
    check(pc.terrain_body.get_child(0).shape.get_faces().size()==world.NX*world.NZ*6,"Collision triangle count matches mesh")
    var worst:=0.0
    for z: float in [-425.0,-180.0,0.0,95.0,330.0]:
        for x: float in [-275.0,-100.0,world.river_x(z),world.road_x(z)-1.13,world.road_x(z),170.0,275.0]:
            var h: float=world.surface_height(x,z)
            var q:=PhysicsRayQueryParameters3D.create(Vector3(x,h+10,z),Vector3(x,h-5,z),1)
            var hit:=world.get_world_3d().direct_space_state.intersect_ray(q)
            check(not hit.is_empty(),"Terrain ray misses")
            if not hit.is_empty():
                worst=maxf(worst,absf(hit.position.y-h))
    print("Terrain ray max height error: ",worst," m")
    check(worst<0.025,"Collision geometry differs from terrain")
    var tree: Vector3=world.woodland.tree_origins[0]
    var hit_tree:=world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(tree+Vector3(-3,0.7,0),tree+Vector3(3,0.7,0),2))
    check(not hit_tree.is_empty(),"Tree trunk ray misses")
    var rock: Transform3D=world.woodland.shadow_rocks[0]
    var hit_rock:=world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(rock.origin+Vector3.UP*10.0,rock.origin-Vector3.UP,2))
    check(not hit_rock.is_empty(),"Large outcrop ray misses")

    await on_road(95.0)
    var origin: Vector3=car.global_position
    await ticks(180,Vector3(1,0,0))
    var moved: float=car.global_position.distance_to(origin)
    var speed: float=car.speed_kph()
    print("Dry acceleration: ",moved," m, ",speed," km/h; grounded ",car.is_on_floor())
    check(moved>8 and speed>15,"Throttle moves 4x4 on real terrain")
    check(car.global_position.y-world.surface_height(car.global_position.x,car.global_position.z)<1.0,"No floating")
    var brake_start: Vector3=car.global_position
    await ticks(180,Vector3(0,0,1))
    print("Brake travel: ",car.global_position.distance_to(brake_start)," m, speed ",car.speed_kph())
    check(car.speed_kph()<1.0,"Space brake stops")
    var before_reverse: Vector3=car.global_position
    var f: Vector3=car.forward()
    await ticks(120,Vector3(-1,0,0))
    check((car.global_position-before_reverse).dot(f)<-3.0,"Reverse moves backward")

    await on_road(95.0)
    var angle: float=car.heading
    await ticks(150,Vector3(1,0.65,0))
    print("Turn angle: ",absf(car.heading-angle)," rad")
    check(absf(car.heading-angle)>0.35,"Steer changes yaw while moving")

    var dry: Dictionary=Surfaces.sample(world,Vector3(world.road_x(95.0),0,95))
    world.set_weather(2,true)
    var wet: Dictionary=Surfaces.sample(world,Vector3(world.road_x(95.0),0,95))
    var mud: Dictionary=Surfaces.sample(world,Vector3(world.road_x(95.0)+14,0,95))
    check(wet.grip<dry.grip and mud.grip<wet.grip,"Rain and mud reduce grip")
    await on_road(95.0)
    await ticks(180,Vector3(1,0,0))
    print("Wet acceleration: ",car.speed_kph()," km/h")
    check(car.speed_kph()<speed*0.9,"Wet road has slower acceleration")
    world.set_season(3,true)
    var snow: Dictionary=Surfaces.sample(world,Vector3(world.road_x(95.0),0,95))
    check(snow.grip<wet.grip,"Snow reduces grip")
    await on_road(95.0)
    await ticks(180,Vector3(1,0,0))
    print("Snow acceleration: ",car.speed_kph()," km/h")
    check(car.speed_kph()<speed*0.75,"Snow traction affects actual motion")
    world.set_season(1,true)
    world.set_weather(0,true)

    # Find a genuine, moderate and unobstructed climb, then drive it in low range.
    var slope:=Vector3.ZERO
    var uphill:=Vector3.ZERO
    var found:=false
    for z in range(-360,350,10):
        if found:
            break
        for x in range(75,245,8):
            var p:=Vector3(x,world.surface_height(x,z),z)
            var n: Vector3=world.surface_normal(x,z,2.0)
            var up:=Vector3(-n.x,0,-n.z).normalized()
            if n.y>0.86 and n.y<0.95 and clear_at(p,12.0):
                var end:=p+up*14.0
                if world.surface_height(end.x,end.z)-p.y>2.5 and clear_at(end,10.0):
                    slope=p
                    uphill=up
                    found=true
                    break
    check(found,"Moderate climb test site")
    if found:
        car.low_range=true
        await settle(slope.x,slope.z,atan2(-uphill.x,-uphill.z))
        var start: Vector3=car.global_position
        await ticks(300,Vector3(1,0,0))
        print("Low-range climb: ",car.global_position-start," m; speed ",car.speed_kph())
        check((car.global_position-start).dot(uphill)>4.0 and car.global_position.y-start.y>0.7,"4L climbs actual terrain")
        car.low_range=false

    # Controlled barrier at the spawn route lets the physics test distinguish collision from scenery.
    await on_road(95.0)
    var start: Vector3=car.global_position
    f=car.forward()
    var wall_shape:=BoxShape3D.new()
    wall_shape.size=Vector3(8,4,0.6)
    var wall: StaticBody3D=pc.body_shape("TestBarrier",wall_shape,start+f*9.0+Vector3.UP,2)
    wall.rotation.y=car.heading
    await ticks(240,Vector3(1,0,0))
    print("Barrier travel: ",(car.global_position-start).dot(f)," m")
    check((car.global_position-start).dot(f)<8.0 and car.speed_kph()<2.0,"Collision stops vehicle")
    wall.queue_free()
    await physics_frame

    var river: Vector3=Vector3(world.river_x(0),0,0)
    var water: Dictionary=Surfaces.sample(world,river)
    check(water.depth>0.55 and water.drag>3.0,"Depth-dependent wading resistance")
    await settle(river.x,river.z,0)
    await ticks(180,Vector3(1,0,0))
    print("Deep water speed: ",car.speed_kph()," km/h")
    check(car.speed_kph()<speed*0.55,"Deep water slows actual motion")
    world.respawn_vehicle()
    await ticks(60)
    check(car.global_position.distance_to(Vector3(world.road_x(95),world.surface_height(world.road_x(95),95),95))<1.0 and car.speed_kph()<1.0,"Respawn resets safely")
    print("REBORN drive checks: ","PASS" if failures==0 else "FAIL")
    quit(0 if failures==0 else 1)
