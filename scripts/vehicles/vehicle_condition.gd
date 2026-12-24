extends RefCounted

const CAPACITY := 77.0
var fuel := CAPACITY
var temperature := 20.0
var health := 100.0

func tick(delta: float, running: bool, throttle: float, rpm: float, speed_kmh: float) -> void:
    if delta <= 0.0:
        return
    var load := clampf(throttle, 0.0, 1.0)
    if running and fuel > 0.0 and health > 0.0:
        var liters_per_hour := 1.2 + load * 12.0 * clampf(rpm / 3000.0, 0.2, 1.5)
        fuel = maxf(0.0, fuel - liters_per_hour * delta / 3600.0)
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
