extends SceneTree
const PRO=preload("res://pro.tscn")
const Powertrain=preload("res://pro_powertrain.gd")
const ClimbSite=preload("res://pro_climb_site.gd")
var world: Node3D
var car: RigidBody3D
var failures:=0

func check(condition: bool,message: String) -> void:
    if not condition:
        failures+=1
        push_error(message)

func _initialize() -> void:
    call_deferred("run")

func ticks(count: int,cmd: Vector3=Vector3.ZERO) -> void:
    car.test_controls=cmd
    for i in range(count):
        await physics_frame

func settle(x: float,z: float,h: float) -> void:
    car.place_at(x,z,h)
    await ticks(100,Vector3(0,0,1))

func road(z: float) -> void:
    var x: float=world.road_x(z)
    await settle(x,z,-atan2(world.road_x(z-1)-x,1.0))

func clear_at(p: Vector3,radius: float) -> bool:
    for other: Vector3 in world.woodland.tree_origins:
        if Vector2(p.x-other.x,p.z-other.z).length()<radius:
            return false
    for other: Vector3 in world.woodland.outcrop_origins:
        if Vector2(p.x-other.x,p.z-other.z).length()<radius+4.0:
            return false
    return true

func run() -> void:
    var pt=Powertrain.new()
    var ratio: float=pt.total_ratio(false)
    check(pt.total_ratio(true)>ratio*2,"Low range multiplies gear ratio")
    check(pt.torque_at(2200)>pt.torque_at(4500),"Representative torque curve")
    for i in range(180):
        pt.update(1.0/60.0,15.0,1.0,false,0.0)
    check(pt.gear>1 and pt.shifts>0,"Automatic upshift")
    check(pt.rpm>=pt.IDLE and pt.rpm<=pt.REDLINE,"RPM bounds")
    for i in range(180):
        pt.update(1.0/60.0,1.0,1.0,false,0.0)
    check(pt.gear==1,"Automatic downshift")
    pt.update(1.0/60.0,0.0,-1.0,false,0.0)
    check(pt.direction==-1 and pt.gear_label()=="R","Reverse selection")

    world=PRO.instantiate()
    root.add_child(world)
    car=world.vehicle
    car.override_controls=true
    world.clock_running=false
    await road(95)
    var clearance: float=car.global_position.y-world.surface_height(car.global_position.x,car.global_position.z)
    print("Suspension loaded: ",car.grounded_wheels," contacts; length ",car.wheel_length,"; loads ",car.wheel_load,"; clearance ",clearance)
    check(car.grounded_wheels>=3,"Vehicle rests on at least three tire rays")
    check(clearance>0.65 and clearance<1.25,"Chassis supported without floating or sinking")
    var sum_load:=0.0
    var low:=1.0
    var high:=0.0
    for i in range(4):
        check(car.wheel_length[i]>=car.MIN_LENGTH and car.wheel_length[i]<=car.REST,"Suspension bounded")
        check(car.wheel_load[i]>=0.0,"Nonnegative spring force")
        sum_load+=car.wheel_load[i]
        low=minf(low,car.compression[i])
        high=maxf(high,car.compression[i])
        check(car.model.wheels[i].position.distance_to(car.local_wheel[i]+Vector3.UP*0.95)<0.005,"Wheel mesh follows actual ray suspension")
    check(sum_load>car.mass*7.0 and sum_load<car.mass*13.0,"Suspension supports weight")
    check(high-low>0.002,"Independent compression over road ruts")
    var start: Vector3=car.global_position
    await ticks(180,Vector3(1,0,0))
    var dry: float=car.speed_kph()
    var travelled: float=car.global_position.distance_to(start)
    print("Dry: ",dry," km/h, ",travelled," m; gear ",car.powertrain.gear_label(),"; rpm ",car.powertrain.rpm)
    check(travelled>4.0 and dry>12.0,"Real 4x4 propulsion")
    check(car.powertrain.rpm>1200,"Engine revs with motion")
    await ticks(180,Vector3(1,0,0))
    print("Live automatic shifting: ",car.powertrain.gear_label(),"; shifts ",car.powertrain.shifts)
    check(car.powertrain.shifts>0 and car.powertrain.gear>1,"Live motion triggers automatic shift")
    var brake_start: Vector3=car.global_position
    await ticks(210,Vector3(0,0,1))
    print("Brake: ",car.speed_kph()," km/h; travel ",car.global_position.distance_to(brake_start))
    check(car.speed_kph()<1.3,"Physical brakes stop car")
    var reverse_start: Vector3=car.global_position
    var forward_dir: Vector3=car.forward()
    await ticks(150,Vector3(-1,0,0))
    print("Reverse: ",(car.global_position-reverse_start).dot(forward_dir)," m; ",car.powertrain.gear_label())
    check((car.global_position-reverse_start).dot(forward_dir)<-2.0 and car.powertrain.direction==-1,"Reverse moves backward")

    await road(95)
    var heading_start: float=car.heading
    await ticks(180,Vector3(1,0.52,0))
    print("Steering yaw: ",absf(angle_difference(car.heading,heading_start))," rad")
    check(absf(angle_difference(car.heading,heading_start))>0.22,"Tire lateral force produces steering")
    check(car.global_basis.y.y>0.50,"Steer with stable chassis body")
    check(absf(car.model.steer_wheel.rotation.z)>0.1,"Steering wheel animation")

    world.set_weather(2,true)
    await road(95)
    await ticks(180,Vector3(1,0,0))
    var wet: float=car.speed_kph()
    print("Wet: ",wet," km/h")
    check(wet<dry*0.97,"Wet grip influences physical motion")
    world.set_season(3,true)
    await road(95)
    await ticks(180,Vector3(1,0,0))
    var snow: float=car.speed_kph()
    print("Snow: ",snow," km/h")
    check(snow<dry*0.84,"Snow reduces available traction")
    world.set_season(1,true)
    world.set_weather(0,true)

    # Genuine continuous moderate foothill segment, not a cliff-shaped step.
    var site: Dictionary=ClimbSite.find_site(world)
    check(not site.is_empty(),"Climb site exists")
    if not site.is_empty():
        var p: Vector3=site.position
        var up: Vector3=site.up
        car.low_range=true
        await settle(p.x,p.z,atan2(-up.x,-up.z))
        var start_climb: Vector3=car.global_position
        await ticks(300,Vector3(1,0,0))
        var rise: float=car.global_position.y-start_climb.y
        var advance: float=(car.global_position-start_climb).dot(up)
        print("4L climb: ",advance," m advance, ",rise," m rise; body up ",car.global_basis.y.y)
        check(advance>3 and rise>0.5,"Low-range physical climb")
        car.low_range=false

    await road(95)
    var barrier_start: Vector3=car.global_position
    var f: Vector3=car.forward()
    var shape:=BoxShape3D.new()
    shape.size=Vector3(8,4,0.7)
    var wall: StaticBody3D=world.physics_world.body_shape("ProBarrier",shape,barrier_start+f*9.0+Vector3.UP,2)
    wall.rotation.y=car.heading
    await ticks(240,Vector3(1,0,0))
    print("Obstacle distance: ",(car.global_position-barrier_start).dot(f)," m; speed ",car.speed_kph())
    check((car.global_position-barrier_start).dot(f)<8.0 and car.speed_kph()<3.0,"Rigid collision stops vehicle")
    wall.queue_free()
    await physics_frame

    await settle(world.river_x(0.0),0.0,0.0)
    await ticks(180,Vector3(1,0,0))
    print("Deep water: ",car.speed_kph()," km/h")
    check(car.speed_kph()<dry*0.50,"Water drag and torque reduction")
    world.respawn_vehicle()
    await ticks(90,Vector3(0,0,1))
    check(car.speed_kph()<1.0 and car.grounded_wheels>=3,"Reset returns stable car")
    world.camera_mode=2
    world.update_drive_camera(1.0/60.0)
    check(world.camera.global_position.distance_to(car.global_position+car.global_basis*Vector3(-0.43,0.81,0.34))<0.05,"Cockpit camera follows rigid body")
    check(car.model.gear_display.text==car.powertrain.gear_label(),"Live gear display")
    check(car.model.speed_display.text.ends_with("km/h"),"Live speed display")
    check(absf(car.model.rpm_needle.rotation.z)>0.1,"Live tachometer needle")
    car.lights_on=true
    await ticks(3)
    check(car.model.lamps[0].visible and car.model.lamps[1].visible,"Active headlamps")
    await process_frame
    await process_frame
    check(world.terrain_material.get_shader_parameter("trail_lamps_enabled")==true,"Terrain headlamp projection enabled")
    print("REBORN Pro checks: ","PASS" if failures==0 else "FAIL")
    quit(0 if failures==0 else 1)
