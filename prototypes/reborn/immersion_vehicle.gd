extends "res://pro_vehicle.gd"
const EngineAudio=preload("res://engine_audio.gd")
var engine_running:=true
var engine_audio: Node3D
var occupied:=true
var mobile_controls:=Vector3.ZERO

func setup(owner_world: Node3D) -> void:
    super.setup(owner_world)
    engine_audio=EngineAudio.new()
    engine_audio.name="RPMEngineSFX"
    engine_audio.position=Vector3(0,0.2,-1.35)
    add_child(engine_audio)
    engine_audio.build()

func controls() -> Vector3:
    if not engine_running or not occupied or not model.panels_closed():
        return Vector3(0,0,1)
    if not control_enabled:
        return Vector3(0,0,1)
    if override_controls:
        return test_controls
    var c:=super.controls()
    return Vector3(clampf(c.x+mobile_controls.x,-1,1),clampf(c.y+mobile_controls.y,-1,1),maxf(c.z,mobile_controls.z))

func _physics_process(dt: float) -> void:
    super._physics_process(dt)
    model.animate_panels(dt)
    var command:=controls()
    var cabin: bool=occupied and world.camera_mode==2
    engine_audio.update_engine(dt,powertrain.rpm,command.x,engine_running,cabin)
    if not engine_running:
        model.update_pose(local_wheel,wheel_roll,steer_angle,0.0,speed_kph(),"P",lights_on,true)

func toggle_engine() -> bool:
    if not occupied or speed_kph()>1.3:
        return false
    engine_running=not engine_running
    if not engine_running:
        powertrain.reset()
    return true
