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

    check(motor.running, "Engine running")
    check(motor.gear == 0, "Neutral gear")

    motor.clutch = 0.0
    check(
        not motor.shift_gear(1),
        "Shift blocked without clutch"
    )

    motor.clutch = 1.0
    check(
        motor.shift_gear(1),
        "First gear engaged"
    )

    motor.throttle = 0.5
    motor.update_engine(0.1, 0.0)

    check(
        motor.wheel_torque == 0.0,
        "Clutch disconnects torque"
    )

    motor.clutch = 0.0
    motor.throttle = 0.0

    for i in range(120):
        motor.update_engine(1.0 / 60.0, 0.0)

    check(
        not motor.running,
        "Engine stalls at standstill"
    )

    check(
        not motor.start_engine(),
        "Unsafe ignition blocked"
    )

    motor.clutch = 1.0

    check(
        motor.start_engine(),
        "Engine restarts with clutch"
    )

    print("Failures: ", failures)
    quit(0 if failures == 0 else 1)
