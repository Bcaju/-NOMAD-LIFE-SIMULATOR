extends "res://pro_vehicle.gd"
const FleetVisual=preload("res://fleet_visual.gd")
const EngineAudio=preload("res://engine_audio.gd")
var engine_running:=true
var vehicle_kind: String="trail"
var base_mass:=1540.0
var impact_cooldown:=0.0
var prior_speed:=0.0
var wear_elapsed:=0.0
var engine_audio: Node3D
var occupied:=true
var mobile_controls:=Vector3.ZERO
# -1 left, 0 off, 1 right, 2 all four hazard lamps.
var signal_mode:=0
var signal_phase:=0.0
var signal_lit:=false
var horn_player: AudioStreamPlayer3D
var horn_count:=0

func setup(owner_world: Node3D) -> void:
    super.setup(owner_world)
    improved_suspension=true
    model.add_field_trim("trail")
    model.add_visual_fidelity("trail")
    engine_audio=EngineAudio.new()
    engine_audio.name="RPMEngineSFX"
    engine_audio.position=Vector3(0,0.2,-1.35)
    add_child(engine_audio)
    engine_audio.build()
    horn_player=AudioStreamPlayer3D.new()
    horn_player.name="HornSFX"
    horn_player.position=Vector3(0,0.2,-1.8)
    horn_player.unit_size=7.0
    horn_player.max_distance=60
    horn_player.volume_db=-12.0
    horn_player.stream=make_horn()
    add_child(horn_player)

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
    if world.economy!=null:
        var e: RefCounted=world.economy
        model.fuel_display.text="FUEL %.1f L"%(e.fuel_ml/1000.0)
        # Real extra cargo and fuel mass, based on roughly 0.84 kg/L diesel.
        mass=base_mass+0.84*(e.fuel_ml/1000.0+e.cans20*20+e.cans40*40)+2.0*(e.cans20+e.cans40)
        torque_factor=lerpf(0.45,1.0,float(e.fleet_condition[e.active_model])/100.0)
        impact_cooldown=maxf(0.0,impact_cooldown-dt)
        var v: float=speed_kph()
        if impact_cooldown==0 and last_impact and prior_speed-v>9.0:
            e.use_condition(clampi(roundi((prior_speed-v)*0.7),1,20))
            impact_cooldown=1.0
        prior_speed=v
        if v>10.0:
            wear_elapsed+=dt
            if wear_elapsed>=60.0:
                wear_elapsed=0
                e.use_condition(1)
    model.animate_panels(dt)
    model.update_field_finish(dt,speed_kph(),str(surface.get("label","")),world.ground_wetness,world.snow_cover)
    signal_phase=fposmod(signal_phase+dt,0.85)
    signal_lit=signal_mode!=0 and signal_phase<0.43
    model.update_indicators(signal_lit and signal_mode in [-1,2],signal_lit and signal_mode in [1,2])
    var command:=controls()
    var cabin: bool=occupied and world.camera_mode==2
    engine_audio.update_engine(dt,powertrain.rpm,command.x,engine_running,cabin)
    if not engine_running:
        model.update_pose(local_wheel,wheel_roll,steer_angle,0.0,speed_kph(),"P",lights_on,true)
        for i in range(2): model.wheels[i].rotation.y=wheel_steer[i]

func toggle_engine() -> bool:
    if not occupied or speed_kph()>1.3:
        return false
    if not engine_running and world.economy!=null and world.economy.fuel_ml<=0:
        return false
    engine_running=not engine_running
    if not engine_running:
        powertrain.reset()
    return true

func toggle_signal(mode: int) -> void:
    if not occupied: return
    signal_mode=0 if signal_mode==mode else mode
    signal_phase=0.0

func horn() -> void:
    if not occupied: return
    horn_player.stop()
    horn_player.play()
    horn_count+=1

# Short, original non-musical dual-frequency vehicle horn effect.
static func make_horn() -> AudioStreamWAV:
    const RATE:=24000
    const N:=10080
    var data:=PackedByteArray()
    data.resize(N*2)
    for i in range(N):
        var t:=float(i)/RATE
        var env:=minf(1.0,minf(t/0.018,(0.42-t)/0.065))
        var wave: float=sin(TAU*370*t)*0.45+sin(TAU*465*t)*0.36+sin(TAU*740*t)*0.10
        data.encode_s16(2*i,roundi(clampf(wave*env*0.82,-1,1)*32767))
    var sample:=AudioStreamWAV.new()
    sample.format=AudioStreamWAV.FORMAT_16_BITS
    sample.mix_rate=RATE
    sample.data=data
    return sample

func configure_model(key: String) -> void:
    if key==vehicle_kind: return
    var old:=model
    var p:=global_position
    var yaw:=heading
    vehicle_kind=key
    var hatch:=key=="steppe"
    var heavy:=key=="khangai"
    base_mass=2070.0 if heavy else (1320.0 if hatch else 1540.0)
    wheel_radius=0.45 if heavy else (0.33 if hatch else RADIUS)
    suspension_rest=0.62 if heavy else (0.42 if hatch else REST)
    suspension_min=0.21 if heavy else (0.16 if hatch else MIN_LENGTH)
    spring_rate=33000.0 if heavy else (24000.0 if hatch else SPRING)
    damping_rate=4400.0 if heavy else (3100.0 if hatch else DAMPER)
    load_max=15500.0 if heavy else 12500.0
    spawn_height=1.06 if heavy else (0.74 if hatch else 1.04)
    drive_front_only=hatch
    grip_factor=0.90 if hatch else 1.0
    low_range=false
    center_of_mass=Vector3(0,-0.12 if hatch else -0.02,0.05)
    var track:=0.98 if heavy else (0.85 if hatch else 0.91)
    var axle:=1.51 if heavy else (1.40 if hatch else 1.35)
    mounts.assign([Vector3(-track,-0.10,-axle),Vector3(track,-0.10,-axle),Vector3(-track,-0.10,axle),Vector3(track,-0.10,axle)])
    body_width=0.93 if heavy else (0.79 if hatch else 0.85)
    body_length=2.29 if heavy else (2.13 if hatch else 2.05)
    body_top=1.22 if heavy else (0.87 if hatch else 1.12)
    body_bottom=-0.46 if not hatch else -0.49
    mass=base_mass
    powertrain.wheel_radius=wheel_radius
    powertrain.compact_mode=hatch
    rebuild_hull()
    if key=="trail":
        model=Visual.new()
    else:
        model=FleetVisual.new()
        model.vehicle_kind=key
    add_child(model)
    model.build()
    model.add_field_trim(key)
    model.add_visual_fidelity(key)
    antiroll_stiffness=2900.0 if heavy else (1800.0 if hatch else 2200.0)
    if is_instance_valid(world.activities):
        world.activities.cargo.reparent(model.shell,false)
    if is_instance_valid(world.camp):
        world.camp.cargo_cans.reparent(model.shell,false)
    remove_child(old)
    old.queue_free()
    place_at(p.x,p.z,yaw)
    prior_speed=0.0
    wear_elapsed=0.0
