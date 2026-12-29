extends RefCounted

const FLEET := ["UAZ-469", "LC 80", "LC 100", "Prius 20", "Prius 30", "Steppe 150","Porter"]
const PRICE := [0, 38000, 48000, 18000, 24000, 9000, 21000]
const POWER := [1.0, 1.18, 1.3, 0.86, 0.96, 0.69, 0.94]
const SPECIES := ["Sheep", "Goat", "Horse", "Cattle", "Camel"]
var SITES := {
    "Wash":Vector2(20,-84),
    "Capital":Vector2(8,-5400), "Hotel":Vector2(-25,-5380), "Cafe":Vector2(-28,-5420), "Station":Vector2(6,-5310),
    "Town": Vector2(24, -95), "Garage": Vector2(12, -95),
    "Fuel": Vector2(8, -65), "Lake": Vector2(-120, 189),
    "Ger": Vector2(150, 50), "Market": Vector2(48, 330),
    "Forest": Vector2(-460, 20), "Bridge": Vector2(-360, 0),
    "Plot": Vector2(85, -160), "North": Vector2(-28, -1850),
    "South": Vector2(15, 1900), "Aimag": Vector2(-42, -1250),
    "Pass":Vector2(20,-3600), "Gobi":Vector2(20,3800), "Khangai":Vector2(150,-3100)}
var data := {"savings":0,"fleet":1,"model":0,"debt":0,"food":0,"animals":[0,0,0,0],
    "business":false,"land":false,"camp":false,"trip":"","birth":-1,"fish":-1,
    "hunt":-1,"paid":-1,"flat":false,"dirt":0.0,"tyre_mud":0.0,"coat_snow":0.0,"graze":-1,"fed":-1}
var priced_start:=false

var rinse_time:=0.
var parked_coats:Dictionary={}

func select_vehicle(model:int) -> void:
    if model==data.model or model<0 or model>=FLEET.size(): return
    parked_coats[data.model]=Vector3(data.dirt,data.tyre_mud,data.coat_snow)
    var coat:Vector3=parked_coats.get(model,Vector3.ZERO)
    data.model=model
    data.dirt=coat.x
    data.tyre_mud=coat.y
    data.coat_snow=coat.z
    rinse_time=0.


# Dirt is a percentage; snow and tyre coverage are fractions.
func deposits(dt:float,speed:float,weather:int,muddy:bool,submerged:bool) -> void:
    rinse_time=maxf(0.,rinse_time-dt)
    var moving:=speed>2.
    var rain:=weather==1
    var snowing:=weather==3
    var pickup:=clampf(speed*.6,2.,10.) if moving and muddy and not submerged else 0.
    var wash:=2. if moving and submerged else (1.1 if rain else 0.)
    data.dirt=clampf(data.dirt+dt*(pickup-wash),0.,100.)
    var shed:=.28 if submerged else (.06 if rain else (.009 if moving else 0.))
    data.tyre_mud=clampf(data.tyre_mud+dt*(pickup*.038-shed),0.,1.)
    var buildup:=.043 if snowing and rinse_time<=0. else 0.
    var melt:=.09 if rain else (.0 if snowing else .012)
    data.coat_snow=clampf(data.coat_snow+dt*(buildup-melt-minf(.055,speed*.0018)),0.,1.)

func cost(index:int) -> int:
    return 5000 if priced_start and index==0 else PRICE[index]

var pump_price := 500
var sale_price := 4000
var target := "Town"
var life
var car

func _init(state, vehicle) -> void:
    life = state
    car = vehicle

# Only new Career profiles use the extended valley. Old buildings are in absolute coordinates.
func place_homestead() -> void:
    if not priced_start: return
    var path:String=preload("res://scripts/steppe/journey.gd").SLOTS.career
    if FileAccess.file_exists(path):
        var cfg:=ConfigFile.new()
        if cfg.load(path)!=OK or cfg.get_value("journey","valley",false)!=true: return
    SITES.Plot=Vector2(24,14905)

func save(config: ConfigFile) -> void:
    config.set_value("frontier", "career", data.duplicate(true))
    config.set_value("frontier","parked_coats",parked_coats.duplicate())

func restore(config: ConfigFile) -> void:
    parked_coats.clear()
    var parked=config.get_value("frontier","parked_coats",{})
    if parked is Dictionary:
        for i in FLEET.size():
            var coat=parked.get(i)
            if coat is Vector3 and coat.is_finite():
                parked_coats[i]=coat.clamp(Vector3.ZERO,Vector3(100,1,1))
    data.savings = 0
    data.tyre_mud=0.
    data.coat_snow=0.
    rinse_time=0.
    var saved = config.get_value("frontier", "career", {})
    if not saved is Dictionary:
        return
    for key in data:
        if saved.has(key) and typeof(saved[key]) == typeof(data[key]):
            if key == "animals":
                if saved[key].size() != 4 or not saved[key].all(func(n): return n is int and n >= 0 and n <= 99):
                    continue
            data[key] = saved[key]
    data.tyre_mud=clampf(data.tyre_mud,0.,1.)
    data.coat_snow=clampf(data.coat_snow,0.,1.)
    data.model = clampi(data.model, 0, FLEET.size()-1)
    data.savings = clampi(data.savings,0,100000000)
    data.debt = clampi(data.debt, 0, 22000)
    if data.trip not in ["Taxi", "Freight"]:
        data.trip = ""
    apply_car()

func apply_car() -> void:
    var audio = car.get_node_or_null("EngineAudio") if car is Node else null
    if audio:
        car.condition.select_model(data.model)
        audio.select_engine(data.model)
    car.drive_power = POWER[data.model]
    if car is VehicleBody3D:
        if data.flat and car.transmission.flat<0 and data.model!=5:
            car.transmission.flat=0
        data.flat=car.transmission.flat>=0 and data.model!=5
        car.tyre_grip=1.0
    else:
        car.tyre_grip = 0.48 if data.flat else 1.0

func pay(cost: int) -> bool:
    if life.cash < cost:
        return false
    life.cash -= cost
    return true

func site(action: String) -> String:
    if action in FLEET or action in ["Repair", "Wash"]:
        return "Garage"
    if action in SPECIES or action in ["Sell sheep", "Trade"]:
        return "Market"
    if action in ["Cook", "Breed", "Graze", "Sleep"]:
        return "Plot" if data.camp else "Ger"
    if action in ["Buy plot", "Move ger", "Build ger"]:
        return "Plot"
    if action == "Fish":
        return "Lake"
    if action == "Hunt":
        return "Forest"
    if action == "Fuel":
        return "Fuel"
    if action == "Deliver" and data.trip != "":
        return "South" if data.trip == "Freight" else "Ger"
    return "Town"

func perform(action: String, pos: Vector2, speed: float, walking: bool) -> String:
    target = site(action)
    if action=="Wash" and pos.distance_to(SITES.Garage)>18: target="Wash"
    if pos.distance_to(SITES[target]) > 18:
        return "GPS → " + target
    if speed >= 0.5:
        return "Stop first"
    if target in ["Fuel","Garage","Wash"] and (car.motor.running or (walking and not (priced_start and action in FLEET))):
        return "Park in vehicle • engine off"
    var day := floori(life.clock / 240.0)
    if action in FLEET:
        var model := FLEET.find(action)
        if not (data.fleet & (1 << model)):
            if not pay(cost(model)):
                return "Need ₮%d" % cost(model)
            data.fleet |= 1 << model
        select_vehicle(model)
        apply_car()
        return action
    if action in SPECIES:
        if action == "Sheep":
            if life.herd >= 10 or not pay(8000): return "Herd full or need ₮8000"
            life.herd += 1
        else:
            var i := SPECIES.find(action) - 1
            if data.animals[i] >= 99 or not pay(5000): return "Limit or need ₮5000"
            data.animals[i] += 1
        return "Bought " + action
    match action:
        "Loan","Repay": return bank(action)
        "Taxi","Freight":
            if walking or data.trip != "": return "Need free vehicle"
            data.trip = action
            target = site("Deliver")
        "Deliver":
            if walking or data.trip == "": return "Need active trip in vehicle"
            life.cash += 15000 if data.trip == "Freight" else 3500
            data.trip = ""
            target = "Town"
        "Buy plot":
            if data.land or not pay(12000): return "Owned or need ₮12000"
            data.land = true
        "Build ger","Move ger":
            if not data.land: return "Buy plot first"
            data.camp = action == "Build ger"
        "Shop","FoodPack":
            var hour := fposmod(life.clock/240.0+0.35,1.0)*24
            if priced_start and (hour<8 or hour>=21): return "Дэлгүүр • 08:00–21:00"
            var count:=3 if action=="FoodPack" else 1
            if data.food+count>50: return "Хүнсний багтаамж хүрэлцэхгүй"
            if not pay(500*count): return "₮%d хэрэгтэй"%(500*count)
            data.food += count
        "Cook":
            if not data.food: return "Need food"
            data.food -= 1
            life.energy = minf(100, life.energy + 40)
        "Sleep":
            life.clock += 80
            life.energy = 100
        "Fish","Hunt":
            var key := action.to_lower()
            if not walking or data[key] == day or data.food >= 50: return "On foot • once/day • max 50"
            data[key] = day
            data.food += 1
        "Graze":
            if not walking or data.graze == day: return "On foot once/day"
            data.graze = day
            data.fed = day
        "Breed":
            if data.fed != day or data.birth == day or life.herd >= 10: return "Graze first • once/day • max 10"
            data.birth = day
            life.herd += 1
        "Sell sheep":
            if life.herd <= 3 or life.stage != 0: return "Keep 3 • finish job"
            life.herd -= 1
            life.cash += sale_price
        "Business":
            if data.business or not pay(15000): return "Owned or need ₮15000"
            data.business = true
            data.paid = day
        "Collect":
            if not data.business or day <= data.paid: return "No earnings yet"
            life.cash += 1500 * (day - data.paid)
            data.paid = day
        "Fuel":
            if car.condition.fuel >= 77 or not pay(pump_price): return "Full or need ₮%d" % pump_price
            car.condition.refuel(20)
        "Repair":
            if not pay(1000): return "Need ₮1000"
            data.flat = false
            car.condition.repair()
            if car is VehicleBody3D: car.transmission.service()
            apply_car()
        "Wash":
            if data.dirt<.5 and data.tyre_mud<.005 and data.coat_snow<.005: return "Машин цэвэр байна"
            if not pay(200): return "Need ₮200"
            data.dirt = 0.0
            data.tyre_mud=0.
            data.coat_snow=0.
            rinse_time=5.
            return "Машин угаалаа • −₮200"
        _: return "Unknown action"
    return action + " • OK"

func bank(action:String) -> String:
    match action:
        "Deposit":
            if data.savings>99999000 or not pay(1000): return "Үлдэгдэл шалгана уу"
            data.savings += 1000
        "Withdraw":
            if data.savings<1000: return "Хадгаламж хүрэлцэхгүй"
            data.savings -= 1000
            life.cash += 1000
        "Loan":
            if data.debt: return "Repay first"
            life.cash += 20000
            data.debt = 22000
        "Repay":
            if not data.debt or not pay(data.debt): return "Check debt and cash"
            data.debt = 0
        _: return "Unknown action"
    return action + " • OK"
