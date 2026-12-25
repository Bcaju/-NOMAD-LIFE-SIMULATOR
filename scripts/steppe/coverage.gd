extends RefCounted

# Prices and radii are game balance values for the compressed Steppe map.
const KIT:=12000
const FEE:=1500
const MONTH:=30*240
const PACKED:=0
const CAR:=1
const HOME:=2
const RADII:={"Town":88.0,"Aimag":180.0,"Capital":260.0}
const OFFLINE:="Сүлжээгүй"
var w
var s:Dictionary
var last_clock:=0.0

func _init(world) -> void:
    w=world
    s=w.household.s
    last_clock=w.life.clock
    w.vehicle.loaded.connect(reset_time)

func reset_time(_cfg:ConfigFile) -> void:
    last_clock=w.life.clock

func point() -> Vector2:
    if w.household.inside: return w.career.SITES.Plot
    var pos:Vector3=w.actor().position
    return Vector2(pos.x,pos.z)

func cell(p:Vector2) -> int:
    for site in RADII:
        var fraction:=p.distance_to(w.career.SITES[site])/float(RADII[site])
        if fraction<=1: return clampi(4-floori(fraction*4),1,4)
    # Sample ground, never player Y (jumping and the raised ger interior are not peaks).
    var altitude:float=w.terrain.terrain_height(p.x,p.y)
    if altitude>=105: return 2
    if altitude<18: return 0
    var mean:=0.0
    for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
        var q:Vector2=p+d*96
        mean+=w.terrain.terrain_height(q.x,q.y)*0.25
    return 1 if altitude-mean>=6 else 0

func vehicle_here() -> bool:
    return s.sat_model==w.career.data.model

func range_to_car() -> float:
    var pos:Vector3=w.vehicle.position
    return point().distance_to(Vector2(pos.x,pos.z))

func nearby() -> bool:
    if s.mount==CAR: return vehicle_here() and range_to_car()<=4
    return s.mount==HOME and point().distance_to(w.career.SITES.Plot)<=18

func active() -> bool:
    return s.kit and s.switched and s.until>w.life.clock and (
        (s.mount==HOME and s.power>0) or (s.mount==CAR and vehicle_here() and s.auto_power>0))

func wifi() -> bool:
    if not active(): return false
    if s.mount==CAR: return range_to_car()<=32
    return point().distance_to(w.career.SITES.Plot)<=48

func status() -> String:
    if wifi(): return "Starlink  Wi-Fi"
    var bars:=cell(point())
    return OFFLINE if bars==0 else "4G  "+ "▮".repeat(bars)

func connected() -> bool:
    return wifi() or cell(point())>0

func tick() -> void:
    var now:float=w.life.clock
    var dt:=maxf(0,now-last_clock)
    var used:=clampf(float(s.until)-last_clock,0,dt) if s.switched and s.kit else 0.0
    last_clock=now
    if s.mount==HOME and not w.career.data.camp:
        s.mount=PACKED
        s.switched=false
    if s.mount==HOME: s.power=maxf(0,s.power-used*0.22)
    if s.mount==CAR and vehicle_here():
        s.auto_power=clampf(s.auto_power+(dt*0.65 if w.vehicle.motor.running else 0.0)-used*0.18,0,100)

func link(action:String) -> String:
    tick()
    var plot:Vector2=w.career.SITES.Plot
    if action=="buy":
        if s.kit: return "Төхөөрөмж авсан байна"
        if not w.household.near("Aimag") or w.household.inside: return "Аймгийн төвд очно уу"
        if w.actor_speed()>0.5: return "Эхлээд зогсоно уу"
        if not w.career.pay(KIT): return "Мөнгө хүрэлцэхгүй"
        s.kit=true
        return "Starlink авлаа"
    if not s.kit: return "Эхлээд төхөөрөмж авна уу"
    if action=="pay":
        if s.until>w.life.clock: return "Эрх дуусаагүй байна"
        if not connected(): return "Сүлжээтэй газраас төлнө үү"
        if not w.career.pay(FEE): return "Мөнгө хүрэлцэхгүй"
        s.until=ceili(w.life.clock)+MONTH
        return "30 хоногийн эрх нээгдлээ"
    if action in ["pack","switch"]:
        if not nearby(): return "Төхөөрөмждөө ойртоно уу"
        if action=="switch":
            s.switched=not s.switched
            return "Асаалаа" if s.switched else "Унтраалаа"
        if s.mount==CAR and w.vehicle.linear_velocity.length()>0.5: return "Машинаа зогсооно уу"
        s.mount=PACKED
        s.switched=false
        s.sat_model=-1
        return "Төхөөрөмжөө хураалаа"
    if s.mount!=PACKED: return "Эхлээд хураана уу"
    if action=="home":
        if not w.career.data.camp or point().distance_to(plot)>18: return "Өөрийн барьсан гэрт очно уу"
        s.mount=HOME
    elif action=="car":
        var model:int=w.career.data.model
        if model==5 or not (w.career.data.fleet & (1<<model)): return "Өөрийн машин хэрэгтэй"
        if w.household.inside or range_to_car()>4 or w.vehicle.linear_velocity.length()>0.5: return "Зогссон машиндаа ойртоно уу"
        s.mount=CAR
        s.sat_model=model
    else: return ""
    s.switched=true
    return "Холболоо"
