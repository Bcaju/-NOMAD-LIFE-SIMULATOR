extends RefCounted
# Original Nomad field OS: all actions affect the actual shared game state.
var ui: Control
var world: Node3D
var amount:=1000
var to_savings:=true
const WHITE:=Color("#f2f6f0")
const SOFT:=Color("#b9cecb")
const TEAL:=Color("#70e2c2")
const AMBER:=Color("#ffd08a")

func setup(control: Control,owner_world: Node3D) -> void:
    ui=control
    world=owner_world

func btn(key: String) -> Rect2:
    return ui.phone_device.app_button(key)

func money(value: int) -> String:
    var raw:=str(absi(value))
    var s: String=""
    for i in range(raw.length()):
        if i>0 and (raw.length()-i)%3==0: s+=" "
        s+=raw[i]
    return ("-" if value<0 else "")+s+" MNT"

func press(page: String,p: Vector2) -> bool:
    var eco: RefCounted=world.economy
    if page=="home":
        if btn("APP_CAMP").has_point(p):
            ui.phone_page="camp"
            return true
        for key in ["MAP","VEHICLE","BANK","MARKET","WORK","PROFILE"]:
            if btn("APP_"+key).has_point(p):
                ui.phone_page=key.to_lower()
                return true
    elif page=="bank":
        if btn("TO_SAVINGS").has_point(p): to_savings=true
        elif btn("FROM_SAVINGS").has_point(p): to_savings=false
        elif btn("TRANSFER").has_point(p): eco.transfer(amount,to_savings)
        else:
            for value in [500,1000,2500]:
                if btn("AMOUNT_"+str(value)).has_point(p): amount=value
        return true
    elif page=="market":
        if btn("FLEET_PAGE").has_point(p):
            ui.phone_page="fleet"
            return true
        for key in eco.EDITIONS:
            if key not in eco.owned and btn("BUY_"+key).has_point(p):
                eco.buy(key)
                return true
            if key in eco.owned and key!=eco.active and btn("USE_"+key).has_point(p):
                world.select_vehicle_edition(key)
                return true
            if key in eco.owned and key!=eco.active and key!="pine" and btn("SELL_"+key).has_point(p):
                eco.sell(key)
                return true
        return true
    elif page=="work":
        var jobs: Node3D=world.activities
        if jobs.kind=="":
            if btn("DELIVERY").has_point(p): jobs.start_contract("delivery")
            elif btn("HERD").has_point(p): jobs.start_contract("herd")
            else: return true
            ui.phone_map.set_waypoint(jobs.target())
        elif btn("ADVANCE").has_point(p):
            var previous: Vector2=jobs.target()
            if jobs.advance():
                if jobs.kind!="":
                    ui.phone_map.set_waypoint(jobs.target())
                elif ui.phone_map.has_waypoint and ui.phone_map.waypoint.distance_to(previous)<1.0:
                    ui.phone_map.has_waypoint=false
                world.notify(jobs.notice)
        elif btn("NAV").has_point(p):
            ui.phone_map.set_waypoint(jobs.target())
            ui.phone_page="map"
        elif btn("CANCEL_JOB").has_point(p):
            if ui.phone_map.has_waypoint and ui.phone_map.waypoint.distance_to(jobs.target())<1.0:
                ui.phone_map.has_waypoint=false
            jobs.cancel()
        return true
    elif page=="fleet":
        if btn("PAINT_PAGE").has_point(p):
            ui.phone_page="market"
            return true
        for model_key in eco.MODELS:
            if btn("MODEL_"+model_key).has_point(p):
                if model_key in eco.fleet_owned: world.select_fleet(model_key)
                else: eco.buy_model(model_key)
                return true
        return true
    elif page=="camp":
        if btn("LIFE_PAGE").has_point(p):
            ui.phone_page="life"
            return true
        if btn("SERVICE_PAGE").has_point(p):
            ui.phone_page="service"
            return true
        var camp: Node3D=world.camp
        if btn("CAMP_NAV").has_point(p):
            ui.phone_map.set_waypoint(camp.home)
            ui.phone_page="map"
        elif btn("SUM_NAV").has_point(p):
            ui.phone_map.set_waypoint(camp.sum_center)
            ui.phone_page="map"
        elif btn("BUY_20").has_point(p): camp.purchase(20)
        elif btn("BUY_40").has_point(p): camp.purchase(40)
        elif btn("UNLOAD").has_point(p): camp.unload()
        elif btn("REFILL").has_point(p): camp.refill()
        return true
    elif page=="life":
        if btn("CAMP_PAGE").has_point(p): ui.phone_page="camp"
        elif btn("GER_DOOR").has_point(p):
            if world.camp.ger_entry(): ui.close_menu()
        elif btn("EAT").has_point(p): world.camp.home_activity("eat")
        elif btn("DRINK").has_point(p): world.camp.home_activity("tea")
        elif btn("REST").has_point(p): world.camp.home_activity("rest")
        return true
    elif page=="service":
        if btn("CAMP_PAGE").has_point(p): ui.phone_page="camp"
        elif btn("FOOD").has_point(p): world.camp.buy_food("food")
        elif btn("TEA").has_point(p): world.camp.buy_food("tea")
        elif btn("REPAIR").has_point(p): world.camp.service_vehicle()
        elif btn("WORKSHOP_NAV").has_point(p):
            ui.phone_map.set_waypoint(world.camp.workshop_point)
            ui.phone_page="map"
        return true
    elif page=="profile":
        if btn("AUTH_GOOGLE").has_point(p): world.account_ui.open_mode("google")
        elif btn("AUTH_PHONE").has_point(p): world.account_ui.open_mode("phone")
        elif btn("AUTH_LOGOUT").has_point(p): world.account_ui.sign_out()
        for key in eco.CALLSIGNS:
            if btn("NAME_"+key).has_point(p): eco.set_callsign(key)
        return true
    return false

func app_icon(key: String,c: Vector2) -> void:
    var line:=TEAL
    match key:
        "MAP":
            ui.path([[-15,-10],[-6,-14],[5,-9],[15,-14],[15,11],[5,15],[-6,10],[-15,14],[-15,-10]],c,1.0,line)
            ui.path([[-6,-14],[-6,10],[5,15],[5,-9]],c,1.0,line)
        "VEHICLE": ui.ico("F",c,1.3,line)
        "BANK":
            ui.path([[-16,-7],[0,-16],[16,-7],[-16,-7]],c,1.0,line,true)
            for x in [-11,-4,4,11]:
                ui.draw_line(c+Vector2(x,-4),c+Vector2(x,10),line,2.5,true)
            ui.draw_line(c+Vector2(-16,13),c+Vector2(16,13),line,2.8,true)
        "MARKET":
            ui.path([[-15,-6],[-12,-14],[12,-14],[15,-6],[13,0],[-13,0],[-15,-6]],c,1.0,line)
            ui.path([[-12,0],[-12,14],[12,14],[12,0]],c,1.0,line)
            ui.path([[-4,14],[-4,6],[4,6],[4,14]],c,1.0,line)
        "WORK":
            ui.path([[-15,-8],[15,-8],[15,13],[-15,13]],c,1.0,line,true)
            ui.path([[-6,-8],[-6,-14],[6,-14],[6,-8]],c,1.0,line)
            ui.draw_line(c+Vector2(-15,1),c+Vector2(15,1),line,2.0,true)
        "PROFILE":
            ui.draw_arc(c+Vector2(0,-7),7,0,TAU,24,line,2.4,true)
            ui.draw_arc(c+Vector2(0,16),15,PI,TAU,24,line,2.4,true)

