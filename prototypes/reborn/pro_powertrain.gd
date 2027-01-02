extends RefCounted
# Original representative 4x4 powertrain. Gameplay units; no specific real engine dyno data.
const RATIOS := [3.58,2.12,1.42,1.0,0.76]
const FINAL_DRIVE := 4.10
const LOW_MULTIPLIER := 2.12
const REVERSE_RATIO := 3.36
const IDLE := 780.0
const REDLINE := 4600.0
const WHEEL_RADIUS := 0.43
var gear := 1
var wheel_radius:=WHEEL_RADIUS
var compact_mode:=false
var direction := 1
var rpm := IDLE
var shift_time := 0.0
var shifts := 0
var engine_torque := 0.0
var wheel_torque := 0.0

func reset() -> void:
    gear=1
    direction=1
    rpm=IDLE
    shift_time=0.0
    shifts=0
    wheel_torque=0.0
    engine_torque=0.0

func total_ratio(low: bool) -> float:
    return (RATIOS[gear-1] if direction>0 else REVERSE_RATIO)*FINAL_DRIVE*(LOW_MULTIPLIER if low else 1.0)

func torque_at(value: float) -> float:
    # Bounded midrange-heavy diesel-like torque curve.
    return (105.0+70.0*exp(-pow((value-2800.0)/1700.0,2.0))) if compact_mode else 162.0+165.0*exp(-pow((value-2250.0)/1370.0,2.0))

func update(dt: float, signed_speed: float, throttle: float, low: bool, depth: float) -> float:
    var demand:=absf(throttle)
    if demand>0.05 and absf(signed_speed)<0.65:
        var requested:=1 if throttle>0.0 else -1
        if requested!=direction:
            direction=requested
            gear=1
            shift_time=0.15
    var ratio:=total_ratio(low)
    var coupled:=absf(signed_speed)/wheel_radius*ratio*60.0/TAU
    shift_time=maxf(0.0,shift_time-dt)
    if direction>0 and shift_time<=0.0:
        if coupled>3450.0 and gear<RATIOS.size():
            gear+=1
            shifts+=1
            shift_time=0.28
        elif coupled<1350.0 and gear>1:
            gear-=1
            shifts+=1
            shift_time=0.24
    ratio=total_ratio(low)
    coupled=absf(signed_speed)/wheel_radius*ratio*60.0/TAU
    var target:=clampf(maxf(coupled,IDLE+demand*1050.0),IDLE,REDLINE)
    rpm=clampf(lerpf(rpm,target,1.0-exp(-dt*8.0)),IDLE,REDLINE)
    var cutoff:=1.0-smoothstep(REDLINE-300.0,REDLINE,coupled)
    var opposing:=throttle*direction<0.0
    var wading:=1.0-smoothstep(0.20,1.12,depth)*0.88
    var speed_limit := 9.5 if low else (30.0 if compact_mode else 26.0)
    if direction<0:
        speed_limit=5.5
    var governor:=1.0-smoothstep(speed_limit-1.5,speed_limit,absf(signed_speed))
    engine_torque=torque_at(rpm)*demand*cutoff*wading*governor
    if shift_time>0.0:
        engine_torque*=0.22
    if opposing:
        engine_torque=0.0
    wheel_torque=engine_torque*ratio*0.84*float(direction)
    return wheel_torque

func gear_label() -> String:
    return "R" if direction<0 else "D"+str(gear)
