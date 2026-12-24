extends SceneTree

const EngineModel = preload(
    "res://scripts/vehicles/manual_engine.gd"
)

var failures := 0

func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    var motor = EngineModel.new()

    check(
        is_equal_approx(
            motor.get_engine_torque(2400), 170.0
        ),
        "Peak torque"
    )

    check(
        motor.get_engine_torque(1200)
        < motor.get_engine_torque(2400),
        "RPM torque curve"
    )

    motor.clutch = 1.0
    motor.throttle = 1.0

    for i in range(300):
        motor.update_engine(1.0 / 60.0, 0.0)

    check(
        motor.rpm <= 4500.0,
        "RPM limit"
    )

    check(
        motor.limiter_active,
        "Rev limiter active"
    )

    motor.rpm = 2400.0
    motor.shift_gear(2)
    motor.clutch = 0.0
    motor.throttle = 0.0
    motor.update_engine(0.016, 200.0)

    check(
        motor.engine_brake > 0.0,
        "Engine braking"
    )

    motor.clutch = 1.0
    motor.update_engine(0.016, 200.0)

    check(
        is_zero_approx(motor.engine_brake),
        "Clutch disconnects engine braking"
    )

    motor.shift_gear(0)
    motor.clutch = 0.0
    motor.update_engine(0.016, 200.0)

    check(
        is_zero_approx(motor.engine_brake),
        "Neutral free rolling"
    )

    motor.clutch = 1.0
    motor.shift_gear(-1)
    motor.clutch = 0.0
    motor.throttle = 0.5
    motor.update_engine(0.016, -100.0)

    check(
        motor.wheel_torque < 0.0,
        "Reverse torque"
    )

    print("Failures: ", failures)
    quit(0 if failures == 0 else 1)
