extends VehicleBody3D

const EngineModel = preload(
    "res://scripts/vehicles/manual_engine.gd"
)

const SurfaceProfile = preload("res://scripts/world/surfaces/surface_profile.gd")
var surface_name := "AIR"
var motor = EngineModel.new()
var condition = preload("res://scripts/vehicles/vehicle_condition.gd").new()

var drive_mode: int = 0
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

    condition.tick(delta, motor.running, gas, motor.rpm, linear_velocity.length() * 3.6)
    if not condition.can_run():
        motor.stop_engine()
        motor.wheel_torque = 0.0
    var driven_wheels := 2.0 if drive_mode == 0 else 4.0

    engine_force = (
        motor.wheel_torque * range_ratio
        / 0.38 / driven_wheels
    )

    brake = maxf(
        45.0 if braking else 0.0,
        mobile_controls.braking * 45.0
    )

    brake += motor.engine_brake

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

    if Input.is_physical_key_pressed(KEY_SPACE):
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
        0.45, 0.165, speed_factor
    )

    var sensitivity := float(
        Settings.values["steering_sensitivity"]
    ) / 100.0

    var target_steering := clampf(
        steer_input * max_steering * sensitivity,
        -max_steering,
        max_steering
    )

    var steering_rate := 1.0

    if absf(steer_input) < 0.05:
        steering_rate = 1.6

    steering = move_toward(
        steering,
        target_steering,
        delta * steering_rate
    )

    update_surface_physics()
    apply_anti_roll()
    update_hud()

func _unhandled_key_input(event: InputEvent) -> void:
    if not event.pressed or event.echo:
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
        KEY_I:
            if motor.running:
                motor.stop_engine()
            else:
                motor.start_engine()

func change_drive_mode() -> void:
    if linear_velocity.length() > 0.5:
        return

    if motor.gear != 0:
        return

    drive_mode = (drive_mode + 1) % 3

    front_left.use_as_traction = drive_mode != 0
    front_right.use_as_traction = drive_mode != 0

    print("Drive mode: ", drive_modes[drive_mode])

func update_hud() -> void:
    var gear_text := str(motor.gear)

    if motor.gear == 0:
        gear_text = "N"
    elif motor.gear == -1:
        gear_text = "R"

    hud.text = (
        "NOMAD LIFE SIMULATOR\n"
        + "Speed: %.1f km/h\n" % (linear_velocity.length() * 3.6)
        + "RPM: %.0f\n" % motor.rpm
        + "Gear: " + gear_text + "\n"
        + "Drive: " + drive_modes[drive_mode] + "\n"
        + "Clutch: %.0f%%\n" % (clutch_input * 100.0)
        + "Engine: " + ("ON" if motor.running else "OFF")
        + "\nSurface: " + surface_name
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


func update_surface_physics() -> void:
    var scene := get_tree().current_scene
    if scene == null:
        return
    var terrain := scene.get_node_or_null("World/Terrain")
    if terrain == null or not terrain.has_method("surface_at"):
        return
    var wheels: Array[VehicleWheel3D] = [front_left, front_right, rear_left, rear_right]
    var resistance := 0.0
    var grounded := 0
    var counts := [0, 0, 0, 0, 0]
    for wheel in wheels:
        if not wheel.is_in_contact():
            continue
        var point := wheel.get_contact_point()
        var kind: int = terrain.surface_at(point.x, point.z)
        wheel.wheel_friction_slip = 10.5 * SurfaceProfile.GRIP[kind]
        resistance += SurfaceProfile.RESISTANCE[kind]
        counts[kind] += 1
        grounded += 1
    surface_name = "AIR"
    if grounded == 0:
        return
    var dominant := 0
    for i in range(1, counts.size()):
        if counts[i] > counts[dominant]:
            dominant = i
    surface_name = SurfaceProfile.NAMES[dominant]
    var velocity := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
    if velocity.length() > 0.1:
        apply_central_force(-velocity.normalized() * mass * 9.81 * resistance / 4.0 * minf(velocity.length(), 1.0))
