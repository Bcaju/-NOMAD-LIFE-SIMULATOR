extends RefCounted

const SLOTS:={"career":"user://nomad_career.cfg","free":"user://nomad_free.cfg"}
const CAP:=[20,40]
const COST:=[500,900]
const NONE:=-3
const BARN:=-2
const HAND:=-1
var w
var mode:=""
var place:=[NONE,NONE]
var litres:=[0.0,0.0]
var crates:Array[Node3D]=[]
var base_mass:=0.0
var can_save:=true
var lift_time:=0.0
var locks:=0
var cargo:=false
var cargo_day:=-1
const Atlas=preload("res://scripts/frontier/atlas.gd")
const STOPS:=["Батцэнгэл","Их тамир"]
var delivery:=false
var relief := ""
var relief_day := -1
const RELIEF_PAY := {"Bridge":3200,"Plot":6000,"Forest":2800}

func relief_site() -> String:
    if relief!="": return relief
    match w.household.event():
        "Flood": return "Bridge"
        "Dzud","Blizzard","Fire","Drought": return "Plot"
        _: return "Forest"

func relief_run() -> String:
    if mode!="career" or relief_day==w.household.day(): return "Өнөөдрийн ажил дууссан"
    if w.rider.walking or w.actor_speed()>0.5 or w.household.inside: return "Машинаа зогсоогоод дотор нь сууна уу"
    if relief=="":
        if not w.household.at("Town"): return "Сумын төвөөс тусламжийн ачаа авна"
        relief=relief_site()
        w.household.at(relief)
        return "Тусламжийн ачаа • 80 кг • GPS"
    if not w.household.at(relief): return "Хүргэх цэг • GPS"
    var pay:int=RELIEF_PAY[relief]
    relief=""
    relief_day=w.household.day()
    w.life.cash+=pay
    completed_runs+=1
    return "+₮%d  •  +%d XP"%[pay,RUN_XP]


var paid_day:=-1
var completed_runs := 0
const RUN_XP := 25
const LEVEL_XP := 100

func level() -> int:
    return 1 + floori(completed_runs * RUN_XP / float(LEVEL_XP))

func job_summary() -> String:
    var label := "Түвшин %d   •   XP %d/%d   •   Нэр хүнд %d" if w.language=="mn" else "Level %d   •   XP %d/%d   •   Reputation %d"
    return label % [level(),completed_runs*RUN_XP%LEVEL_XP,LEVEL_XP,completed_runs]


func milk_run() -> String:
    if w.actor_speed()>0.5 or w.household.inside: return "Гадаа зогсоно уу"
    if paid_day==w.household.day(): return "Өнөөдрийн хүргэлт дууссан"
    if not delivery:
        if not w.household.at("Plot"): return "Гэрээс сүү авна • GPS"
        if w.career.data.animals[2]<1: return "Саалийн үнээ хэрэгтэй"
        delivery=true
        w.household.at("Town")
        return "Сүү авлаа • Сумын дэлгүүрт хүргэ"
    if not w.household.at("Town"): return "Сумын дэлгүүр • GPS"
    delivery=false
    paid_day=w.household.day()
    w.life.cash+=2500
    completed_runs += 1
    return "+₮2500   •   +%d XP   •   +1 %s" % [RUN_XP,"нэр хүнд" if w.language=="mn" else "rep"]


func _init(world) -> void:
    w=world
    mode=w.get_tree().get_meta("nomad_slot","")
    if not SLOTS.has(mode): mode=""
    else: w.get_tree().remove_meta("nomad_slot")
    var v=w.vehicle
    base_mass=v.mass
    if mode!="":
        w.household.auto_path=SLOTS[mode]
        v.profile_path=SLOTS[mode]
        w.life.unlimited=mode=="free"
        w.career.priced_start=mode=="career"
    v.saving.connect(save)
    v.loaded.connect(restore)
    for i in 2:
        var can:=Node3D.new()
        w.add_child(can)
        crates.append(can)
        var color:=Color("#b63d27") if i==0 else Color("#636738")
        w.block(can,Vector3(0,0.22,0),Vector3(0.34,0.44,0.19),color)
        for side in [-1,1]:
            w.block(can,Vector3(side*0.083,0.47,0),Vector3(0.038,0.07,0.056),color)
        w.block(can,Vector3(0,0.515,0),Vector3(0.205,0.039,0.056),color)
        w.block(can,Vector3(-0.13,0.46,0),Vector3(0.056,0.048,0.062),Color.BLACK)
        var label:=Label3D.new()
        label.text="%d L"%CAP[i]
        label.position=Vector3(0,0.24,0.098)
        label.pixel_size=0.0018
        label.visibility_range_end=24
        can.add_child(label)
        can.hide()

func begin() -> void:
    if mode=="": return
    var v=w.vehicle
    if mode=="career":
        for i in w.sheep.size(): w.sheep[i].position=w.ground(w.career.SITES.Plot+Vector2(-7-i*1.2,5+i%2))
        for i in w.animals.size(): w.animals[i].position=w.ground(w.career.SITES.Plot+Vector2(7+i*1.8,5))
    if FileAccess.file_exists(SLOTS[mode]):
        can_save=false
        v.motor.stop_engine()
        v.load_vehicle()
        if not can_save: w.tell("Хадгалалт уншигдсангүй")
        return
    var d:Dictionary=w.career.data
    d.camp=true
    d.land=true
    w.household.s.Barn=true
    place=[BARN,BARN if mode=="free" else NONE]
    if mode=="free":
        d.fleet=(1<<w.career.FLEET.size())-1
        d.animals=[3,1,1,0]
        w.life.herd=5
        return
    w.household.s.female=w.get_tree().get_meta("avatar_female",false)
    d.fleet=0
    d.animals=[3,1,1,0]
    w.life.herd=5
    w.life.cash=10000
    v.position=w.ground(w.career.SITES.Garage)+Vector3.UP*0.69
    v.motor.stop_engine()
    start_walk(w.career.SITES.Plot+Vector2(0,7),false)
    w.career.target="Garage"
    w.gps=true
    w.tell("Цэс → Гарааш • Морь унаад сум руу явна уу")

func start_walk(point:Vector2,horse:bool) -> void:
    var rider=w.rider
    rider.position=w.ground(point)+Vector3.UP*0.35
    rider.velocity=Vector3.ZERO
    rider.set_walking(true)
    if rider.mounted!=horse: rider.mount()
    w.terrain.vehicle=rider
    w.terrain.update_chunks(rider.position)
    w.get_node("VehicleRecovery").process_mode=Node.PROCESS_MODE_DISABLED

func save(cfg:ConfigFile) -> void:
    cfg.set_value("supplies","locks",locks)
    cfg.set_value("supplies","place",place.duplicate())
    cfg.set_value("supplies","litres",litres.duplicate())
    if mode=="": return
    cfg.set_value("journey","cargo",cargo)
    cfg.set_value("journey","cargo_day",cargo_day)
    cfg.set_value("journey","relief",relief)
    cfg.set_value("journey","relief_day",relief_day)
    cfg.set_value("journey","delivery",delivery)
    cfg.set_value("journey","paid_day",paid_day)
    cfg.set_value("journey","completed_runs",completed_runs)
    cfg.set_value("journey","valley",w.career.SITES.Plot.y>10000)
    cfg.set_value("journey","mode",mode)
    cfg.set_value("journey","walking",w.rider.walking)
    cfg.set_value("journey","horse",w.rider.mounted)
    var p:Vector3=w.rider_home if w.household.inside else w.rider.position
    cfg.set_value("journey","location",Vector2(p.x,p.z))

func restore(cfg:ConfigFile) -> void:
    var mask=cfg.get_value("supplies","locks",0)
    locks=(mask & w.career.data.fleet & 127) if mask is int else 0
    var at=cfg.get_value("supplies","place",[])
    var fuel=cfg.get_value("supplies","litres",[])
    place=[NONE,NONE]
    litres=[0.0,0.0]
    if at is Array and fuel is Array and at.size()==2 and fuel.size()==2:
        for i in 2:
            if not at[i] is int or at[i]<BARN or at[i]>=w.career.FLEET.size(): continue
            if at[i]>=0 and not (w.career.data.fleet & (1<<at[i])): continue
            if at[i]==HAND and HAND in place: continue
            if not fuel[i] is float or not is_finite(fuel[i]): continue
            place[i]=at[i]
            litres[i]=clampf(fuel[i],0,CAP[i])
    if mode=="": return
    can_save=cfg.get_value("journey","mode","")==mode
    if not can_save: return
    var stamp=cfg.get_value("journey","cargo_day",-1)
    cargo_day=stamp if stamp is int else -1
    cargo=mode=="career" and cfg.get_value("journey","cargo",false)==true
    if cargo: cargo_target()
    delivery=cfg.get_value("journey","delivery",false)==true
    var paid=cfg.get_value("journey","paid_day",-1)
    paid_day=paid if paid is int else -1
    var runs = cfg.get_value("journey","completed_runs",0)
    completed_runs = clampi(runs,0,1000000) if runs is int else 0
    var last = cfg.get_value("journey","relief_day",-1)
    relief_day = last if last is int else -1
    var destination = cfg.get_value("journey","relief","")
    relief = destination if destination is String and destination in RELIEF_PAY and mode=="career" else ""
    if relief!="": w.household.at(relief)
    elif delivery: w.household.at("Town")
    var v=w.vehicle
    if mode=="free": w.career.data.fleet=127
    if v.parked: v.parking_pose=v.global_transform
    if cfg.get_value("journey","walking",false) or not owns_car():
        var p=cfg.get_value("journey","location",null)
        if not p is Vector2 or not p.is_finite() or absf(p.x)>9994 or p.y< -9994 or p.y>15994:
            p=w.career.SITES.Plot+Vector2(0,7)
        start_walk(p,cfg.get_value("journey","horse",false)==true)
    else:
        if w.rider.mounted: w.rider.mount()
        w.rider.set_walking(false)
        w.terrain.vehicle=v
        w.get_node("VehicleRecovery").process_mode=Node.PROCESS_MODE_INHERIT

func owns_car() -> bool:
    return bool(w.career.data.fleet & (1<<w.career.data.model))

func near_car() -> bool:
    return owns_car() and w.actor().position.distance_to(w.vehicle.position)<5 and w.vehicle.linear_velocity.length()<0.5

func near_barn() -> bool:
    return w.household.s.Barn and w.actor().position.distance_to(w.buildings.Barn.position)<12

func describe(i:int) -> String:
    var where:String={NONE:"Авах",BARN:"Амбаар",HAND:"Гарт"}.get(place[i],"")
    if place[i]>=0: where=w.career.FLEET[place[i]]
    return "%d L • %s • %.1f L"%[CAP[i],where,litres[i]]

func use(i:int,action:String) -> String:
    if i not in [0,1] or w.household.inside: return "Гадаа гарна уу"
    var model:int=w.career.data.model
    var car=w.vehicle
    var carried:bool=place[i]==HAND or (place[i]==model and near_car())
    if w.actor_speed()>0.5: return "Зогсоно уу"
    if action in ["buy","fill"]:
        if not w.household.at("Fuel"): return "ШТС • GPS"
        if car.motor.running and near_car(): return "Хөдөлгүүрийг унтраана уу"
    match action:
        "buy":
            if place[i]!=NONE: return "Савтай байна"
            if HAND in place: return "Гараа суллана уу"
            if not w.career.pay(COST[i]): return "Мөнгө хүрэхгүй"
            place[i]=HAND
        "hand":
            if HAND in place: return "Гараа суллана уу"
            if place[i]==BARN:
                if not near_barn(): return "Амбаартаа очно уу"
            elif place[i]!=model or not near_car(): return "Машиндаа ойртоно уу"
            place[i]=HAND
        "load":
            if place[i]!=HAND or not near_car() or model==5: return "Саваа бариад машиндаа ойртоно уу"
            place[i]=model
        "store":
            if not carried or not near_barn(): return "Саваа амбаарт авчирна уу"
            place[i]=BARN
        "fill":
            if not carried: return "Саваа авчирна уу"
            var needed:float=CAP[i]-litres[i]
            if needed<=0.001: return "Сав дүүрэн"
            var price:=ceili(needed*w.household.fuel_price()/20.0)
            if not w.career.pay(price): return "₮%d хэрэгтэй"%price
            litres[i]=float(CAP[i])
            return "Дүүргэлээ • ₮%d"%price
        "pour":
            if not near_car() or not carried or car.motor.running: return "Зогссон машин • Мотор унтраа"
            var amount:=minf(litres[i],car.condition.CAPACITY-car.condition.fuel)
            if amount<=0: return "Сав хоосон эсвэл банк дүүрэн"
            car.condition.refuel(amount)
            litres[i]-=amount
            return "Машинд %.1f L хийлээ"%amount
        _: return ""
    lift_time=0.44
    return describe(i)

func update() -> void:
    lift_time=maxf(0,lift_time-w.get_process_delta_time())
    var payload:=(80.0 if relief!="" else 0.0)+(120.0 if cargo else 0.0)
    for i in 2:
        var node:=crates[i]
        var slot:int=place[i]
        var loaded:bool=slot==w.career.data.model
        if loaded: payload+=2+i+litres[i]*0.8
        node.visible=false
        if slot==BARN and w.household.s.Barn:
            node.position=w.buildings.Barn.position+Vector3(1.95+i*0.58,0,3.96)
            node.rotation=Vector3.ZERO
        elif slot==HAND and w.rider.walking and not w.rider.first_person and not w.household.inside:
            node.global_transform=w.rider.body.global_transform*Transform3D(Basis.IDENTITY,Vector3(0.47,0.255-0.22*lift_time/0.44,-0.24))
        elif loaded and slot==6:
            node.global_transform=w.vehicle.global_transform*Transform3D(Basis.IDENTITY,Vector3(-0.59+i*0.5,0.695+sin(PI*lift_time/0.44)*0.48,-1.99-lift_time*2.35))
        else: continue
        node.scale=Vector3.ONE*(1.22 if i else 1.0)
        node.visible=true
    if not is_equal_approx(w.vehicle.mass,base_mass+payload): w.vehicle.mass=base_mass+payload

func ride_route() -> String:
    if not w.rider.mounted or not w.rider.walking or w.household.inside: return "Мориндоо мордоно уу"
    if w.online.connected or w.following: return "Онлайн эсвэл мал тууж байх үед зам товчлохгүй"
    var to_town:bool=w.household.near("Plot",32)
    if not to_town and not w.household.near("Town",55): return "Гэр эсвэл суманд очно уу"
    var goal:Vector2=w.career.SITES.Town+Vector2(-6,8) if to_town else w.career.SITES.Plot+Vector2(0,7)
    var next:Vector3=w.ground(goal)+Vector3.UP*0.35
    w.terrain.update_chunks(next)
    w.rider.velocity=Vector3.ZERO
    w.rider.position=next
    w.rider.reset_physics_interpolation()
    w.life.clock+=20.0
    w.household.at("Town" if to_town else "Plot")
    return "Сумын төв • 2 цаг" if to_town else "Гэр • 2 цаг"

func context() -> String:
    if w.ikhtamir:
        if w.ikhtamir.at_pump(): return "DemoFuel"
        var service:String=w.ikhtamir.foot_service()
        if service!="": return service
    if w.household.inside: return "Horse"
    if w.rider.mounted and (w.household.near("Plot",32) or w.household.near("Town",55)): return "Ride"
    if w.household.near("Fuel",10) or near_barn(): return "Supplies"
    if w.household.near("Garage",10): return "Garage"
    if mode=="career" and (w.household.near("Town",12) or w.household.near("Plot",10)) and paid_day!=w.household.day(): return "Milk run"
    if w.rider.walking and near_car(): return "Key"
    return ""

func switch_lock() -> String:
    if not near_car() or not w.rider.walking or w.household.inside: return "Машиндаа ойртоно уу"
    var bit:int=1<<w.career.data.model
    locks^=bit
    return "Түгжлээ" if locks & bit else "Тайлагдлаа"

func locked() -> bool:
    return bool(locks & (1<<w.career.data.model))

func cargo_target() -> String:
    var name_:String=STOPS[int(cargo)]
    var key:="Архангай · "+name_
    for site in Atlas.DATA["Архангай"][1]:
        if site[0]==name_:
            w.career.SITES[key]=Atlas.locate(site)
            w.household.at(key)
            return key
    return ""

func freight() -> String:
    if mode!="career" or cargo_day==w.household.day(): return "Өнөөдрийн тээвэр дууссан"
    if not owns_car() or w.career.data.model==5 or w.rider.walking or w.actor_speed()>0.5:
        return "Ачаа авах, өгөхдөө машинаа зогсооно уу"
    var key:=cargo_target()
    if key=="" or not w.household.near(key): return "GPS • "+key
    if not cargo:
        cargo=true
        return "120 кг өвс → "+cargo_target()
    cargo=false
    cargo_day=w.household.day()
    completed_runs+=1
    w.life.cash+=4500
    return "Өвс хүргэлээ • +₮4500"
