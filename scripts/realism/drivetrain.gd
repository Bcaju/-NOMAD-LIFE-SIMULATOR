extends RefCounted

var automatic := false
var locked := false
var pressure := 2.2
var wear := 0.0
var damage := 0.0
var shift_delay := 0.0
var last_speed := 0.0

func select_gear(speed: float, current: int) -> int:
    if current < 0: return -1
    if current == 0: return 1
    if current < 4 and speed > [0,21,34,55][current]: return current+1
    if current > 1 and speed < [0,0,14,25,42][current]: return current-1
    return current

func tick(car, dt: float, gas: float) -> void:
    var speed: float = car.linear_velocity.length()
    if last_speed-speed > 6 and car.get_contact_count() > 0:
        damage = minf(100,damage+(last_speed-speed)*1.5)
    last_speed = speed
    wear = minf(100,wear+speed*dt*0.0007*(1+absf(pressure-2.2)))
    if not automatic or not car.motor.running: return
    shift_delay = maxf(0,shift_delay-dt)
    var gear := select_gear(speed*3.6,car.motor.gear)
    if gear != car.motor.gear and shift_delay <= 0:
        car.motor.clutch = 1
        car.motor.shift_gear(gear)
        shift_delay = 0.33
    var slip := 1.0-smoothstep(0.0,3.6,speed)
    car.clutch_input = maxf(shift_delay*3,slip*(1.0-0.56*gas))

func grip(kind: int) -> float:
    var optimum := 1.6 if kind in [3,4] else 2.2
    return (1.0-absf(pressure-optimum)*0.13)*(1.0-wear*0.004)

func service() -> void:
    pressure = 2.2
    wear = 0
    damage = 0

func save(config: ConfigFile) -> void:
    for key in ["automatic","locked","pressure","wear","damage"]:
        config.set_value("drive",key,get(key))

func restore(config: ConfigFile) -> void:
    for key in ["automatic","locked"]:
        set(key,config.get_value("drive",key,false)==true)
    for key in ["pressure","wear","damage"]:
        var n = config.get_value("drive",key,2.2 if key=="pressure" else 0.0)
        if (n is float or n is int) and is_finite(n):
            set(key,clampf(n,1.2,3.0) if key=="pressure" else clampf(n,0,100))
    last_speed = 0
