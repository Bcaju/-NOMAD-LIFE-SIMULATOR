extends RefCounted
class_name ManualEngine

const IDLE_RPM := 800.0
const MAX_RPM := 4500.0
const STALL_RPM := 450.0

const FINAL_DRIVE := 4.625
const MAX_TORQUE := 170.0

const GEAR_RATIOS := {
    -1: -4.12,
    0: 0.0,
    1: 4.12,
    2: 2.64,
    3: 1.58,
    4: 1.0
}

var rpm: float = 800.0
var gear: int = 0
var throttle: float = 0.0
var clutch: float = 1.0
var running: bool = true
var wheel_torque: float = 0.0

func start_engine() -> bool:
    if gear != 0 and clutch < 0.9:
        return false

    running = true
    rpm = IDLE_RPM
    return true

func stop_engine() -> void:
    running = false
    rpm = 0.0
    wheel_torque = 0.0

func shift_gear(target: int) -> bool:
    if not GEAR_RATIOS.has(target):
        return false

    if target != 0 and clutch < 0.85:
        return false

    gear = target
    return true

func update_engine(
    delta: float,
    wheel_rpm: float
) -> void:

    throttle = clampf(throttle, 0.0, 1.0)
    clutch = clampf(clutch, 0.0, 1.0)

    if not running:
        wheel_torque = 0.0
        return

    var ratio: float = GEAR_RATIOS[gear]
    var engagement := 1.0 - smoothstep(
        0.15, 0.65, clutch
    )

    if gear == 0:
        engagement = 0.0

    var free_rpm := lerpf(
        IDLE_RPM, MAX_RPM, throttle
    )

    var coupled_rpm := absf(
        wheel_rpm * ratio * FINAL_DRIVE
    )

    var target_rpm := lerpf(
        free_rpm, coupled_rpm, engagement
    )

    rpm = move_toward(
        rpm, target_rpm, 2500.0 * delta
    )

    if rpm < STALL_RPM:
        stop_engine()
        return

    var torque_factor := clampf(
        1.0 - absf(rpm - 2400.0) / 3500.0,
        0.2,
        1.0
    )

    wheel_torque = (
        MAX_TORQUE
        * torque_factor
        * throttle
        * ratio
        * FINAL_DRIVE
        * engagement
        * 0.85
    )
