extends RefCounted

const RANGES := ["P","R","N","D","L-1","L-2"]
var selector := "P"
var hybrid := false

func ranges() -> Array:
    return ["P","R","N","D","B"] if hybrid else RANGES

func set_hybrid(car,value:bool) -> void:
    if hybrid==value: return
    hybrid = value
    if selector not in ranges(): selector = "D"
    car.mobile_controls.clear_controls()
    car.mobile_controls.layout_controls()

var automatic := false

func switch(car, enabled: bool) -> bool:
    if car.linear_velocity.length() > 0.45: return false
    automatic = enabled
    selector = "P"
    car.motor.gear = 0
    car.motor.clutch = 1
    car.parking_brake = true
    shift_delay = 0
    car.mobile_controls.clear_controls()
    car.mobile_controls.layout_controls()
    return true

func select_range(car, target: String) -> bool:
    if not automatic or target not in ranges(): return false
    if target=="B" and selector not in ["D","B"]: return false
    if target == selector: return true
    var speed: float = car.linear_velocity.length()
    var forward: float = car.linear_velocity.dot(car.global_basis.z)
    if speed > 0.45:
        if target in ["P","R"] or (target != "N" and forward < -0.25): return false
        if (target=="L-1" and speed>6) or (target=="L-2" and speed>10): return false
    selector = target
    car.parking_brake = target=="P"
    car.motor.clutch = 1
    car.motor.gear = range_gear(speed*3.6,car.motor.gear)
    shift_delay = 0.18
    return true

func range_gear(speed: float, current: int) -> int:
    match selector:
        "R": return -1
        "N","P": return 0
        "L-1": return 1
        "L-2": return mini(2,select_gear(speed,maxi(1,current)))
    if current <= 0:
        return 4 if speed>55 else (3 if speed>34 else (2 if speed>21 else 1))
    return select_gear(speed,current)

var locked := false
var pressure := 2.2
var wear := 0.0
var damage := 0.0
# FL, FR, RL, RR in VehicleController order. The spare is replenished by service.
var flat := -1
var spare := true

func change_tyre(speed:float,parked:bool,running:bool) -> bool:
    if flat<0 or not spare or speed>0.1 or not parked or running: return false
    flat=-1
    spare=false
    return true

func tyre_factor(index:int) -> float:
    return 0.31 if index==flat and flat>=0 else 1.0
var shift_delay := 0.0
var last_speed := 0.0

func select_gear(speed: float, current: int) -> int:
    if current < 0: return -1
    if current == 0: return 1
    if current < 4 and speed > [0,21,34,55][current]: return current+1
    if current > 1 and speed < [0,0,14,25,42][current]: return current-1
    return current

func rack_response() -> float:
    return 1.0-0.45*smoothstep(25,100,damage)

func rock_strike(contacts:int,speed:float) -> void:
    if flat>=0 or contacts==0 or speed<=21.-wear*.045: return
    for corner in 4:
        if contacts & (1<<corner):
            flat=corner
            return

func impact(speed_loss:float,corner:int=-1) -> void:
    if speed_loss<=6: return
    if flat<0 and corner in [0,1,2,3] and speed_loss>=19.0-wear*0.08:
        flat=corner
    damage=minf(100,damage+speed_loss*1.5)
    wear=minf(100,wear+maxf(0,speed_loss-10)*0.8)

func tick(car, dt: float, gas: float) -> void:
    var speed: float = car.linear_velocity.length()
    if last_speed-speed > 6 and car.get_contact_count() > 0:
        var corner:=-1
        if car.condition.trip_model!=5:
            corner=car.contact_corner
        impact(last_speed-speed,corner)
    last_speed = speed
    wear = minf(100,wear+speed*dt*0.0007*(1+absf(pressure-2.2)))
    if not automatic: return
    if selector in ["P","N"] or not car.motor.running:
        if selector=="P": car.parking_brake = true
        car.motor.gear = 0
        car.clutch_input = 1
        return
    shift_delay = maxf(0,shift_delay-dt)
    # Rolling backwards must not trigger an upshift or release the clutch.
    var direction := -1.0 if selector == "R" else 1.0
    var travel := maxf(0.0, car.linear_velocity.dot(car.global_basis.z) * direction)
    var gear := range_gear(travel*3.6,car.motor.gear)
    # Hold first under load to prevent repeated shifts on steep climbs.
    if selector != "R" and gas > 0.5 and car.global_basis.z.y > 0.16 and car.motor.gear == 1 and car.motor.rpm < 3900:
        gear = 1
    if gear != car.motor.gear and shift_delay <= 0:
        car.motor.clutch = 1
        car.motor.shift_gear(gear)
        shift_delay = 0.33
    var slip := 1.0-smoothstep(0.0,3.6,travel)
    car.clutch_input = maxf(shift_delay*3,slip*(1.0-0.56*gas))

func grip(kind: int) -> float:
    var optimum := 1.6 if kind in [3,4] else 2.2
    return (1.0-absf(pressure-optimum)*0.13)*(1.0-wear*0.004)

func service() -> void:
    flat=-1
    spare=true
    pressure = 2.2
    wear = 0
    damage = 0
    last_speed = 0

func save(config: ConfigFile) -> void:
    for key in ["automatic","locked","pressure","wear","damage","flat","spare"]:
        config.set_value("drive",key,get(key))

func restore(config: ConfigFile) -> void:
    var stored=config.get_value("drive","flat",-1)
    flat=int(stored) if stored is int and stored in [0,1,2,3] else -1
    spare=config.get_value("drive","spare",true)==true
    for key in ["automatic","locked"]:
        set(key,config.get_value("drive",key,false)==true)
    for key in ["pressure","wear","damage"]:
        var n = config.get_value("drive",key,2.2 if key=="pressure" else 0.0)
        if (n is float or n is int) and is_finite(n):
            set(key,clampf(n,1.2,3.0) if key=="pressure" else clampf(n,0,100))
    last_speed = 0
    selector = "P"
    shift_delay = 0
