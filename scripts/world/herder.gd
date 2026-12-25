extends RefCounted

const PLACES := [Vector2(150, 50), Vector2(-120, 189), Vector2(48, 330)]
const ROUTE := [0, 1, 0, 2]
const TASK := ["Accept herd job", "Collect water", "Water herd & load milk", "Sell milk"]
const NAMES := ["Ger", "Lake", "Market"]
const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
const WEATHER := ["Clear", "Rain", "Mist", "Snow"]
const GRIP := [1.0, 0.78, 0.94, 0.58]
const DAY := 240.0
var clock := 0.0
var stage := 0
var unlimited:=false
var cash := 5000:
    get: return 999999999 if unlimited else cash
var deliveries := 0
var energy := 100.0
var herd := 3

func season() -> int:
    return floori(clock / (DAY * 3)) % 4

func weather() -> int:
    var slot := floori(clock / 60.0)
    var pattern := [0, 1, 0, 2, 1, 0, 1]
    var kind: int = pattern[slot % pattern.size()]
    return 3 if kind == 1 and season() == 3 else kind

func tick(delta: float) -> void:
    clock += delta
    energy = maxf(0, energy - delta * (0.06 if season() == 3 else 0.03))

func target() -> Vector2:
    return PLACES[ROUTE[stage]]

func payout() -> int:
    return herd * (1000 + 100 * mini(deliveries, 10) + 150 * season())

func interact(pos: Vector2, speed: float, action: String) -> String:
    if speed >= 0.5:
        return "Stop first"
    if action == "Rest" or action == "Buy sheep":
        if pos.distance_to(PLACES[0]) > 18:
            return "Return to ger"
        if action == "Rest":
            clock += DAY / 3
            energy = 100
            return "Rested 8 hours"
        if stage != 0 or cash < 8000 or herd >= 10:
            return "Need ₮8000, idle job, herd < 10"
        cash -= 8000
        herd += 1
        return "Sheep purchased"
    if action != "Job" or pos.distance_to(target()) > 18:
        return "Move within 18 m"
    if stage == 0 and energy < 30:
        return "Rest at ger"
    if stage == 3:
        var income := payout()
        cash += income
        deliveries += 1
        stage = 0
        return "Sold milk +₮%d" % income
    energy = maxf(0, energy - 10)
    stage += 1
    return TASK[stage]

func save(config: ConfigFile) -> void:
    for key in ["clock", "stage", "cash", "deliveries", "energy", "herd"]:
        config.set_value("steppe", key, get(key))

func restore(config: ConfigFile) -> void:
    if not config.has_section("steppe"):
        return
    var limits := {"clock":[0, 1e10], "stage":[0,3], "cash":[0,1e12],
        "deliveries":[0,1e8], "energy":[0,100], "herd":[3,10]}
    for key in limits:
        var value = config.get_value("steppe", key, get(key))
        if (value is int or value is float) and is_finite(value):
            var bounded := clampf(value, limits[key][0], limits[key][1])
            if get(key) is int:
                set(key, int(bounded))
            else:
                set(key, bounded)
