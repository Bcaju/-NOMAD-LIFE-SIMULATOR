extends Node

var failures:=0
func check(ok:bool,label:String) -> void:
    print("PASS: " if ok else "FAIL: ",label)
    if not ok: failures+=1

func _ready() -> void:
    var car=preload("res://scenes/vehicles/uaz.tscn").instantiate()
    add_child(car)
    car.set_physics_process(false)
    var force:float=car.mass*9.81*.25
    var open:Vector2=car.axle_pull(force,1.,0.,false)
    var locked:Vector2=car.axle_pull(force,1.,0.,true)
    check(open.x==open.y and locked.y>open.y and locked.x==open.x,"locker transfers effort to firm side")
    check(locked.x+locked.y<=2.*force and car.axle_pull(-force,0.,1.,true)==-Vector2(locked.y,locked.x),"reverse symmetry and bounded effort")
    check(car.axle_pull(0,1.,0.,true)==Vector2.ZERO,"no locker propulsion in neutral")
    car.sinkage=.9
    check(car.axle_pull(force,1.,1.,false).x<open.x,"deep ruts limit pull")
    car.sinkage=0.
    car.softness=Vector4(0,0,1,1)
    var totals:=[]
    for mode in 3:
        car.set_drive_mode(mode)
        car.engine_force=force if mode==0 else force*.5
        car.distribute_pull()
        var total:float=car.front_left.engine_force+car.front_right.engine_force+car.rear_left.engine_force+car.rear_right.engine_force
        totals.append(total)
        print(car.drive_modes[mode]," split-ground pull ",total," N")
        check(car.wheelspin>0. and total<=force*2.,"limited traction "+car.drive_modes[mode])
    check(totals[1]>totals[0] and totals[2]==totals[1],"4WD gains front grip at equal axle input")
    car.set_drive_mode(0)
    car.softness=Vector4.ZERO
    car.distribute_pull()
    check(car.front_left.engine_force==0 and car.front_right.engine_force==0 and car.wheelspin==0,"2H clears front drive and slip")
    car.free()
    await climb()
    get_tree().quit(int(failures))

class SplitSurface extends Node:
    func surface_at(x:float,_z:float) -> int:
        return 4 if fposmod(x+6.,12.)<6. else 0

func climb() -> void:
    var world:=Node.new()
    world.name="World"
    add_child(world)
    var terrain:=SplitSurface.new()
    terrain.name="Terrain"
    world.add_child(terrain)
    var ramp:=StaticBody3D.new()
    var shape:=CollisionShape3D.new()
    shape.shape=BoxShape3D.new()
    shape.shape.size=Vector3(100,1,180)
    shape.position.y=-.5
    ramp.add_child(shape)
    ramp.rotation_degrees.x=-14.
    add_child(ramp)
    var cars:=[]
    for mode in [0,1,2,2]:
        var v=preload("res://scenes/vehicles/uaz.tscn").instantiate()
        v.transform=ramp.transform*Transform3D(Basis.IDENTITY,Vector3(cars.size()*12-24,.8,0))
        add_child(v)
        v.set_drive_mode(mode)
        v.transmission.switch(v,true)
        v.transmission.locked=cars.size()==3
        v.motor.start_engine()
        cars.append(v)
    for frame in 60: await get_tree().physics_frame
    var starts:=[]
    for v in cars:
        starts.append(v.position)
        v.transmission.select_range(v,"D")
        v.mobile_controls.set_physics_process(false)
        v.mobile_controls.set_process(false)
        v.mobile_controls.gas=1
    for frame in 180: await get_tree().physics_frame
    var distances:=[]
    for i in cars.size():
        var v=cars[i]
        var metres:float=(v.position-starts[i]).dot(ramp.basis.z)
        distances.append(metres)
        print("Split slope ",v.drive_modes[v.drive_mode]," lock=",v.transmission.locked," ",metres," m")
    check(distances[1]>maxf(0.,distances[0]),"4H makes progress on split slope")
    check(distances[2]>distances[1] and distances[3]>distances[2],"low range and locker help climb split slope")
