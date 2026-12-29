extends Node3D

var world
var car
var anchor := Vector3.ZERO
var origin := Vector3.ZERO
var remaining := 0.0
var bog := 0.0
var cable := MeshInstance3D.new()
var model := -1

func setup(scene) -> void:
    world = scene
    car = world.vehicle
    world.add_child(self)
    cable.mesh = BoxMesh.new()
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color("#ffc344")
    cable.material_override = mat
    add_child(cable)
    cable.hide()

func cancel() -> void:
    remaining = 0
    cable.hide()

func allowed() -> bool:
    return not world.rider.walking and world.career.data.model != 5 and car.motor.running and not car.parked and not car.freeze

func toggle() -> void:
    if remaining > 0:
        cancel()
        return
    if not allowed() or car.linear_velocity.length() > 1 or car.parking_brake or car.transmission.automatic and car.transmission.selector=="P":
        world.tell("Зогсоод хөдөлгүүрээ асааж, гар тоормосоо суллана уу" if world.language=="mn" else "Stop, start engine and release parking brake")
        return
    origin = car.global_position
    anchor = origin + car.global_basis.z * 10
    anchor.y = world.terrain.terrain_height(anchor.x,anchor.z)+0.1
    model = world.career.data.model
    remaining = 6

func update_bog(dt:float, soft:bool, spinning:bool, assisted:bool) -> void:
    var rate := (0.08 if assisted else 0.29) if soft and spinning else -0.45
    bog = clampf(bog+dt*rate,0,1)

func _physics_process(dt:float) -> void:
    var state = world.household.s
    var speed:float = car.linear_velocity.length()
    car.sinkage=0.0 if remaining>0 else (1.0 if state.stuck else bog)
    var soil:float=maxf(car.softness.z,car.softness.w)
    if car.drive_mode!=0: soil=maxf(soil,maxf(car.softness.x,car.softness.y))
    var soft:=soil>.25
    if remaining <= 0:
        var slip:float = car.ground_slip(speed).y
        var spinning:bool = allowed() and not state.stuck and speed<1.5 and car.brake<1 and car.motor.throttle>0.65 and absf(car.engine_force)>500 and (slip>1 or car.wheelspin>.12)
        var digging:=dt*soil if spinning and soft else dt
        if soft and not spinning and speed<.25: digging*=.08
        if spinning and car.drive_mode==1: digging*=.72
        update_bog(digging,soft,spinning,car.drive_mode==2 or car.transmission.locked or car.transmission.pressure<=1.8)
        if bog>=1:
            state.stuck=true
            bog=0
        return
    var span:Vector3 = anchor-car.global_position
    if not allowed() or model!=world.career.data.model or car.parking_brake or (car.transmission.automatic and car.transmission.selector=="P") or span.length()>13 or span.length()<4 or speed>4:
        cancel()
        return
    remaining-=dt
    if remaining<=0:
        cancel()
        return
    var hook:Vector3 = car.to_global(Vector3(0,0.32,2.2))
    cable.global_position = (hook+anchor)*0.5
    cable.look_at(anchor,Vector3.UP)
    cable.scale = Vector3(0.028,0.028,hook.distance_to(anchor))
    cable.show()
    if car.brake>1: return
    var direction := span.normalized()
    var pace:float = car.linear_velocity.dot(direction)
    # Compensate gravity along the cable, without exceeding rated pull.
    var grade:=direction.y*float(ProjectSettings.get_setting("physics/3d/default_gravity"))
    car.apply_central_force(direction*car.mass*clampf((1.8-pace)*5+grade,0,8))
    if (car.global_position-origin).dot(direction)>1.2:
        state.stuck=false
        bog=0
