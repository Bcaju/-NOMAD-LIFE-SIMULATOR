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

const TORQUE_CURVE := [
    Vector2(450, 35),
    Vector2(800, 85),
    Vector2(1200, 115),
    Vector2(1600, 145),
    Vector2(2000, 165),
    Vector2(2400, 170),
    Vector2(2800, 163),
    Vector2(3200, 145),
    Vector2(3600, 120),
    Vector2(4000, 90),
    Vector2(4500, 0)
]

var rpm: float = 800.0
var gear: int = 0
var throttle: float = 0.0
var clutch: float = 1.0
var running: bool = true
var wheel_torque: float = 0.0
var engine_brake: float = 0.0
var clutch_engagement: float = 0.0
var limiter_active: bool = false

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
    engine_brake = 0.0
    limiter_active = false

func shift_gear(target: int) -> bool:
    if not GEAR_RATIOS.has(target):
        return false

    if target != 0 and clutch < 0.85:
        return false

    gear = target
    return true

func get_engine_torque(value: float) -> float:
    if value <= TORQUE_CURVE[0].x:
        return TORQUE_CURVE[0].y

    for i in range(TORQUE_CURVE.size() - 1):
        var a: Vector2 = TORQUE_CURVE[i]
        var b: Vector2 = TORQUE_CURVE[i + 1]

        if value <= b.x:
            return lerpf(
                a.y,
                b.y,
                inverse_lerp(a.x, b.x, value)
            )

    return 0.0

func update_engine(
    delta: float,
    wheel_rpm: float
) -> void:

    throttle = clampf(throttle, 0.0, 1.0)
    clutch = clampf(clutch, 0.0, 1.0)

    engine_brake = 0.0

    if not running:
        wheel_torque = 0.0
        return

    var ratio: float = GEAR_RATIOS[gear]

    clutch_engagement = 1.0 - smoothstep(
        0.15, 0.70, clutch
    )

    if gear == 0:
        clutch_engagement = 0.0

    var free_rpm := lerpf(
        IDLE_RPM, MAX_RPM, throttle
    )

    var coupled_rpm := absf(
        wheel_rpm * ratio * FINAL_DRIVE
    )

    var target_rpm := lerpf(
        free_rpm,
        coupled_rpm,
        clutch_engagement
    )

    rpm = move_toward(
        rpm,
        clampf(target_rpm, 0.0, MAX_RPM),
        2500.0 * delta
    )

    if rpm < STALL_RPM:
        stop_engine()
        return

    limiter_active = rpm >= MAX_RPM - 50.0

    var effective_throttle := throttle

    if limiter_active:
        effective_throttle = 0.0

    wheel_torque = (
        get_engine_torque(rpm)
        * effective_throttle
        * ratio
        * FINAL_DRIVE
        * clutch_engagement
        * 0.85
    )

    if gear != 0 and throttle < 0.1:
        engine_brake = (
            clampf(
                (rpm - IDLE_RPM) / 3000.0,
                0.0, 1.0
            )
            * absf(ratio)
            * clutch_engagement
            * 3.0
            * (1.0 - throttle / 0.1)
        )


func try_bump_start(
    wheel_rpm: float,
    forward_speed: float
) -> bool:

    if running or gear == 0:
        return false

    if clutch > 0.45:
        return false

    if gear > 0 and forward_speed < 1.0:
        return false

    if gear < 0 and forward_speed > -1.0:
        return false

    var ratio: float = GEAR_RATIOS[gear]

    var cranking_rpm := absf(
        wheel_rpm * ratio * FINAL_DRIVE
    )

    if cranking_rpm < 650.0:
        return false

    if cranking_rpm > MAX_RPM:
        return false

    running = true
    rpm = maxf(IDLE_RPM, cranking_rpm)

    print("BUMP START SUCCESS")

    return true
