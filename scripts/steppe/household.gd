extends RefCounted

const FINISHES := [Color.WHITE,Color.FIREBRICK,Color.STEEL_BLUE,Color.BLACK,Color("#167362"),Color("#dc9e44")]
const AUTO := "user://steppe_auto.cfg"
var auto_path:=AUTO
const EVENTS := ["Tsagaan Sar","Flood","Clear","Naadam","Drought","Fire","Clear","Flood","Clear","Dzud","Blizzard","Clear"]
const COST := {"Winter pen":1800,"Fence":600,"Barn":1200,"House":3000,"Garage+":2500,"Solar":1600,"Chair":300,"Bankhar":800,"Deel":500,"Boots":300,"Hat":200}
const SAT_DEFAULTS:={"kit":false,"mount":0,"sat_model":-1,"until":0,"switched":false}
const DOG_NAMES := ["Банхар","Асар","Хүдэр","Галтар","Шарик"]
const ESTATE := {"auto_power":100.0,"oil_stock":1,"repair_stock":1,"winter_feed":-1,"spring":-1,"lamb":-1,"station_day":-1,"freight_day":-1,"covered":false,"dog_name":0,"dog_meal":-1,"lamp":false}
var s := {"hunger":100.0,"water":100.0,"warmth":100.0,"wood":2,"hay":2,
    "milk":0,"wool":0,"female":false,"plate":2026,"lc_grade":0,"lc_cabin":0,"paint":0,"trailer":false,
    "heat":0.0,"milk_day":-1,"wool_day":-1,"work_day":-1,"daily":-1,"badge":0,
    "employed":false,"fine":-1,"rescue":-1,"festival":-1,"harvest":-1,
    "power":0.0,"wear":0.0,"stuck":false,"fed":-1,"race":-1,"caught":false}
var world
var life
var career
var fitted_model := -1
var fittings := {}
var firm := false
var race_end := 0.0
var inside := false
var warmup:=0.0
var warm_model:=-1

func _init(scene) -> void:
    world = scene
    life = world.life
    career = world.career
    s.merge(SAT_DEFAULTS)
    s.merge(ESTATE)
    for key in COST: s[key] = false

func day() -> int:
    return floori(life.clock / 240.0)

func event() -> String:
    return EVENTS[day() % 12]

func temperature(date:int) -> int:
    return [ -22,-4,12,26,32,29,15,4,-8,-40,-34,-17 ][posmod(date,12)]

func can_ignite() -> bool:
    if s.auto_power<5:
        world.tell("Аккумулятор • Машин → Тоноглол → Цэнэглэх")
        return false
    return true

func fuel_price() -> int:
    return 400 + (day() * 73) % 230

func sheep_price() -> int:
    return 3600 + (day() * 431) % 2000

func remember_fittings() -> void:
    if fitted_model >= 0:
        fittings[fitted_model] = {"plate":s.plate,"paint":s.paint,"firm":firm,"trailer":s.trailer,"covered":s.covered}

func fit_suspension() -> void:
    var v = world.vehicle
    for wheel in [v.front_left,v.front_right,v.rear_left,v.rear_right]:
        wheel.suspension_stiffness = 38 if firm else 28

func sync_fittings() -> void:
    if fitted_model == career.data.model: return
    remember_fittings()
    fitted_model = career.data.model
    var spec = fittings.get(fitted_model,{})
    if not spec is Dictionary: spec = {}
    var number = spec.get("plate",2026)
    var color = spec.get("paint",0)
    s.plate = clampi(number,0,9999) if number is int else 2026
    s.paint = clampi(color,0,FINISHES.size()) if color is int else 0
    s.trailer = fitted_model != 5 and spec.get("trailer") is bool and spec.trailer
    s.covered = spec.get("covered") is bool and spec.covered
    firm = spec.get("firm") is bool and spec.firm
    fit_suspension()

func save(config: ConfigFile) -> void:
    sync_fittings()
    remember_fittings()
    config.set_value("household","fittings",fittings.duplicate(true))
    config.set_value("household","v1",s.duplicate())

func restore(config: ConfigFile) -> void:
    s.lc_grade=0
    s.lc_cabin=0
    s.merge(SAT_DEFAULTS,true)
    s.merge(ESTATE,true)
    var incoming = config.get_value("household","v1",{})
    if not incoming is Dictionary: return
    for key in s:
        var value = incoming.get(key)
        if typeof(value) == typeof(s[key]):
            if value is bool: s[key] = value
            elif value is int: s[key] = clampi(value,-1,100000000)
            elif is_finite(value): s[key] = clampf(value,0,100)
    s.oil_stock=clampi(s.oil_stock,0,3)
    s.repair_stock=clampi(s.repair_stock,0,3)
    if not s.kit: s.merge(SAT_DEFAULTS,true)
    if s.mount not in [0,1,2] or (s.mount==1 and (s.sat_model not in [0,1,2,3,4,6] or not (career.data.fleet & (1<<s.sat_model)))):
        s.mount=0
    s.until=clampi(s.until,0,ceili(life.clock)+7200)
    s.dog_name = clampi(s.dog_name,0,DOG_NAMES.size()-1)
    if s.lc_cabin not in [0,1,2]: s.lc_cabin=0
    if s.lc_grade not in [0,1,2]: s.lc_grade=0
    s.paint = clampi(s.paint,0,FINISHES.size())
    s.plate = clampi(s.plate,0,9999)
    s.trailer = s.trailer and career.data.model != 5
    fitted_model = -1
    fittings = {}
    var saved = config.get_value("household","fittings",{})
    if saved is Dictionary:
        for index in career.FLEET.size():
            if saved.has(index): fittings[index] = saved[index]
    if fittings.is_empty():
        fitted_model = career.data.model
        firm = false
        fit_suspension()
    else:
        sync_fittings()
    race_end = 0.0
    inside = false

# A winter feed at the homestead qualifies the flock for one spring birth.
# Share the daily birth guard with Career.Breed to prevent double counting.
func spring_lamb() -> bool:
    var today:=day()
    var year:=floori(today/12.0)
    if today%12 not in [1,2] or year<=s.spring or year==0: return false
    if s.winter_feed not in [year*12-3,year*12-2,year*12-1]: return false
    if life.herd>=10 or life.stage!=0 or career.data.birth==today: return false
    s.spring=year
    s.lamb=life.herd
    career.data.birth=today
    life.herd+=1
    return true

func tick(dt: float) -> void:
    if spring_lamb():
        world.sheep[s.lamb].position=world.sheep[1].position+Vector3.RIGHT*0.75
        world.tell("Хурга гарлаа · Сүрэг %d"%life.herd)
    if s.lamb>=0 and (s.lamb>=life.herd or day()>=s.spring*12+4):
        s.lamb=-1
    var rider = world.rider
    var v = world.vehicle
    if warm_model!=career.data.model:
        warm_model=career.data.model
        warmup=0.0
    var winter:bool=life.season()==3
    warmup=clampf(warmup+dt*(1.0 if v.motor.running else -0.18),0,30)
    v.cold_output=lerpf(0.72,1.0,warmup/30.0) if winter else 1.0
    if not v.motor.running and v.headlights:
        s.auto_power=maxf(0,s.auto_power-dt*0.22)
        if s.auto_power<=0: v.vehicle_action("LIGHT")
    var cold := event() in ["Dzud","Blizzard"]
    if v.motor.running:
        s.covered=false
        if s.mount!=1: s.auto_power=minf(100,s.auto_power+dt*0.65)
    elif cold and not s.covered:
        s.auto_power=maxf(0,s.auto_power-dt*0.12)
    s.hunger = maxf(0,s.hunger - dt * (0.11 if rider.sprint else 0.06))
    s.water = maxf(0,s.water - dt * (0.2 if event() == "Drought" else 0.08))
    s.heat = maxf(0,s.heat-dt)
    var protected_here: bool = inside and (s.heat > 0 or s.House)
    var insulation := int(s.Deel and Settings.values.wear_Deel)+int(s.Hat and Settings.values.wear_Hat)+int(s.Boots and Settings.values.wear_Boots)
    s.warmth = clampf(s.warmth + dt * (-0.34 + insulation*0.1 if cold and not protected_here else 0.4),0,100)
    rider.stamina = 0.55 if minf(s.water,minf(s.hunger,s.warmth)) < 15 else 1.0
    if s.Solar and fmod(life.clock / 240 + 0.35,1.0) > 0.25 and fmod(life.clock / 240 + 0.35,1.0) < 0.75:
        s.power = minf(100,s.power+dt)
    if s.lamp:
        s.power = maxf(0,s.power-dt*0.15)
        if s.power<=0: s.lamp=false
    if cold and s.fed != day() and not s.Barn and not s["Winter pen"]:
        life.energy = maxf(0,life.energy-dt*0.1)
    var speed: float = v.linear_velocity.length()
    if not rider.walking:
        s.wear = minf(100,s.wear + speed*dt*(0.003 if s.trailer else 0.001))
        if speed > 13.89 and s.fine != day() and near("Town",55):
            s.fine = day()
            life.cash = maxi(0,life.cash-500)
            world.tell("50 km/h • -₮500")
    v.drive_power = career.POWER[career.data.model] * (0.76 if s.trailer else 1.0) * (1.0-s.wear*0.005)
    if s.stuck: v.drive_power = 0
    if race_end > 0:
        if life.clock > race_end or not rider.mounted:
            race_end = 0
            world.tell("Race ended")
        elif near("Market",18):
            s.race = day()
            race_end = 0
            life.cash += 2000
            world.tell("Race +₮2000")

func near(site: String, radius := 18.0) -> bool:
    var pos: Vector3 = world.actor().position
    return Vector2(pos.x,pos.z).distance_to(career.SITES[site]) <= radius

func at(site: String) -> bool:
    career.target = site
    world.gps = true
    return near(site)

func in_workshop() -> bool:
    if not s["Garage+"] or world.rider.walking: return false
    var p:Vector3=world.buildings["Garage+"].to_local(world.vehicle.global_position)
    return absf(p.x)<2.35 and absf(p.z)<3.2 and absf(p.y)<2.0

func act(key: String) -> String:
    var rider = world.rider
    var v = world.vehicle
    if key in ["Oil","Field repair","Buy oil","Buy kit"]:
        if rider.walking or v.linear_velocity.length()>.1 or v.motor.running or not v.parking_brake:
            return "Зогсоод гар тоормос татаж, мотороо унтраа"
        if key in ["Buy oil","Buy kit"]:
            if not near("Garage"): return "Сумын гараашаас авна уу"
            var item:="oil_stock" if key=="Buy oil" else "repair_stock"
            var price:=350 if key=="Buy oil" else 600
            if s[item]>=3: return "Дээд хэмжээ 3 ширхэг"
            if not career.pay(price): return "₮%d хэрэгтэй"%price
            s[item]+=1
            return "Авлаа • %d/3 • −₮%d"%[s[item],price]
        if v.condition.temperature>98.: return "Мотор хөрөхийг хүлээнэ үү"
        if key=="Oil":
            if v.condition.oil()>=99.: return "Тос солих шаардлагагүй"
            if s.oil_stock<=0: return "Тос дууссан"
            s.oil_stock-=1
            v.condition.change_oil()
            return "Тос солилоо • 100%"
        if v.condition.health>=65.: return "Түр засвар шаардлагагүй"
        if s.repair_stock<=0: return "Засварын иж бүрдэл дууссан"
        s.repair_stock-=1
        v.condition.health=minf(65.,v.condition.health+35.)
        return "Түр засвар • Мотор %d%%"%v.condition.health
    if key=="Workshop":
        if not in_workshop(): return "Хувийн гараашдаа машинаа оруулна уу"
        if v.motor.running or world.actor_speed()>0.5: return "Зогсоод хөдөлгүүрээ унтраана уу"
        if v.condition.oil()>=99. and v.condition.health>=100 and not career.data.flat and v.transmission.spare and s.wear<=0 and v.transmission.damage<=0 and v.transmission.wear<=0 and is_equal_approx(v.transmission.pressure,2.2):
            return "Засвар шаардлагагүй"
        if not career.pay(500): return "₮500 хэрэгтэй"
        v.condition.repair()
        v.transmission.service()
        s.wear=0.0
        career.data.flat=false
        career.apply_car()
        return "Засвар дууслаа"
    if key=="Passenger" and career.data.model not in [1,3,4]: return ""
    if key in ["Door","Passenger","Hood","Boot","Paint","Plate","Trailer","Parts","Suspension"]:
        if rider.walking or world.actor_speed() > 0.5 or career.data.model == 5: return "Stop in car"
        sync_fittings()
        match key:
            "Paint":
                var choices := 4
                if "journey" in world and world.journey!=null:
                    if world.journey.mode=="free": choices=FINISHES.size()
                    elif world.journey.mode=="career": choices+=mini(2,world.journey.level()-1)
                s.paint = (s.paint+1)%(choices+1)
                if s.paint==5: return "Тайга • II"
                if s.paint==6: return "Говь • III"
            "Plate": s.plate = (s.plate+1)%10000
            "Trailer": s.trailer = not s.trailer
            "Suspension":
                firm = not firm
                fit_suspension()
            "Parts":
                if not at("Garage") or not career.pay(700): return "Garage • ₮700"
                s.wear = 0.0
                v.condition.repair()
            _: world.garage.toggle(key)
        return key
    if key in ["Fuel station","Logistics"]:
        var station := key=="Fuel station"
        var site := "Fuel" if station else "Town"
        if not at(site) or world.actor_speed()>0.5: return site+" • GPS"
        var marker := "station_day" if station else "freight_day"
        var cost := 35000 if station else 25000
        if s[marker]<0:
            if not station and not (career.data.fleet & (1<<6)): return "Porter хэрэгтэй"
            if not career.pay(cost): return "₮%d хэрэгтэй"%cost
            s[marker]=day()
            return "Бизнес нээгдлээ"
        var days:int = day()-s[marker]
        if days<=0: return "Маргааш орлого орно"
        var payroll := 800*days
        var net := days*(3600 if station else 3000)-payroll
        life.cash+=net
        s[marker]=day()
        return "+₮%d • Цалин ₮%d"%[net,payroll]
    if key in ["Cover","Jump start"]:
        if rider.walking or world.actor_speed()>0.5 or v.motor.running: return "Зогсоод хөдөлгүүрээ унтраана уу"
        if key=="Cover":
            s.covered=not s.covered
            return "Хучлаа" if s.covered else "Хучлага авлаа"
        if s.auto_power>=20: return "Цэнэг хангалттай"
        if not career.pay(300): return "₮300 хэрэгтэй"
        s.auto_power=35.0
        return "ACC 35%"
    if key=="Lamp":
        if not inside and not at("Plot"): return "Гэр • GPS"
        if not s.lamp and s.power<=0: return "Аккумулятор цэнэггүй"
        s.lamp = not s.lamp
        return "Гэрэл аслаа" if s.lamp else "Гэрэл унтарлаа"
    if key in ["Name dog","Feed dog"]:
        if not s.Bankhar: return "Банхар хэрэгтэй"
        if not at("Plot"): return "Гэр • GPS"
        if key=="Name dog":
            s.dog_name = (s.dog_name+1)%DOG_NAMES.size()
            return DOG_NAMES[s.dog_name]
        if s.dog_meal==day(): return "Өнөөдөр хооллосон"
        if career.data.food<1: return "Хүнс хэрэгтэй"
        career.data.food-=1
        s.dog_meal=day()
        return DOG_NAMES[s.dog_name]+" • Хооллосон"
    if key in COST:
        if s[key]: return "Owned"
        if key in ["Winter pen","Fence","Barn","House","Garage+","Solar","Chair"]:
            if not at("Plot") or not career.data.land: return "Buy plot • GPS"
        elif not at("Town"): return "Town • GPS"
        if not career.pay(COST[key]): return "Need ₮%d" % COST[key]
        s[key] = true
        if key=="Bankhar": world.dog.position=world.sheep[0].position+Vector3.RIGHT*3
        return key
    match key:
        "Character": s.female = not s.female
        "Eat":
            if career.data.food < 1: return "Need food"
            career.data.food -= 1
            s.hunger = minf(100,s.hunger+45)
        "Drink":
            if not at("Lake") and not near("Town"): return "Lake or Town"
            s.water = 100.0
        "Milk","Wool":
            var flag := key.to_lower()+"_day"
            if not at("Ger") or s[flag] == day(): return "Ger • once/day"
            if key == "Milk" and career.data.animals[2] < 1: return "Need cattle"
            s[flag] = day()
            s[key.to_lower()] += life.herd if key == "Wool" else career.data.animals[2]
        "Sell goods":
            if not at("Market"): return "Market • GPS"
            life.cash += 500*s.wool+800*s.milk
            s.wool = 0
            s.milk = 0
        "Hay":
            if not rider.walking or s.harvest == day() or event() == "Drought": return "On foot • once/day • avoid drought"
            s.harvest = day()
            s.hay += 3
        "Feed":
            if s.hay <= 0 or not at("Ger") or s.fed == day(): return "Need hay at ger • once/day"
            s.hay -= 1
            s.fed = day()
            if day()%12>=9: s.winter_feed=day()
        "Wood":
            if not at("Forest") or event() == "Fire": return "Forest • avoid fire"
            s.wood = mini(20,s.wood+1)
        "Stove":
            if not inside or s.wood <= 0: return "Inside ger • need wood"
            s.wood -= 1
            s.heat = 90.0
        "Enter ger":
            if not rider.walking or rider.mounted or not at("Plot") or not career.data.camp: return "Walk to built ger"
            inside = not inside
            world.visit(inside)
        "Move chair":
            if not inside or not s.Chair: return "Need chair inside"
            world.chair.position.x *= -1
        "Job offer":
            if not at("Town"): return "Town • GPS"
            s.employed = true
        "Work":
            if not s.employed or s.work_day == day() or not at("Town"): return "Town • job • once/day"
            s.work_day = day()
            life.clock += 60
            life.cash += 1800
        "Daily":
            if s.daily == day() or s.fed != day(): return "Feed herd • once/day"
            s.daily = day()
            s.badge += 1
            life.cash += 500
        "Festival":
            if not at("Town") or event() not in ["Naadam","Tsagaan Sar"] or s.festival == day(): return "Festival days at Town"
            s.festival = day()
            career.data.food += 2
        "Race":
            if not rider.mounted or not at("Ger") or s.race == day(): return "Horse at ger • once/day"
            race_end = life.clock + 48
            at("Market")
            return "Market • 48 seconds"
        "Free car": s.stuck = false
        "Find":
            world.find_sheep = true
            return "Gold marker • sheep"
        "Lasso":
            if not rider.walking or s.caught or rider.position.distance_to(world.wild.position)>5: return "Approach wild horse"
            s.caught = true
            career.data.animals[1] += 1
        _: return "Unavailable"
    return key + " • OK"
