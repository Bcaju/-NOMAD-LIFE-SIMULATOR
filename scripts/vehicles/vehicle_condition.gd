extends RefCounted

const CAPACITY := 77.0
var fuel := CAPACITY
var temperature := 20.0
var health := 100.0
# Session trip computer. Refuelling and teleports never count as travel.
var trip_km := 0.0
var used_liters := 0.0
var trip_model := -1

# Gameplay calibration in fleet order, not manufacturer wading ratings.
const INTAKE := [0.58,0.70,0.63,0.29,0.31,0.33,0.46]
var ingress := 0.0
var water_stall := false

func tick_ford(delta:float,depth:float,speed_ms:float,running:bool) -> void:
    if delta<=0: return
    var limit:float=INTAKE[trip_model] if trip_model>=0 and trip_model<INTAKE.size() else INTAKE[0]
    var wave:=minf(depth*0.55,0.21*smoothstep(1.5,10.0,speed_ms))
    var excess:=depth+wave-limit
    if excess<=0 and (not water_stall or depth<=0.05):
        ingress=move_toward(ingress,0.0,delta*0.25)
        if ingress<=0: water_stall=false
    elif running and not water_stall:
        ingress=minf(1.0,ingress+delta*minf(2.0,excess*6.0))
        if ingress>=1:
            water_stall=true
            health=maxf(0.0,health-5.0)

func ford_status(depth:float) -> String:
    if water_stall:
        if depth>0.05: return "Мотор ус авлаа · Цэс → Босгох"
        return "Хатаж байна · %d с" % ceili(ingress*4.0)
    if ingress>0: return "Ус авах эрсдэл · %d%%" % ceili(ingress*100)
    return "Усны гүн  %.2f м" % depth if depth>0.05 else ""

func select_model(index:int) -> void:
    if index==trip_model: return
    trip_model=index
    ingress=0.0
    water_stall=false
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
    return fuel > 0.0 and health > 0.0 and not water_stall

func refuel(liters: float) -> void:
    fuel = clampf(fuel + maxf(liters, 0.0), 0.0, CAPACITY)

func repair() -> void:
    health = 100.0

func power_factor() -> float:
    if not can_run():
        return 0.0
    var thermal_limit := 1.0 - 0.45 * smoothstep(105.0, 120.0, temperature)
    return thermal_limit * lerpf(0.4, 1.0, clampf(health / 60.0, 0.0, 1.0))
