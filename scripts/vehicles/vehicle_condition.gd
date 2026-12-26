extends RefCounted

const CAPACITY := 77.0
var fuel := CAPACITY
var temperature := 20.0
var health := 100.0
# Session trip computer. Refuelling and teleports never count as travel.
var trip_km := 0.0
var used_liters := 0.0
var trip_model := -1

func select_model(index:int) -> void:
    if index==trip_model: return
    trip_model=index
    trip_km=0.0
    used_liters=0.0

func trip_display() -> String:
    return "%.1f km"%trip_km

func economy_display() -> String:
    if trip_km<0.1: return "— L/100 km"
    return "%.1f L/100 km"%(100.0*used_liters/trip_km)


func tick(delta: float, running: bool, throttle: float, rpm: float, speed_kmh: float) -> void:
    if delta <= 0.0:
        return
    trip_km += maxf(0,speed_kmh)*delta/3600.0
    var load := clampf(throttle, 0.0, 1.0)
    if running and fuel > 0.0 and health > 0.0:
        var liters_per_hour := 1.2 + load * 12.0 * clampf(rpm / 3000.0, 0.2, 1.5)
        var burn:=minf(fuel,liters_per_hour*delta/3600.0)
        used_liters+=burn
        fuel-=burn
        var target := 88.0 + load * 25.0 - minf(speed_kmh * 0.15, 15.0)
        temperature = move_toward(temperature, target, delta * 0.3)
        if temperature > 105.0:
            health = maxf(0.0, health - (temperature - 105.0) * delta * 0.01)
    else:
        temperature = move_toward(temperature, 20.0, delta * 0.15)

func can_run() -> bool:
    return fuel > 0.0 and health > 0.0

func refuel(liters: float) -> void:
    fuel = clampf(fuel + maxf(liters, 0.0), 0.0, CAPACITY)

func repair() -> void:
    health = 100.0

func power_factor() -> float:
    if not can_run():
        return 0.0
    var thermal_limit := 1.0 - 0.45 * smoothstep(105.0, 120.0, temperature)
    return thermal_limit * lerpf(0.4, 1.0, clampf(health / 60.0, 0.0, 1.0))
