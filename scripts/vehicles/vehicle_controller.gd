extends VehicleBody3D

const EngineModel = preload(
    "res://scripts/vehicles/manual_engine.gd"
)

const SurfaceProfile = preload("res://scripts/world/surfaces/surface_profile.gd")
var surface_name := "AIR"
var motor = EngineModel.new()
var condition = preload("res://scripts/vehicles/vehicle_condition.gd").new()

signal saving(config: ConfigFile)
signal loaded(config: ConfigFile)
var road_ice:=0.0
var sinkage:=0.0
var softness:=Vector4.ZERO
var wheelspin:=0.

# Per-wheel drawbar force on yielding ground. An open axle is limited by
# its weaker side. The rear locker can redirect unused effort to firm soil.
func axle_pull(demand:float,left:float,right:float,locked:bool) -> Vector2:
    if maxf(left,right)<=0.: return Vector2(demand,demand)
    var load:=mass*9.81*.25
    var scale_:=transmission.grip(4)*weather_grip*tyre_grip
    var soft_limit:=load*.47*scale_*(1.-.62*sinkage)
    var effort:=absf(demand)
    var firm:=maxf(effort,load*1.12)
    var a:=lerpf(firm,soft_limit,left)
    var b:=lerpf(firm,soft_limit,right)
    var equal:=minf(effort,minf(a,b))
    var pull:=Vector2(equal,equal)
    if locked:
        var spare:=2.*(effort-equal)
        if a>b: pull.x+=minf(spare,a-equal)
        else: pull.y+=minf(spare,b-equal)
    return pull*signf(demand)

func distribute_pull() -> void:
    var rear:=axle_pull(engine_force,softness.z,softness.w,transmission.locked)
    # Retain wheel-speed coupling on hard surfaces, without adding drive in neutral.
    if transmission.locked and softness.z==0. and softness.w==0.:
        var limit:=minf(absf(engine_force),350.)
        var correction:=clampf((rear_left.get_rpm()-rear_right.get_rpm())*3.,-limit,limit)
        rear+=Vector2(-correction,correction)
    var front:=Vector2.ZERO
    if drive_mode!=0: front=axle_pull(engine_force,softness.x,softness.y,false)
    front_left.engine_force=front.x
    front_right.engine_force=front.y
    rear_left.engine_force=rear.x
    rear_right.engine_force=rear.y
    var requested:=absf(engine_force)*(2. if drive_mode==0 else 4.)
    var delivered:=absf(rear.x+rear.y+front.x+front.y)
    wheelspin=clampf(1.-delivered/maxf(requested,1.),0.,1.) if requested>1. else 0.

var ice_stress:=0.0
var ice_hole:=Vector2.INF
var ice_timer:=0.0
var ice_support:=false

# Atlas waterways share a shallow collision bed. A fracture stays at the
# contact site when the driver leaves. One active hole per local world.
func ice_step(dt:float,point:Vector2,on_water:bool,speed:float) -> void:
    ice_timer=maxf(0,ice_timer-dt)
    if road_ice<0.45: ice_timer=0
    if ice_timer==0: ice_hole=Vector2.INF
    ice_support=on_water and road_ice>=0.45 and point.distance_squared_to(ice_hole)>16
    if not ice_support:
        ice_stress=0
        return
    var weights:=[1.0,1.32,1.37,0.68,0.71,0.22,1.12]
    var idx:int=condition.trip_model
    var load_factor:float=weights[idx] if idx>=0 and idx<weights.size() else 1.0
    var stress:=load_factor*(1.0+0.55*smoothstep(4,14,speed))-road_ice*1.75
    ice_stress=clampf(ice_stress+dt*stress,0,1)
    if ice_stress>=1:
        ice_hole=point
        ice_timer=45
        ice_support=false
        ice_stress=0

var road_snow := 0.0
var road_wet := 0.0
var water_depth := 0.0
var dry_bank := Vector3.INF
var weather_grip := 1.0
var actions: CanvasLayer
var transmission = preload("res://scripts/realism/drivetrain.gd").new()
var drive_power := 1.0
var tyre_grip := 1.0
var hud_timer := 0.0
var parking_brake := false
var parked := false
var parking_pose := Transform3D.IDENTITY

# Keep the suspension in rigid-body mode. Changing from static back to dynamic
# while the wheels contact the ground can invalidate wheel state.
func park_for_walk(value:bool) -> void:
    if value==parked: return
    parked=value
    if parked:
        parking_pose=global_transform
        engine_force=0
        for axle in [front_left,front_right,rear_left,rear_right]:
            axle.engine_force=0
        brake=100
    else:
        global_transform=parking_pose
    linear_velocity=Vector3.ZERO
    angular_velocity=Vector3.ZERO
    sleeping=value

var rock_contacts:=0
var contact_corner:=-1

func _integrate_forces(state:PhysicsDirectBodyState3D) -> void:
    contact_corner=-1
    var strongest:=0.0
    for i in state.get_contact_count():
        var impulse:=state.get_contact_impulse(i).length_squared()
        if impulse<=strongest: continue
        strongest=impulse
        var local:=state.transform.affine_inverse()*state.get_contact_local_position(i)
        contact_corner=int(local.x<0)+2*int(local.z<0)
    if parked:
        state.transform=parking_pose
        state.linear_velocity=Vector3.ZERO
        state.angular_velocity=Vector3.ZERO
        state.sleeping=true

var high_beam := false
var cold_output:=1.0
var headlights := false
var indicator := 0
var signal_lamps: Array[MeshInstance3D] = []
var road_audio = preload("res://scripts/audio/road_audio.gd").new()
var horn: AudioStreamPlayer3D
var lamps: Array[SpotLight3D] = []
var drive_mode: int = 0

func _ready() -> void:
    max_contacts_reported = 4
    saving.connect(transmission.save)
    loaded.connect(transmission.restore)
    for x in [-0.7, 0.7]:
        var lamp := SpotLight3D.new()
        lamp.position = Vector3(x, 0.55, 2.25)
        lamp.rotation_degrees = Vector3(-6,180,0)
        lamp.light_color=Color("#fff4db")
        lamp.spot_attenuation=0.55
        lamp.light_energy=7.0
        lamp.spot_range = 35.0
        lamp.spot_angle = 35.0
        lamp.shadow_enabled = false
        lamp.visible = false
        add_child(lamp)
        lamps.append(lamp)
    for z in [-2.2, 2.2]:
        for x in [-0.85, 0.85]:
            var marker := MeshInstance3D.new()
            var mesh := BoxMesh.new()
            mesh.size = Vector3(0.16, 0.13, 0.06)
            marker.mesh = mesh
            var mat := StandardMaterial3D.new()
            mat.albedo_color = Color.ORANGE
            mat.emission_enabled = true
            mat.emission = Color.ORANGE
            marker.material_override = mat
            marker.position = Vector3(x, 0.65, z)
            marker.hide()
            add_child(marker)
            signal_lamps.append(marker)
    horn = AudioStreamPlayer3D.new()
    add_child(road_audio)
    horn.stream=preload("res://assets/road/horn.ogg")
    horn.volume_db=-9
    add_child(horn)
    var layer := CanvasLayer.new()
    layer.layer = 12
    actions = layer
    add_child(layer)
    var bar := HBoxContainer.new()
    layer.add_child(bar)
    bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
    bar.offset_left = -140
    bar.offset_right = 140
    for title in ["START", "PARK", "LIGHT", "HORN", "SIGNAL", "SERVICE", "SAVE", "LOAD"]:
        var button := Button.new()
        button.text = title
        bar.add_child(button)
        button.pressed.connect(vehicle_action.bind(title))

func vehicle_action(action: String) -> void:
    match action:
        "START":
            if motor.running:
                motor.stop_engine()
            elif transmission.automatic and transmission.selector not in ["P","N"]:
                return
            elif condition.can_run():
                var world = get_parent()
                if world and "household" in world and world.household and not world.household.can_ignite(): return
                if motor.start_engine() and world and "household" in world and world.household:
                    var state=world.household.s
                    state.auto_power=maxf(0.,state.auto_power-(3. if world.life.season()==3 else 1.5))
        "PARK":
            if transmission.automatic:
                transmission.select_range(self,"P")
            else:
                parking_brake = not parking_brake
        "LIGHT":
            high_beam=false
            headlights = not headlights
            for lamp in lamps:
                lamp.visible = headlights
                lamp.spot_range=35
                lamp.spot_angle=35
                lamp.light_energy=7.0
                lamp.rotation_degrees.x=-6.0
        "HIGH":
            high_beam=not high_beam
            headlights=true
            for lamp in lamps:
                lamp.visible=true
                lamp.spot_range=82 if high_beam else 35
                lamp.spot_angle=21 if high_beam else 35
                lamp.light_energy=15.0 if high_beam else 7.0
                lamp.rotation_degrees.x=-2.5 if high_beam else -6.0
        "HORN":
            horn.play()
        "SIGNAL":
            indicator = (indicator + 1) % 4
        "SERVICE":
            if profile_path=="user://nomad_career.cfg":
                get_parent().choose("Repair")
                return
            if linear_velocity.length() < 0.5 and not motor.running:
                condition.refuel(condition.CAPACITY)
                condition.repair()
        "SAVE":
            save_vehicle()
        "LOAD":
            load_vehicle()

var profile_path:="user://vehicle_save.cfg"
var allow_save:=true
var allow_load:=true

func save_vehicle(path := "") -> void:
    if not allow_save: return
    if path=="": path=profile_path
    var config := ConfigFile.new()
    config.set_value("vehicle", "fuel", condition.fuel)
    config.set_value("vehicle", "health", condition.health)
    config.set_value("vehicle", "temperature", condition.temperature)
    config.set_value("vehicle", "parking", parking_brake)
    config.set_value("vehicle","oil",condition.oil_by_model.duplicate())
    config.set_value("vehicle","hot",condition.overheated)
    saving.emit(config)
    if config.save(path) != OK:
        push_warning("Vehicle save failed")

func load_vehicle(path := "") -> void:
    if not allow_load: return
    if path=="": path=profile_path
    if linear_velocity.length() > 0.5 or motor.running:
        return
    var config := ConfigFile.new()
    if config.load(path) != OK:
        return
    if profile_path.begins_with("user://nomad_") and path==profile_path:
        var expected:=profile_path.get_file().get_basename().trim_prefix("nomad_")
        if config.get_value("journey","mode","")!=expected: return
    condition.fuel = clampf(float(config.get_value("vehicle", "fuel", condition.CAPACITY)), 0.0, condition.CAPACITY)
    condition.health = clampf(float(config.get_value("vehicle", "health", 100.0)), 0.0, 100.0)
    condition.temperature = clampf(float(config.get_value("vehicle", "temperature", 20.0)), 0.0, 150.0)
    parking_brake = bool(config.get_value("vehicle", "parking", false))

    condition.restore_service(config)
    loaded.emit(config)
    if transmission.automatic: transmission.switch(self,true)
    mobile_controls.layout_controls()

var drive_modes := ["2H", "4H", "4L"]
var low_range_ratio: float = 1.94

@onready var front_left: VehicleWheel3D = $FrontLeft
@onready var front_right: VehicleWheel3D = $FrontRight
var clutch_input: float = 1.0
var keyboard_clutch: float = 1.0

@onready var mobile_controls = $MobileControls

@onready var rear_left: VehicleWheel3D = $RearLeft
@onready var rear_right: VehicleWheel3D = $RearRight
@onready var hud: Label = $HUD/Stats

func _physics_process(delta: float) -> void:
    # Never accumulate torque or tire forces on a temporarily static chassis.
    if freeze or parked: return
    if mobile_controls.blocked or get_viewport().gui_get_focus_owner() is LineEdit:
        engine_force = 0.0
        wheelspin=0.
        # Explicit wheel forces can outlive the chassis force assignment.
        for wheel in [front_left, front_right, rear_left, rear_right]:
            wheel.engine_force = 0.0
        motor.throttle = 0.0
        motor.wheel_torque = 0.0
        brake = 100.0 if parking_brake else 45.0
        return
    var gas := 1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0
    var braking := Input.is_physical_key_pressed(KEY_S)
    var clutch_pressed := Input.is_physical_key_pressed(KEY_SHIFT)

    keyboard_clutch = move_toward(
        keyboard_clutch,
        1.0 if clutch_pressed else 0.0,
        delta * (4.0 if clutch_pressed else float(Settings.values["clutch_speed"]) / 100.0)
    )

    gas = maxf(gas, mobile_controls.gas)
    clutch_input = maxf(
        keyboard_clutch, mobile_controls.clutch
    )

    var before_damage:float=transmission.damage
    transmission.tick(self,delta,gas)
    if transmission.damage>before_damage:
        condition.health=maxf(0,condition.health-(transmission.damage-before_damage)*0.65)
    motor.throttle = gas
    motor.clutch = clutch_input

    var wheel_rpm := (
        rear_left.get_rpm() + rear_right.get_rpm()
    ) * 0.5

    var range_ratio := 1.0

    if drive_mode == 2:
        range_ratio = low_range_ratio

    if drive_mode != 0:
        wheel_rpm = (
            wheel_rpm * 2.0
            + front_left.get_rpm()
            + front_right.get_rpm()
        ) / 4.0

    var forward_speed := linear_velocity.dot(
        global_transform.basis.z.normalized()
    )

    motor.try_bump_start(
        wheel_rpm * range_ratio,
        forward_speed
    )

    motor.update_engine(
        delta, wheel_rpm * range_ratio
    )

    update_surface_physics(delta)
    condition.tick_ford(delta,water_depth,linear_velocity.length(),motor.running)
    condition.tick(delta, motor.running, gas, motor.rpm, linear_velocity.length() * 3.6)
    if not condition.can_run():
        motor.stop_engine()
        motor.wheel_torque = 0.0
    var driven_wheels := 2.0 if drive_mode == 0 else 4.0

    engine_force = (
        motor.wheel_torque * cold_output * range_ratio * condition.power_factor() * drive_power * (1.0-0.72*smoothstep(0.35,1.0,water_depth)) * (1.0 - transmission.damage * 0.004)
        / 0.38 / driven_wheels
    )

    # Low-speed climbing reduction. Fade out on level ground and at road speed.
    var uphill := global_basis.z.y * signf(engine_force)
    if uphill > 0.0 and abs(motor.gear) <= 2:
        var grade := smoothstep(0.025, 0.34, uphill)
        var crawl := 1.0 - smoothstep(3.0, 9.0, absf(forward_speed))
        var gain := 0.55 if abs(motor.gear) == 2 else 1.95
        engine_force *= 1.0 + grade * crawl * gain / range_ratio

    var brake_release:=false
    var aids=Settings.values
    var longitudinal:=absf(linear_velocity.dot(global_basis.z))
    if aids.tcs or aids.abs_enabled:
        var slip:=ground_slip(longitudinal)
        if aids.tcs: engine_force*=1.0-0.68*smoothstep(1.5,6.0,slip.y)
        if aids.abs_enabled and longitudinal>3.0 and slip.x< -longitudinal*0.24:
            brake_release=true
    if aids.esp and longitudinal>4.0 and (rear_left.is_in_contact() or rear_right.is_in_contact()):
        var lateral:=linear_velocity.dot(global_basis.x)
        apply_central_force(-global_basis.x*mass*clampf(lateral*1.7,-3.2,3.2))
    distribute_pull()
    brake = maxf(
        45.0 if braking else 0.0,
        mobile_controls.braking * 45.0
    )

    if brake_release: brake*=0.32
    brake += motor.engine_brake
    # Stronger overrun in low range, only when the driveline is coupled.
    if drive_mode==2 and forward_speed*global_basis.z.y<0:
        brake += motor.engine_brake*(low_range_ratio-1.0)
    if transmission.automatic and transmission.selector=="B" and gas<0.05 and motor.running:
        brake += minf(8.0,linear_velocity.length()*1.5)

    # Resistance from a stopped engine in gear.
    if not motor.running and motor.gear != 0:
        var engagement := 1.0 - smoothstep(
            0.15, 0.70, clutch_input
        )

        var gear_ratio: float = motor.GEAR_RATIOS[motor.gear]

        brake += (
            12.0
            * absf(gear_ratio)
            * range_ratio
            * engagement
        )

    if parking_brake or mobile_controls.hand_held() or Input.is_physical_key_pressed(KEY_SPACE):
        brake = 100.0

    var steer_input := 0.0

    if Input.is_physical_key_pressed(KEY_A):
        steer_input += 1.0

    if Input.is_physical_key_pressed(KEY_D):
        steer_input -= 1.0

    steer_input = clampf(
        steer_input + mobile_controls.steering_input,
        -1.0, 1.0
    )

    var speed_kmh := linear_velocity.length() * 3.6

    var speed_factor := clampf(
        speed_kmh / 100.0, 0.0, 1.0
    )

    var max_steering := lerpf(
        0.45, 0.165, speed_factor if aids.speed_steer else 0.0
    )

    var sensitivity := float(
        Settings.values["steering_sensitivity"]
    ) / 100.0

    var target_steering := clampf(
        steer_input * max_steering * sensitivity,
        -max_steering,
        max_steering
    )

    var steering_rate:float=transmission.rack_response()

    if absf(steer_input) < 0.05:
        steering_rate *= 1.6

    steering = move_toward(
        steering,
        target_steering,
        delta * steering_rate
    )

    for i in range(signal_lamps.size()):
        signal_lamps[i].visible = (indicator == 3 or indicator == i % 2 + 1) and Time.get_ticks_msec() % 1000 < 500
    if aids.anti_roll: apply_anti_roll()
    hud_timer -= delta
    if hud_timer <= 0.0:
        hud_timer = 0.1
        update_hud()

func _unhandled_key_input(event: InputEvent) -> void:
    if get_viewport().gui_get_focus_owner() is LineEdit: return
    if not event.pressed or event.echo:
        return

    if transmission.automatic:
        var choices := {KEY_P:"P",KEY_R:"R",KEY_N:"N",KEY_1:"L-1",KEY_2:"L-2",KEY_3:"D",KEY_4:"D"}
        if choices.has(event.physical_keycode):
            transmission.select_range(self,choices[event.physical_keycode])
            return
    match event.physical_keycode:
        KEY_1:
            motor.shift_gear(1)
        KEY_2:
            motor.shift_gear(2)
        KEY_3:
            motor.shift_gear(3)
        KEY_4:
            motor.shift_gear(4)
        KEY_N:
            motor.shift_gear(0)
        KEY_R:
            motor.shift_gear(-1)
        KEY_F:
            change_drive_mode()
        KEY_I: vehicle_action("START")
        KEY_P: vehicle_action("PARK")
        KEY_L: vehicle_action("LIGHT")
        KEY_H: vehicle_action("HORN")
        KEY_B: vehicle_action("SIGNAL")
        KEY_J: vehicle_action("SERVICE")
        KEY_F5: vehicle_action("SAVE")
        KEY_F9: vehicle_action("LOAD")

func ground_slip(speed:float) -> Vector2:
    var limits:=Vector2.ZERO
    for wheel:VehicleWheel3D in [front_left,front_right,rear_left,rear_right]:
        if not wheel.is_in_contact(): continue
        var slip:=absf(wheel.get_rpm())*(TAU/60.0)*wheel.wheel_radius-speed
        limits.x=minf(limits.x,slip)
        if wheel.use_as_traction: limits.y=maxf(limits.y,slip)
    return limits

func change_drive_mode() -> void:
    set_drive_mode((drive_mode+1)%3)

func set_drive_mode(index:int) -> void:
    if index<0 or index>=drive_modes.size(): return
    if linear_velocity.length() > 0.5:
        return

    if motor.gear != 0:
        return

    drive_mode = index

    front_left.use_as_traction = drive_mode != 0
    front_right.use_as_traction = drive_mode != 0

    print("Drive mode: ", drive_modes[drive_mode])

func update_hud() -> void:
    var gear_text := str(motor.gear)

    if motor.gear == 0:
        gear_text = "N"
    elif motor.gear == -1:
        gear_text = "R"

    gear_text += " AT" if transmission.automatic else " MT"
    if transmission.locked: gear_text += " • LOCK"
    if Settings.values.language == "mn":
        hud.text = "NOMAD LIFE SIMULATOR\nХурд %.1f км/ц\nЭргэлт %.0f\nАраа %s\nХөтлөгч %s\nАвцуулах %.0f%%\nМотор %s\n%s%s\n%.1f л • %.0f°C • %.0f%%" % [
            linear_velocity.length()*3.6,motor.rpm,gear_text,drive_modes[drive_mode],clutch_input*100.0,
            "Асаалттай" if motor.running else "Унтарсан",tr(surface_name)," • P" if parking_brake else "",
            condition.fuel,condition.temperature,condition.health]
        return
    hud.text = (
        "NOMAD LIFE SIMULATOR\n"
        + "Speed: %.1f km/h\n" % (linear_velocity.length() * 3.6)
        + "RPM: %.0f\n" % motor.rpm
        + "Gear: " + gear_text + "\n"
        + "Drive: " + drive_modes[drive_mode] + "\n"
        + "Clutch: %.0f%%\n" % (clutch_input * 100.0)
        + "Engine: " + ("ON" if motor.running else "OFF")
        + "\nSurface: " + surface_name + (" | PARK" if parking_brake else "")
        + "\nFuel: %.1f L | Temp: %.0f C | Health: %.0f%%" % [condition.fuel, condition.temperature, condition.health]
    )


func apply_anti_roll() -> void:
    var grounded := (
        (front_left.is_in_contact()
        and front_right.is_in_contact())
        or
        (rear_left.is_in_contact()
        and rear_right.is_in_contact())
    )

    if not grounded:
        return

    var up := global_transform.basis.y.normalized()
    var forward := global_transform.basis.z.normalized()

    if up.dot(Vector3.UP) < 0.65:
        return

    var correction := up.cross(Vector3.UP).dot(forward)
    var roll_speed := angular_velocity.dot(forward)

    var torque := (
        correction * 2800.0
        - roll_speed * 1400.0
    )

    torque = clampf(torque, -2500.0, 2500.0)

    apply_torque(forward * torque)


func ice_factor(kind:int) -> float:
    return 1.0-road_ice*(0.84 if kind==0 else 0.44)

func update_surface_physics(dt:=0.0) -> void:
    water_depth = 0.0
    rock_contacts=0
    softness=Vector4.ZERO
    var terrain := get_parent().get_node_or_null("World/Terrain")
    if not terrain and get_tree().current_scene:
        terrain = get_tree().current_scene.get_node_or_null("World/Terrain")
    if terrain == null or not terrain.has_method("surface_at"):
        return
    var wheels: Array[VehicleWheel3D] = [front_left, front_right, rear_left, rear_right]
    var resistance := 0.0
    var grounded := 0
    var counts := [0, 0, 0, 0, 0]
    var atlas_contact:=Vector2.INF
    for index in wheels.size():
        var wheel:=wheels[index]
        if not wheel.is_in_contact():
            continue
        var point := wheel.get_contact_point()
        var kind: int = terrain.surface_at(point.x, point.z)
        var depth := SurfaceProfile.water_depth(point)
        water_depth = maxf(water_depth,depth)
        var atlas_water:=depth>0 and SurfaceProfile.Geo.playable(point.x,point.z)==255
        if atlas_water:
            var wheel_xz:=Vector2(point.x,point.z)
            if not atlas_contact.is_finite() or wheel_xz.distance_squared_to(ice_hole)<atlas_contact.distance_squared_to(ice_hole):
                atlas_contact=wheel_xz
        var frozen:=atlas_water and road_ice>=0.45 and Vector2(point.x,point.z).distance_squared_to(ice_hole)>16
        var submerged := 0.0 if frozen else clampf(depth,0,1)
        var soft := road_wet if kind in [1,4] else 0.0
        if not frozen and depth<.025:
            if kind==4: softness[index]=1.
            elif kind in [1,2,3] and road_snow>.65: softness[index]=road_snow
            elif kind==0 and road_wet>.25 and road_ice<.3 and terrain.has_method("rut_water"):
                softness[index]=.56*road_wet*terrain.rut_water(point.x,point.z)
        resistance+=softness[index]*(.18*sinkage*sinkage+.035*sinkage)
        resistance += 0.04*road_snow + 0.035*soft + submerged*0.12
        wheel.wheel_friction_slip = 10.5 * ice_factor(kind) * (1.0-0.28*road_snow-0.15*soft-0.32*submerged) * SurfaceProfile.GRIP[kind] * weather_grip * tyre_grip * transmission.grip(kind)
        if frozen:
            wheel.wheel_friction_slip=minf(wheel.wheel_friction_slip,1.55)
        if index==transmission.flat and condition.trip_model!=5:
            wheel.wheel_friction_slip*=transmission.tyre_factor(index)
            resistance+=0.31
        resistance += 0.012 if frozen else SurfaceProfile.RESISTANCE[kind]
        if kind==2 and not frozen: rock_contacts|=1<<index
        counts[kind] += 1
        grounded += 1
    if grounded==4 and water_depth<=0.001 and global_basis.y.y>0.85:
        dry_bank=global_position
    ice_step(dt,atlas_contact,atlas_contact.is_finite(),linear_velocity.length())
    if ice_support: water_depth=0
    surface_name = "AIR"
    if grounded == 0:
        return
    var dominant := 0
    for i in range(1, counts.size()):
        if counts[i] > counts[dominant]:
            dominant = i
    surface_name = "ICE" if ice_support else SurfaceProfile.NAMES[dominant]
    var velocity := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
    if velocity.length() > 0.1:
        apply_central_force(-velocity.normalized() * mass * 9.81 * resistance / 4.0 * minf(velocity.length(), 1.0))
