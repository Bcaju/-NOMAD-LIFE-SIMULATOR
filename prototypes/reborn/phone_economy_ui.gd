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

func rect(x: float,y: float,w: float,h: float) -> Rect2:
    return Rect2(ui.phone_panel().position+Vector2(x,y),Vector2(w,h))

func btn(key: String) -> Rect2:
    match key:
        "FLEET_PAGE": return rect(560,58,139,30)
        "PAINT_PAGE": return rect(560,58,139,30)
        "LIFE_PAGE": return rect(443,58,116,30)
        "SERVICE_PAGE": return rect(566,58,133,30)
        "CAMP_PAGE": return rect(560,58,139,30)
        "GER_DOOR": return rect(139,231,260,37)
        "EAT": return rect(139,279,260,38)
        "DRINK": return rect(417,231,282,37)
        "REST": return rect(417,279,282,38)
        "FOOD": return rect(139,243,260,41)
        "TEA": return rect(139,293,260,41)
        "REPAIR": return rect(417,243,282,41)
        "WORKSHOP_NAV": return rect(417,293,282,41)
        "AUTH_GOOGLE": return rect(139,301,270,35)
        "AUTH_PHONE": return rect(417,301,282,35)
        "AUTH_LOGOUT": return rect(139,349,560,34)
        "APP_CAMP": return rect(139,401,560,33)
        "CAMP_NAV": return rect(139,178,260,34)
        "SUM_NAV": return rect(417,178,282,34)
        "BUY_20": return rect(417,247,135,40)
        "BUY_40": return rect(560,247,139,40)
        "UNLOAD": return rect(139,247,260,40)
        "REFILL": return rect(139,298,260,40)
        "TO_SAVINGS": return rect(139,160,267,34)
        "FROM_SAVINGS": return rect(414,160,285,34)
        "AMOUNT_500": return rect(139,201,98,36)
        "AMOUNT_1000": return rect(245,201,101,36)
        "AMOUNT_2500": return rect(354,201,101,36)
        "TRANSFER": return rect(463,201,236,36)
        "DELIVERY": return rect(139,151,264,44)
        "HERD": return rect(139,303,264,44)
        "ADVANCE": return rect(418,238,281,42)
        "NAV": return rect(418,288,138,37)
        "CANCEL_JOB": return rect(564,288,135,37)
        "NAME_Nomad": return rect(139,234,174,43)
        "NAME_Steppe": return rect(324,234,174,43)
        "NAME_Trail": return rect(509,234,190,43)
    for i in range(6):
        var key2: String=["APP_MAP","APP_VEHICLE","APP_BANK","APP_MARKET","APP_WORK","APP_PROFILE"][i]
        if key==key2:
            return rect(139+(i%3)*188,186+floori(i/3.0)*112,174,100)
    for i in range(world.economy.MODELS.size()):
        var model_key: String=world.economy.MODELS[i]
        if key=="MODEL_"+model_key: return rect(149+i*188,286,154,42)
    for i in range(world.economy.EDITIONS.size()):
        var k: String=world.economy.EDITIONS[i]
        var x:=139+i*188.0
        if key=="BUY_"+k or key=="USE_"+k: return rect(x+10,272,154,38)
        if key=="SELL_"+k: return rect(x+10,318,154,32)
    return Rect2()

func money(value: int) -> String:
    var raw:=str(absi(value))
    var s: String=""
    for i in range(raw.length()):
        if i>0 and (raw.length()-i)%3==0: s+=" "
        s+=raw[i]
    return ("-" if value<0 else "")+s+" MNT"

func text(value: String,p: Vector2,fs: int=13,col: Color=WHITE,center: bool=false) -> void:
    ui.txt(value,p,fs,col,center)

func button(key: String,label: String,active: bool=false) -> void:
    var b:=btn(key)
    ui.plate(b,9,active,true)
    text(label,b.get_center()+Vector2(0,4),13,TEAL if active else WHITE,true)

func card(r: Rect2,active: bool=false) -> void:
    ui.plate(r,12,active,true)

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

func heading(label: String,sub: String="") -> void:
    var p: Vector2=ui.phone_panel().position+Vector2(139,78)
    text(label,p,21,WHITE)
    if sub!="": text(sub,p+Vector2(0,19),11,SOFT)

func feedback(message: String) -> void:
    if message!="": text(message,ui.phone_panel().position+Vector2(139,423),12,AMBER)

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

func draw_home() -> void:
    var e: RefCounted=world.economy
    heading("HELLO, "+e.callsign.to_upper(),"NOMAD FIELD OS  /  Local profile")
    var wallet:=rect(139,109,270,63)
    var work:=rect(417,109,282,63)
    card(wallet,true)
    card(work)
    text("WALLET",wallet.position+Vector2(12,19),11,SOFT)
    text(money(e.wallet),wallet.position+Vector2(12,46),22,TEAL)
    text("CURRENT CONTRACT",work.position+Vector2(12,19),11,SOFT)
    text(world.activities.objective(),work.position+Vector2(12,44),16,WHITE)
    var keys: Array[String]=["MAP","VEHICLE","BANK","MARKET","WORK","PROFILE"]
    var labels: Array[String]=["Maps","Vehicle","Bank","Garage","Contracts","Profile"]
    for i in range(keys.size()):
        var b:=btn("APP_"+keys[i])
        card(b)
        app_icon(keys[i],b.get_center()-Vector2(0,13))
        text(labels[i],b.get_center()+Vector2(0,31),16,WHITE,true)
    button("APP_CAMP","FAMILY CAMP  /  FUEL SUPPLIES")

func draw_bank() -> void:
    var e: RefCounted=world.economy
    heading("NOMAD BANK","Game currency only  /  Offline")
    for i in range(2):
        var b:=rect(139+i*278,105,270 if i==0 else 282,46)
        card(b,i==0)
        text("WALLET" if i==0 else "SAVINGS",b.position+Vector2(11,15),10,SOFT)
        text(money(e.wallet if i==0 else e.savings),b.position+Vector2(11,37),19,TEAL if i==0 else WHITE)
    button("TO_SAVINGS","TO SAVINGS",to_savings)
    button("FROM_SAVINGS","FROM SAVINGS",not to_savings)
    for n in [500,1000,2500]: button("AMOUNT_"+str(n),str(n),n==amount)
    button("TRANSFER","TRANSFER  "+money(amount),true)
    text("RECENT TRANSACTIONS",ui.phone_panel().position+Vector2(139,260),12,SOFT)
    for i in range(mini(4,e.ledger.size())):
        var entry: Dictionary=e.ledger[i]
        var b:=rect(139,269+i*31,560,28)
        card(b)
        text(String(entry.label),b.position+Vector2(10,18),12,WHITE)
        var amount_value: int=entry.amount
        text(("+" if amount_value>0 else "")+money(amount_value),Vector2(b.end.x-86,b.get_center().y+4),12,TEAL if amount_value>0 else AMBER,true)
    feedback(e.notice)

func draw_market() -> void:
    var e: RefCounted=world.economy
    heading("TRAIL GARAGE","Trail paint editions  /  Wallet: "+money(e.wallet))
    button("FLEET_PAGE","VEHICLE FLEET",true)
    for i in range(e.EDITIONS.size()):
        var key: String=e.EDITIONS[i]
        var data: Dictionary=e.CATALOG[key]
        var b:=rect(139+i*188,110,174,252)
        card(b,key==e.active)
        var c:=b.get_center()-Vector2(0,68)
        var color:=Color(data.color)
        # Original compact vehicle silhouette with the purchased in-game paint.
        ui.draw_rect(Rect2(c-Vector2(58,33),Vector2(116,66)),color.darkened(0.63),true)
        ui.draw_colored_polygon(PackedVector2Array([c+Vector2(-47,10),c+Vector2(-47,-6),c+Vector2(-26,-6),c+Vector2(-15,-21),c+Vector2(31,-21),c+Vector2(48,-4),c+Vector2(48,13),c+Vector2(-47,13)]),color)
        ui.draw_colored_polygon(PackedVector2Array([c+Vector2(-21,-8),c+Vector2(-12,-17),c+Vector2(28,-17),c+Vector2(37,-8)]),Color("#d2e5e4"))
        for x in [-29,29]:
            ui.draw_circle(c+Vector2(x,12),11,Color("#121c20"))
            ui.draw_circle(c+Vector2(x,12),5,Color("#a2b0ae"))
        text("TRAIL  "+String(data.name).to_upper(),b.position+Vector2(12,115),15,WHITE)
        text("ACTIVE" if key==e.active else ("OWNED" if key in e.owned else money(data.price)),b.position+Vector2(12,137),13,TEAL if key in e.owned else AMBER)
        if key not in e.owned:
            button("BUY_"+key,"BUY EDITION",true)
        elif key!=e.active:
            button("USE_"+key,"ACTIVATE",true)
            if key!="pine": button("SELL_"+key,"SELL "+str(data.resale))
        else: text("Currently driving",b.position+Vector2(12,185),11,SOFT)
    text("Park while seated to activate a different edition.",ui.phone_panel().position+Vector2(139,388),12,SOFT)
    feedback(e.notice)

func draw_work() -> void:
    var job: Node3D=world.activities
    var eco: RefCounted=world.economy
    heading("CONTRACTS","Complete activities in the valley to earn game currency")
    for i in range(2):
        var b:=rect(139,106+i*152,264,140)
        card(b,job.kind==("delivery" if i==0 else "herd"))
        text("ROAD DELIVERY" if i==0 else "PASTURE HERDING",b.position+Vector2(12,24),15,WHITE)
        text("1 800 MNT" if i==0 else "2 400 MNT",b.position+Vector2(12,44),15,TEAL)
        if job.kind=="":
            button("DELIVERY" if i==0 else "HERD","ACCEPT CONTRACT",true)
        else:
            text("Active" if job.kind==("delivery" if i==0 else "herd") else "Finish active contract first",b.position+Vector2(12,78),12,SOFT)
        text("Pick up cargo · drive · deliver" if i==0 else "Walk · guide 6 sheep · corral",b.position+Vector2(12,124),11,SOFT)
    var b:=rect(418,106,281,241)
    card(b,job.kind!="")
    text("CURRENT ASSIGNMENT",b.position+Vector2(12,22),12,SOFT)
    if job.kind=="":
        text("No active contract",b.position+Vector2(12,53),18,WHITE)
        text("Deliveries completed: "+str(eco.deliveries),b.position+Vector2(12,91),13,SOFT)
        text("Herding completed: "+str(eco.herd_contracts),b.position+Vector2(12,114),13,SOFT)
    else:
        text(job.objective(),b.position+Vector2(12,54),17,TEAL)
        text("Target: %.0f m"%job.player_pos().distance_to(job.target()),b.position+Vector2(12,79),13,WHITE)
        text("Flock in corral: %d / 6"%job.flock_at_corral() if job.kind=="herd" and job.stage==1 else ("Stage %d / 2"%(job.stage+1)),b.position+Vector2(12,101),12,SOFT)
        button("ADVANCE","COLLECT / COMPLETE",true)
        button("NAV","GPS")
        button("CANCEL_JOB","CANCEL")
    feedback(job.notice)

func draw_profile() -> void:
    var e: RefCounted=world.economy
    heading("PLAYER PROFILE","Local identity and progress  /  Offline")
    var b:=rect(139,108,560,93)
    card(b,true)
    ui.draw_circle(b.position+Vector2(47,46),29,Color("#245647"))
    app_icon("PROFILE",b.position+Vector2(47,43))
    text(e.callsign,b.position+Vector2(92,36),22,WHITE)
    text(e.profile_id,b.position+Vector2(92,59),13,TEAL)
    text("LOCAL PROFILE",b.end-Vector2(116,44),12,SOFT,true)
    text("CALLSIGN",ui.phone_panel().position+Vector2(139,225),12,SOFT)
    for k in e.CALLSIGNS: button("NAME_"+k,k.to_upper(),e.callsign==k)
    var online:=rect(139,290,560,116)
    card(online)
    button("AUTH_GOOGLE","GOOGLE SIGN-IN")
    button("AUTH_PHONE","PHONE OTP SIGN-IN")
    button("AUTH_LOGOUT","SIGN OUT" if world.account_ui.identity!="" else "OFFLINE PROFILE",false)
    text(world.account_ui.summary(),online.position+Vector2(12,110),11,SOFT)
    feedback(e.notice)

func draw(page: String) -> void:
    match page:
        "home": draw_home()
        "bank": draw_bank()
        "market": draw_market()
        "work": draw_work()
        "profile": draw_profile()
        "camp": draw_camp()
        "fleet": draw_fleet()
        "life": draw_life()
        "service": draw_service()


func draw_camp() -> void:
    var e: RefCounted=world.economy
    var camp: Node3D=world.camp
    heading("CAMP & SUPPLY","Buy cans at the sum center; store and refill at your camp")
    button("LIFE_PAGE","GER LIFE")
    button("SERVICE_PAGE","SUM SERVICES")
    var left:=rect(139,108,260,243)
    var right:=rect(417,108,282,243)
    card(left,camp.near(camp.home))
    card(right,camp.near(camp.sum_center))
    text("FAMILY CAMP",left.position+Vector2(12,22),16,WHITE)
    text("%.0f m  /  Stored %.1f L"%[world.activities.player_pos().distance_to(camp.home),e.home_ml/1000.0],left.position+Vector2(12,45),13,TEAL)
    button("CAMP_NAV","NAVIGATE TO CAMP")
    text("HOME STORAGE  /  120 L",left.position+Vector2(12,125),12,SOFT)
    button("UNLOAD","UNLOAD ALL CANS")
    button("REFILL","REFILL FROM STOCK",true)
    text("SUM CENTER",right.position+Vector2(12,22),16,WHITE)
    text("%.0f m  /  Wallet %s"%[world.activities.player_pos().distance_to(camp.sum_center),money(e.wallet)],right.position+Vector2(12,45),13,TEAL)
    button("SUM_NAV","NAVIGATE TO SUM")
    text("BUY SEALED FUEL CANS",right.position+Vector2(12,125),12,SOFT)
    button("BUY_20","20 L  /  2 400",true)
    button("BUY_40","40 L  /  4 800",true)
    text("Vehicle cargo: %d / 4 cans"%[e.cans20+e.cans40],right.position+Vector2(12,216),13,WHITE)
    var fuel:=rect(139,360,560,44)
    card(fuel)
    text("TANK %.2f / 60 L     |     CARGO %d L"%[e.fuel_ml/1000.0,20*e.cans20+40*e.cans40],fuel.position+Vector2(12,19),14,TEAL)
    text("Park within 12 m of the marked site and switch off engine.",fuel.position+Vector2(12,34),10,SOFT)
    feedback(e.notice)

func draw_fleet() -> void:
    var e: RefCounted=world.economy
    heading("VEHICLE FLEET","Separate vehicles and fuel tanks  /  Wallet: "+money(e.wallet))
    button("PAINT_PAGE","TRAIL PAINTS")
    for i in range(e.MODELS.size()):
        var k: String=e.MODELS[i]
        var d: Dictionary=e.FLEET[k]
        var b:=rect(139+i*188,110,174,245)
        card(b,e.active_model==k)
        var c:=b.get_center()-Vector2(0,68)
        var paint_color:=Color(d.color)
        var outline: Array=[[-62,11],[-62,-5],[-39,-8],[-24,-26],[25,-26],[56,-6],[62,11]] if k!="steppe" else [[-62,11],[-62,2],[-38,-4],[-16,-23],[12,-24],[48,-3],[62,3],[62,11]]
        var poly:=PackedVector2Array()
        for point in outline: poly.append(c+Vector2(point[0],point[1]))
        ui.draw_colored_polygon(poly,paint_color)
        for offset in [-37,38]:
            ui.draw_circle(c+Vector2(offset,13),11 if k!="steppe" else 9,Color("#111b20"))
            ui.draw_circle(c+Vector2(offset,13),5,Color("#a2b0ae"))
        text(String(d.name).to_upper(),b.position+Vector2(10,114),15,WHITE)
        text("%s  /  %d kg"%[d.drive,d.mass],b.position+Vector2(10,137),12,SOFT)
        text("ACTIVE" if e.active_model==k else ("OWNED" if k in e.fleet_owned else money(d.price)),b.position+Vector2(10,159),13,TEAL if k in e.fleet_owned else AMBER)
        button("MODEL_"+k,"DRIVE" if k in e.fleet_owned else "BUY",k!=e.active_model)
    text("Park, unload fuel cans and finish contracts before changing vehicles.",ui.phone_panel().position+Vector2(139,389),12,SOFT)
    feedback(e.notice)

func draw_life() -> void:
    var e: RefCounted=world.economy
    heading("GER LIFE","Walk inside the family ger to eat, drink and rest.")
    button("CAMP_PAGE","BACK TO CAMP")
    for i in range(3):
        var b:=rect(139+float(i)*188,108,174,90)
        var val: int=[e.hunger,e.warmth,e.rest_level][i]
        card(b)
        text(["FULLNESS","WARMTH","ENERGY"][i],b.position+Vector2(12,22),12,SOFT)
        text("%d / 100"%val,b.position+Vector2(12,48),22,TEAL)
        ui.draw_rect(Rect2(b.position+Vector2(12,60),Vector2(150,8)),Color("#32474b"))
        ui.draw_rect(Rect2(b.position+Vector2(12,60),Vector2(150.0*val/100.0,8)),TEAL)
    button("GER_DOOR","EXIT GER" if world.camp.ger_inside() else "ENTER GER",true)
    button("EAT","EAT MEAL  (%d)"%e.food)
    button("DRINK","DRINK TEA  (%d)"%e.tea)
    button("REST","REST 6 HOURS")
    text("Food and tea are available at the sum store.",ui.phone_panel().position+Vector2(139,370),13,SOFT)
    feedback(e.notice)

func draw_service() -> void:
    var e: RefCounted=world.economy
    var c: Node3D=world.camp
    heading("SUM SERVICES","Park at the marked location; switch off the engine.")
    button("CAMP_PAGE","BACK TO CAMP")
    var b:=rect(139,108,260,245)
    var d:=rect(417,108,282,245)
    card(b,c.near(c.sum_center))
    card(d,c.near(c.workshop_point))
    text("SUPPLY STORE",b.position+Vector2(12,28),17,WHITE)
    text("Food: %d   /   Tea: %d"%[e.food,e.tea],b.position+Vector2(12,55),14,TEAL)
    text("Wallet: "+money(e.wallet),b.position+Vector2(12,82),12,SOFT)
    button("FOOD","MEAL  /  350 MNT")
    button("TEA","TEA  /  150 MNT")
    text("WORKSHOP",d.position+Vector2(12,28),17,WHITE)
    var quality: int=e.fleet_condition[e.active_model]
    text("Condition: %d%%"%quality,d.position+Vector2(12,57),20,TEAL if quality>60 else AMBER)
    text("Service price: "+money((100-quality)*15),d.position+Vector2(12,83),13,SOFT)
    button("REPAIR","SERVICE VEHICLE",true)
    button("WORKSHOP_NAV","GPS TO WORKSHOP")
    feedback(e.notice)
