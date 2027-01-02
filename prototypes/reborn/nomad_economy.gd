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

func initialize(path: String="") -> void:
    save_path=path
    profile_id="NM-%08X"%randi()
    ledger=[{"label":"Starting funds","amount":START_BALANCE,"account":"Wallet"}]
    if path!="" and FileAccess.file_exists(path):
        load_state()
    elif path!="":
        persist()

func snapshot() -> Dictionary:
    return {"wallet":wallet,"savings":savings,"callsign":callsign,"profile_id":profile_id,"owned":owned.duplicate(),"active":active,"deliveries":deliveries,"herd_contracts":herd_contracts,"ledger":ledger.duplicate(true),"fuel_ml":fuel_ml,"cans20":cans20,"cans40":cans40,"home_ml":home_ml}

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

func valid_data(raw: Variant) -> bool:
    if not raw is Dictionary: return false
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
