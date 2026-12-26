extends RefCounted

const MODES := ["Чөлөөт аялал","Өгүүлэмж","Хүнд горим"]
const STOPS := ["Town","Market","Ger","Plot","Lake","Forest","Aimag","Capital","Gobi","Pass","Khangai","South"]
const LOADS := ["Эм","Захидал","Хүнс","Тэжээл","Багаж"]
const MODES_EN := ["Free roam","Story","Hardcore"]
const COSTS := {"Well":3,"Grid":2,"Farm":4,"Wall":1,"Table":1}
var d := {"parcel":false,"parcel_day":-1,"mode":0,"health":100.0,"rapport":0,"family":0,"talk":-1,"face":0,"hair":0,
    "stock":0,"water":0,"power":0,"field":0,"planted":0.0,"grain":0,"cheese":0,"flour":0,
    "machine":0,"quest":0,"carrying":false,"car_race":-1,"trail":-1,"wins":0,"hay_day":-1,
    "sick":false,"snow":0.0,"phone":0,"family_day":-1,"race_day":-1,"wrestle":-1,"archery":-1}
var structures: Array = []
var world
var life
var home
var challenge := ""
var end := 0.0
var objective := ""
var phase := 0.0

func _init(scene) -> void:
    world = scene
    life = null
    home = null

func save(config: ConfigFile) -> void:
    config.set_value("realism","state",d.duplicate())
    config.set_value("realism","buildings",structures.duplicate(true))

func restore(config: ConfigFile) -> void:
    d.parcel = false
    d.parcel_day = -1
    var state = config.get_value("realism","state",{})
    if not state is Dictionary: return
    for key in d:
        var value = state.get(key)
        if typeof(value) == typeof(d[key]):
            if value is bool: d[key] = value
            elif value is int: d[key] = clampi(value,-1,10000000)
            elif is_finite(value): d[key] = clampf(value,0,1e10)
    for key in ["machine","mode","face","hair"]: d[key] = clampi(d[key],0,2)
    d.quest = clampi(d.quest,0,60)
    d.field = clampi(d.field,0,2)
    d.snow = clampf(d.snow,0,1)
    d.health = clampf(d.health,1,100)
    structures.clear()
    var rows = config.get_value("realism","buildings",[])
    if rows is Array:
        for row in rows.slice(0,40):
            if row is Array and row.size()==2 and row[0] is String and row[0] in COSTS and row[1] is Vector2 and row[1].is_finite() and row[1].distance_to(world.career.SITES.Plot)<=65:
                structures.append(row)
    world.rebuild()
    challenge = ""
    if d.carrying and d.quest<60: home.at(stop())

func stop() -> String:
    var i: int = d.quest%12
    return STOPS[(i+1+floori(d.quest/12.0))%12] if d.carrying else STOPS[i]

func task() -> String:
    if d.quest>=60: return "60/60 ✓"
    if world.language=="en":
        return "%d/60 • %s • %s → %s" % [d.quest+1,["Medicine","Mail","Food","Feed","Tools"][floori(d.quest/12.0)],"Deliver" if d.carrying else "Collect",stop()]
    return "%d/60 • %s • %s → %s" % [d.quest+1,LOADS[floori(d.quest/12.0)],"Хүргэх" if d.carrying else "Авах",stop()]

func mission() -> String:
    if d.quest>=60: return "60/60 ✓"
    if not home.at(stop()) or world.actor_speed()>0.5: return task()
    if d.carrying:
        life.cash += 1000 + d.quest*100
        d.quest += 1
        d.carrying = false
    else:
        d.carrying = true
    if d.quest<60: home.at(stop())
    return task()

func has(key: String) -> bool:
    return structures.any(func(row): return row[0]==key)

func build(key: String, point: Vector2) -> bool:
    if key not in COSTS or not world.career.data.land or structures.size()>=40 or point.distance_to(world.career.SITES.Plot)>65: return false
    if d.stock < COSTS[key] or structures.any(func(row): return row[1].distance_to(point)<4.0): return false
    d.stock -= COSTS[key]
    structures.append([key,point])
    world.rebuild()
    return true

func tick(dt: float) -> void:
    phase += dt
    var exhausted: bool = minf(home.s.hunger,minf(home.s.water,home.s.warmth))<10
    d.sick = exhausted
    d.health = clampf(d.health+dt*(-0.5 if exhausted else 0.04)*(2 if d.mode==2 else 1),0,100)
    if d.health<=0:
        life.cash = maxi(0,life.cash-(3500 if d.mode==2 else 500))
        d.health = 45.0
        home.s.hunger = 50.0
        home.s.water = 50.0
        home.s.warmth = 50.0
        world.tell("Эмнэлэг • Hospital")
    d.snow = move_toward(d.snow,1.0 if life.weather()==3 else 0.0,dt*(0.02 if life.season()==3 else 0.006))
    if challenge!="":
        if life.clock>end:
            challenge = ""
            world.tell("Хугацаа дууслаа")
        elif home.near(objective) and not world.rider.walking:
            d[challenge] = home.day()
            d.wins += 1
            life.cash += 2500
            challenge = ""
            world.tell("+₮2500")

func act(key: String) -> String:
    var rider = world.rider
    var area := "Plot"
    var day: int = home.day()
    var here: Vector3 = world.actor().position
    var site := Vector2(here.x,here.z)
    if key in COSTS:
        if not rider.walking: return "Явган • On foot"
        var p: Vector3 = here - rider.basis.z*4
        return "✓ "+key if build(key,Vector2(p.x,p.z)) else "Газар, материал, зай шалга"
    match key:
        "Mode":
            d.mode = (d.mode+1)%3
            if d.mode==1 and d.quest<60: home.at(stop())
            return MODES[d.mode] if world.language=="mn" else MODES_EN[d.mode]
        "Mission": return mission()
        "Parcel":
            if world.actor_speed()>0.5: return "Зогсоно уу"
            if d.parcel_day==day: return "Өнөөдрийн захиалга дууссан"
            if not d.parcel:
                if not rider.walking or not world.villagers.any(func(n): return n.position.distance_to(here)<6):
                    return "Явганаар айлын хүн дээр очно уу"
                d.parcel = true
                home.at("Market")
                return "Илгээмж авлаа • Зах руу хүргэ"
            if not home.at("Market"): return "Зах • GPS"
            d.parcel = false
            d.parcel_day = day
            d.rapport += 1
            life.cash += 1800
            return "Илгээмж хүргэлээ • +₮1800"
        "Talk":
            if not rider.walking or not world.villagers.any(func(n): return n.position.distance_to(here)<6): return "NPC-д ойрт • Approach NPC"
            if d.talk!=day:
                d.rapport += 1
                d.talk = day
            return "Сайн уу! Зах руу ачаа хүргэх үү?" if d.rapport<3 else "Дахиад уулзсандаа баяртай!"
        "Family":
            if not home.at("Ger") or d.family_day==day: return "Гэртээ • өдөрт нэг удаа"
            d.family_day = day
            d.family += 1
            life.energy = minf(100,life.energy+20)
        "Face","Hair style":
            var part := "face" if key=="Face" else "hair"
            d[part] = (d[part]+1)%3
        "Cafe","Hotel","Station":
            if not home.at(key) or world.actor_speed()>0.5 or not world.career.pay(500): return "GPS • ₮500"
            if key=="Cafe": home.s.hunger = 100.0
            if key=="Hotel":
                d.health = 100.0
                life.clock += 80
                life.energy = 100
            if key=="Station": world.vehicle.condition.refuel(25)
        "Materials":
            if not home.at("Town") or not world.career.pay(600): return "Town • ₮600"
            d.stock += 4
        "Sell":
            if not home.at("Market"): return "GPS • Market"
            life.cash += d.grain*300+d.cheese*1300+d.flour*700
            d.grain = 0
            d.cheese = 0
            d.flour = 0
        "Car race","Trail":
            var race := "car_race" if key=="Car race" else "trail"
            if challenge!="" or d[race]==day or rider.walking or not home.at("Town"): return "Town • өдөрт нэг"
            challenge = race
            objective = "Market" if key=="Car race" else "Forest"
            end = life.clock + (75 if key=="Car race" else 110)
            home.at(objective)
            return "GPS → "+objective
        "Wrestle","Archery":
            if not rider.walking or not home.at("Town") or d[key.to_lower()]==day: return "Town • өдөрт нэг"
            if absf(sin(phase*2))>0.32 or life.energy<15: return "Төвд тааруул • Aim at center"
            life.energy -= 15
            life.cash += 1200
            d[key.to_lower()] = day
            d.wins += 1
        _:
            if not home.at(area) and site.distance_to(world.career.SITES.Plot)>65: return "GPS • Plot"
            match key:
                "Pump":
                    if not has("Well"): return "Худаг хэрэгтэй"
                    d.water = mini(20,d.water+4)
                "Charge":
                    if not has("Grid"): return "Цахилгаан хэрэгтэй"
                    d.power = mini(20,d.power+4)
                "Tractor","Combine":
                    if not has("Farm") or world.actor_speed()>0.5 or rider.walking: return "Ферм • Зогс"
                    d.machine = 1 if key=="Tractor" else 2
                "Car": d.machine = 0
                "Plough":
                    if d.machine!=1 or d.field!=0 or rider.walking: return "Трактор хэрэгтэй"
                    d.field = 1
                "Sow":
                    if d.field!=1 or d.water<1 or not world.career.pay(200): return "Ус • ₮200"
                    d.field = 2
                    d.water -= 1
                    d.planted = life.clock
                "Harvest":
                    if d.machine!=2 or d.field!=2 or life.clock-d.planted<120 or rider.walking: return "Комбайн • 120с"
                    d.field = 0
                    d.grain += 8
                "Mow":
                    if d.machine!=1 or d.hay_day==day or rider.walking: return "Трактор • өдөрт нэг"
                    d.hay_day = day
                    home.s.hay += 6
                "Mill","Cheese":
                    if d.power<=0: return "Цахилгаан хэрэгтэй"
                    if key=="Mill" and d.grain>0:
                        d.grain -= 1
                        d.flour += 1
                    elif key=="Cheese" and home.s.milk>0:
                        home.s.milk -= 1
                        d.cheese += 1
                    else: return "Түүхий эд хэрэгтэй"
                    d.power -= 1
                _: return "?"
    return key+" ✓"
