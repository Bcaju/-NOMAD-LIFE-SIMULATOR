extends RefCounted
# Offline game currency. No external payments, passwords or real bank data.
const START_BALANCE:=10000
const TANK_CAPACITY:=60000
const HOME_CAPACITY:=120000
const CAN_LIMIT:=4
const FUEL_PRICE_PER_L:=120 # fictional gameplay price, not a real pump price
const MAX_BALANCE:=1000000000
const CALLSIGNS: Array[String]=["Nomad","Steppe","Trail"]
const CATALOG: Dictionary={
    "pine":{"name":"Pine","color":"#315b58","price":0,"resale":0},
    "sand":{"name":"Sand","color":"#b49a67","price":6500,"resale":4550},
    "slate":{"name":"Slate","color":"#526a87","price":9000,"resale":6300}}
const EDITIONS: Array[String]=["pine","sand","slate"]
const FLEET: Dictionary={"trail":{"name":"Trail Pro","price":0,"color":"#315b58","mass":1540,"drive":"4x4"},"khangai":{"name":"Khangai 80","price":8500,"color":"#6a6d53","mass":2070,"drive":"4x4"},"steppe":{"name":"Steppe Hatch","price":4500,"color":"#b2b9c3","mass":1320,"drive":"FWD"}}
const MODELS: Array[String]=["trail","khangai","steppe"]
var fleet_owned: Array[String]=["trail"]
var active_model: String="trail"
var fleet_tanks: Dictionary={"trail":25000,"khangai":20000,"steppe":20000}
var fleet_condition: Dictionary={"trail":100,"khangai":100,"steppe":100}
var food:=2
var tea:=2
var rest_level:=85
var hunger:=80
var warmth:=70
var wallet:=START_BALANCE
var savings:=0
var callsign: String="Nomad"
var profile_id: String=""
var owned: Array[String]=["pine"]
var active: String="pine"
var deliveries:=0
var herd_contracts:=0
var ledger: Array[Dictionary]=[]
var save_path: String=""
var notice: String=""
var save_ok:=true
var fuel_ml:=25000
var cans20:=0
var cans40:=0
var home_ml:=0
var fuel_fraction:=0.0
var checkpoint_elapsed:=0.0
var fuel_dirty:=false
# Basis-point battery, virtual satellite hardware. No real service or payment.
var phone_charge:=10000
var satellite_car:=false
var satellite_home:=false
const SAT_CAR_PRICE:=1800
const SAT_HOME_PRICE:=2400

func initialize(path: String="") -> void:
    save_path=path
    profile_id="NM-%08X"%randi()
    ledger=[{"label":"Starting funds","amount":START_BALANCE,"account":"Wallet"}]
    if path!="" and FileAccess.file_exists(path):
        load_state()
    elif path!="":
        persist()

func snapshot() -> Dictionary:
    return {"wallet":wallet,"savings":savings,"callsign":callsign,"profile_id":profile_id,"owned":owned.duplicate(),"active":active,"deliveries":deliveries,"herd_contracts":herd_contracts,"ledger":ledger.duplicate(true),"fuel_ml":fuel_ml,"cans20":cans20,"cans40":cans40,"home_ml":home_ml,"fleet_owned":fleet_owned.duplicate(),"active_model":active_model,"fleet_tanks":fleet_tanks.duplicate(),"fleet_condition":fleet_condition.duplicate(),"food":food,"tea":tea,"rest_level":rest_level,"hunger":hunger,"warmth":warmth,"phone_charge":phone_charge,"satellite_car":satellite_car,"satellite_home":satellite_home}

func restore(data: Dictionary) -> void:
    wallet=int(data.wallet)
    savings=int(data.savings)
    callsign=String(data.callsign)
    profile_id=String(data.profile_id)
    owned.assign(data.owned)
    active=String(data.active)
    deliveries=int(data.deliveries)
    herd_contracts=int(data.herd_contracts)
    ledger.assign(data.ledger)
    fuel_ml=int(data.fuel_ml)
    cans20=int(data.cans20)
    cans40=int(data.cans40)
    home_ml=int(data.home_ml)
    fleet_owned.assign(data.fleet_owned)
    active_model=String(data.active_model)
    fleet_tanks=data.fleet_tanks.duplicate()
    fleet_condition=data.fleet_condition.duplicate()
    food=int(data.food)
    tea=int(data.tea)
    rest_level=int(data.rest_level)
    hunger=int(data.hunger)
    warmth=int(data.warmth)
    phone_charge=int(data.phone_charge)
    satellite_car=bool(data.satellite_car)
    satellite_home=bool(data.satellite_home)

func valid_data(raw: Variant) -> bool:
    if not raw is Dictionary: return false
    if not raw.get("phone_charge") is int or raw.phone_charge<0 or raw.phone_charge>10000: return false
    if not raw.get("satellite_car") is bool or not raw.get("satellite_home") is bool: return false
    if not raw.get("fleet_owned") is Array or not raw.get("active_model") is String or not raw.get("fleet_tanks") is Dictionary or not raw.get("fleet_condition") is Dictionary: return false
    if not "trail" in raw.fleet_owned or not raw.active_model in raw.fleet_owned or raw.fleet_owned.size()>3: return false
    var checked_models: Array[String]=[]
    for k in raw.fleet_owned:
        if not k is String or k not in MODELS or k in checked_models: return false
        checked_models.append(k)
    for k in MODELS:
        if not raw.fleet_tanks.get(k) is int or raw.fleet_tanks[k]<0 or raw.fleet_tanks[k]>TANK_CAPACITY: return false
        if not raw.fleet_condition.get(k) is int or raw.fleet_condition[k]<0 or raw.fleet_condition[k]>100: return false
    for k in ["food","tea","rest_level","hunger","warmth"]:
        if not raw.get(k) is int or raw[k]<0 or raw[k]>(20 if k in ["food","tea"] else 100): return false
    for key in ["fuel_ml","cans20","cans40","home_ml"]:
        if not raw.get(key) is int or raw[key]<0: return false
    if raw.fuel_ml>TANK_CAPACITY or raw.cans20+raw.cans40>CAN_LIMIT or raw.home_ml>HOME_CAPACITY: return false
    for key in ["wallet","savings","deliveries","herd_contracts"]:
        var v: Variant=raw.get(key)
        if not v is int or v<0 or v>MAX_BALANCE: return false
    if not raw.get("callsign") in CALLSIGNS: return false
    if not raw.get("profile_id") is String or String(raw.profile_id).length()!=11 or not String(raw.profile_id).begins_with("NM-"): return false
    if not raw.get("owned") is Array or not raw.get("active") is String: return false
    if not "pine" in raw.owned or raw.owned.size()>EDITIONS.size() or not raw.active in raw.owned: return false
    var unique: Array[String]=[]
    for key in raw.owned:
        if not key is String or not key in EDITIONS or key in unique: return false
        unique.append(key)
    if not raw.get("ledger") is Array or raw.ledger.size()>32: return false
    for entry in raw.ledger:
        if not entry is Dictionary or not entry.get("label") is String or String(entry.label).length()>40 or not entry.get("amount") is int or absi(entry.amount)>MAX_BALANCE or not entry.get("account") in ["Wallet","Savings"]: return false
    return true

func load_state() -> bool:
    if save_path=="": return false
    var cfg:=ConfigFile.new()
    if cfg.load(save_path)!=OK or cfg.get_value("profile","schema",0)!=1:
        save_ok=false
        notice="Profile save unreadable; changes disabled"
        return false
    var raw: Variant=cfg.get_value("profile","state",null)
    # Migration from the old 2.7 save; never reset existing money or ownership.
    if raw is Dictionary and not raw.has("fuel_ml") and not raw.has("cans20") and not raw.has("cans40") and not raw.has("home_ml"):
        raw["fuel_ml"]=25000
        raw["cans20"]=0
        raw["cans40"]=0
        raw["home_ml"]=0
    if raw is Dictionary and not raw.has("fleet_owned"):
        for k in ["fleet_owned","active_model","fleet_tanks","fleet_condition","food","tea","rest_level","hunger","warmth"]:
            if not raw.has(k): raw[k]=snapshot()[k]
    if raw is Dictionary:
        for k in ["phone_charge","satellite_car","satellite_home"]:
            if not raw.has(k): raw[k]=snapshot()[k]
    if not valid_data(raw):
        save_ok=false
        notice="Profile save invalid; changes disabled"
        return false
    restore(raw)
    save_ok=true
    return true

func persist() -> bool:
    if not save_ok: return false
    if save_path=="":
        fuel_dirty=false
        return true
    var cfg:=ConfigFile.new()
    cfg.set_value("profile","schema",1)
    cfg.set_value("profile","state",snapshot())
    var temp: String=save_path+".tmp"
    if cfg.save(temp)!=OK: return false
    var result:=DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(save_path))
    if result!=OK:
        DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
        return false
    fuel_dirty=false
    return true

func commit(before: Dictionary,success: String) -> bool:
    if not persist():
        restore(before)
        notice="Save unavailable; no changes made"
        return false
    notice=success
    return true

func record(label: String,amount: int,account: String="Wallet") -> void:
    ledger.push_front({"label":label,"amount":amount,"account":account})
    while ledger.size()>32: ledger.pop_back()

func transfer(amount: int,to_savings: bool) -> bool:
    if amount<=0 or amount>MAX_BALANCE:
        notice="Choose a valid amount"
        return false
    if (wallet if to_savings else savings)<amount:
        notice="Insufficient funds"
        return false
    if (savings if to_savings else wallet)>MAX_BALANCE-amount:
        notice="Balance limit reached"
        return false
    var before:=snapshot()
    if to_savings:
        wallet-=amount
        savings+=amount
        record("To savings",-amount,"Wallet")
    else:
        savings-=amount
        wallet+=amount
        record("From savings",amount,"Wallet")
    return commit(before,"Transfer completed")

func set_callsign(value: String) -> bool:
    if not value in CALLSIGNS: return false
    var before:=snapshot()
    callsign=value
    return commit(before,"Callsign saved")

func buy(key: String) -> bool:
    if not key in EDITIONS or key in owned:
        notice="Already owned or unavailable"
        return false
    var price: int=CATALOG[key].price
    if wallet<price:
        notice="Insufficient wallet balance"
        return false
    var before:=snapshot()
    wallet-=price
    owned.append(key)
    record("Bought "+CATALOG[key].name,-price)
    return commit(before,"Edition purchased")

func activate(key: String) -> bool:
    if not key in owned:
        notice="Purchase this edition first"
        return false
    var before:=snapshot()
    active=key
    return commit(before,"Vehicle edition selected")

func sell(key: String) -> bool:
    if not key in owned or key=="pine" or key==active:
        notice="Keep starter; switch before selling"
        return false
    var price: int=CATALOG[key].resale
    if wallet>MAX_BALANCE-price:
        notice="Balance limit reached"
        return false
    var before:=snapshot()
    owned.erase(key)
    wallet+=price
    record("Sold "+CATALOG[key].name,price)
    return commit(before,"Edition sold")

func reward(kind: String) -> bool:
    if not kind in ["delivery","herd"]: return false
    var money:=1800 if kind=="delivery" else 2400
    if wallet>MAX_BALANCE-money:
        notice="Balance limit reached"
        return false
    var before:=snapshot()
    if kind=="delivery": deliveries+=1
    else: herd_contracts+=1
    wallet+=money
    record("Delivery contract" if kind=="delivery" else "Herding contract",money)
    return commit(before,"Contract paid")


func buy_can(litres: int) -> bool:
    if litres not in [20,40] or cans20+cans40>=CAN_LIMIT:
        notice="Cargo can limit reached"
        return false
    var cost:=litres*FUEL_PRICE_PER_L
    if wallet<cost:
        notice="Insufficient funds"
        return false
    var before:=snapshot()
    wallet-=cost
    if litres==20: cans20+=1
    else: cans40+=1
    record("Fuel can %d L"%litres,-cost)
    return commit(before,"Fuel can loaded")

func unload_cans() -> bool:
    var total: int=(cans20*20+cans40*40)*1000
    if total==0 or home_ml+total>HOME_CAPACITY:
        notice="No cans or home storage full"
        return false
    var before:=snapshot()
    home_ml+=total
    cans20=0
    cans40=0
    return commit(before,"Fuel stored at camp")

func refill() -> bool:
    var transfer_ml:=mini(home_ml,TANK_CAPACITY-fuel_ml)
    if transfer_ml<=0:
        notice="Tank full or camp stock empty"
        return false
    var before:=snapshot()
    home_ml-=transfer_ml
    fuel_ml+=transfer_ml
    return commit(before,"Tank refilled from home stock")

func burn(dt: float,throttle: float,rpm: float,low_range: bool) -> void:
    if fuel_ml<=0 or dt<=0.0: return
    # Approximate diesel-like idle + engine load burn, millilitres per second.
    var ml_per_second:=0.28+clampf(absf(throttle),0,1)*(1.9+clampf(rpm/4600.0,0,1)*2.1)
    if low_range: ml_per_second*=1.25
    if active_model=="steppe": ml_per_second*=0.62
    elif active_model=="khangai": ml_per_second*=1.23
    fuel_fraction+=dt*ml_per_second
    var used:=mini(fuel_ml,floori(fuel_fraction))
    if used>0:
        fuel_ml-=used
        fuel_fraction-=used
        fuel_dirty=true

func checkpoint(dt: float) -> void:
    checkpoint_elapsed+=dt
    if checkpoint_elapsed>=10.0 and fuel_dirty:
        checkpoint_elapsed=0.0
        if persist(): fuel_dirty=false
        else: notice="Fuel checkpoint failed; retrying"

func buy_model(key: String) -> bool:
    if key not in MODELS or key in fleet_owned:
        notice="Model already owned or unavailable"
        return false
    var cost: int=FLEET[key].price
    if wallet<cost:
        notice="Insufficient funds"
        return false
    var before:=snapshot()
    wallet-=cost
    fleet_owned.append(key)
    record("Bought "+FLEET[key].name,-cost)
    return commit(before,"Vehicle added to garage")

func activate_model(key: String) -> bool:
    if key not in fleet_owned:
        notice="Purchase vehicle first"
        return false
    if key==active_model: return true
    var before:=snapshot()
    fleet_tanks[active_model]=fuel_ml
    active_model=key
    fuel_ml=fleet_tanks[key]
    fuel_fraction=0
    return commit(before,"Vehicle selected")

func use_condition(damage: int) -> void:
    if damage<=0: return
    fleet_condition[active_model]=maxi(0,fleet_condition[active_model]-damage)
    fuel_dirty=true

func repair() -> bool:
    var condition: int=fleet_condition[active_model]
    if condition>=100:
        notice="Vehicle already serviced"
        return false
    var cost: int=(100-condition)*15
    if wallet<cost:
        notice="Insufficient funds"
        return false
    var before:=snapshot()
    wallet-=cost
    fleet_condition[active_model]=100
    record("Workshop service",-cost)
    return commit(before,"Vehicle serviced")

func buy_supplies(item: String) -> bool:
    if item not in ["food","tea"]: return false
    var cost:=350 if item=="food" else 150
    if wallet<cost or (food if item=="food" else tea)>=20:
        notice="Not enough money or storage full"
        return false
    var before:=snapshot()
    wallet-=cost
    if item=="food": food+=1
    else: tea+=1
    record("Bought "+item,-cost)
    return commit(before,"Supplies purchased")

func home_action(key: String) -> bool:
    var before:=snapshot()
    match key:
        "eat":
            if food<=0 or hunger>=100:
                notice="No food or already full"
                return false
            food-=1
            hunger=mini(100,hunger+32)
        "tea":
            if tea<=0 or warmth>=100:
                notice="No tea or already warm"
                return false
            tea-=1
            warmth=mini(100,warmth+35)
        "rest":
            if rest_level>=100:
                notice="Already rested"
                return false
            rest_level=100
            hunger=maxi(0,hunger-10)
        _: return false
    return commit(before,"Camp action completed")


func buy_satellite(at_home: bool) -> bool:
    if satellite_home if at_home else satellite_car:
        notice="Terminal already purchased"
        return false
    var price:=SAT_HOME_PRICE if at_home else SAT_CAR_PRICE
    if wallet<price:
        notice="Insufficient virtual funds"
        return false
    var before:=snapshot()
    wallet-=price
    if at_home: satellite_home=true
    else: satellite_car=true
    record("Home satellite" if at_home else "Car satellite",-price)
    return commit(before,"Satellite terminal installed")
