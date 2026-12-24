extends VehicleBody3D

const EngineModel = preload(
    "res://scripts/vehicles/manual_engine.gd"
)

var motor = EngineModel.new()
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
        delta * (4.0 if clutch_pressed else 0.8)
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

    motor.update_engine(delta, wheel_rpm)

    engine_force = motor.wheel_torque / 0.38 / 2.0

    brake = maxf(
        45.0 if braking else 0.0,
        mobile_controls.braking * 45.0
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

    steering = move_toward(
        steering,
        steer_input * 0.45,
        delta * 1.8
    )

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
        KEY_I:
            if motor.running:
                motor.stop_engine()
            else:
                motor.start_engine()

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
        + "Clutch: %.0f%%\n" % (clutch_input * 100.0)
        + "Engine: " + ("ON" if motor.running else "OFF")
    )
