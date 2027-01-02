extends RefCounted
# NOMAD Pocket OS: original portrait handset designs, shared responsive geometry.
var ui: Control
var world: Node3D
var skin:=0
var styles: Dictionary={}
const INK:=Color("#edf3f7")
const MUTED:=Color("#a8bac7")
const MINT:=Color("#83efc7")
const GOLD:=Color("#ffcc8a")
const BG:=Color("#111b26")
const SURFACE:=Color("#1e3040")
const TABS: Array[String]=["HOME","MAP","VEHICLE","BANK","MARKET","WORK","PROFILE","CAMP"]
const APP_KEYS: Array[String]=["MAP","VEHICLE","BANK","MARKET","WORK","PROFILE","CAMP","SERVICE","STYLE","POWER","NETWORK","CAMERA"]
const LABELS: Array[String]=["Maps","Vehicle","Bank","Garage","Work","Profile","Camp","Services","Device","Power","Network","Camera"]

func setup(control: Control,owner: Node3D) -> void:
    ui=control
    world=owner

func panel() -> Rect2:
    return Rect2(ui.logical_size()*0.5-Vector2(160,262),Vector2(320,524))

func r(x: float,y: float,w: float,h: float) -> Rect2:
    return Rect2(panel().position+Vector2(x,y),Vector2(w,h))

func map_rect() -> Rect2:
    return r(20,98,164,270)

func launcher(key: String) -> Rect2:
    var i:=APP_KEYS.find(key)
    if i<0: return Rect2()
    return r(20+(i%4)*71,174+floori(i/4.0)*87,70,82)

func button_rect(key: String) -> Rect2:
    if key in TABS: return r(18+TABS.find(key)*35.5,468,35,35)
    match key:
        "CLOSE": return r(266,40,36,36)
        "ZOOM-": return r(20,376,60,36)
        "ZOOM+": return r(85,376,60,36)
        "CENTER": return r(150,376,150,36)
        "CLEAR": return r(20,418,280,35)
        "BODY": return r(20,336,280,42)
        "SETTINGS": return r(20,385,280,42)
        "STYLE_WINE": return r(21,352,134,45)
        "STYLE_SLATE": return r(165,352,134,45)
        "CHARGE": return r(20,230,280,44)
        "SAT_CAR": return r(20,236,280,41)
        "SAT_HOME": return r(20,285,280,41)
        "NET_AUTO": return r(20,344,90,42)
        "NET_CELL": return r(115,344,90,42)
        "NET_SAT": return r(210,344,90,42)
        "PHOTO_CAPTURE": return r(20,295,280,45)
        "PHOTO_NEXT": return r(20,348,137,40)
        "PHOTO_DELETE": return r(163,348,137,40)
    return app_button(key)

func app_button(key: String) -> Rect2:
    if key.begins_with("APP_"): return launcher(key.substr(4))
    match key:
        "FLEET_PAGE","PAINT_PAGE","CAMP_PAGE": return r(20,97,280,36)
        "LIFE_PAGE": return r(20,97,137,36)
        "SERVICE_PAGE": return r(163,97,137,36)
        "GER_DOOR": return r(20,209,280,43)
        "EAT": return r(20,260,137,43)
        "DRINK": return r(163,260,137,43)
        "REST": return r(20,311,280,43)
        "FOOD": return r(30,200,126,40)
        "TEA": return r(164,200,126,40)
        "REPAIR": return r(30,343,260,40)
        "WORKSHOP_NAV": return r(30,390,260,35)
        "AUTH_GOOGLE": return r(20,254,280,42)
        "AUTH_PHONE": return r(20,302,280,42)
        "AUTH_LOGOUT": return r(20,350,280,40)
        "CAMP_NAV": return r(30,174,260,33)
        "SUM_NAV": return r(30,302,260,33)
        "BUY_20": return r(30,354,126,41)
        "BUY_40": return r(164,354,126,41)
        "UNLOAD": return r(30,215,126,40)
        "REFILL": return r(164,215,126,40)
        "TO_SAVINGS": return r(20,163,137,36)
        "FROM_SAVINGS": return r(163,163,137,36)
        "AMOUNT_500": return r(20,207,90,36)
        "AMOUNT_1000": return r(115,207,90,36)
        "AMOUNT_2500": return r(210,207,90,36)
        "TRANSFER": return r(20,251,280,41)
        "DELIVERY": return r(30,185,260,40)
        "HERD": return r(30,311,260,40)
        "ADVANCE": return r(30,220,260,42)
        "NAV": return r(30,271,126,38)
        "CANCEL_JOB": return r(164,271,126,38)
        "NAME_Nomad": return r(20,198,90,40)
        "NAME_Steppe": return r(115,198,90,40)
        "NAME_Trail": return r(210,198,90,40)
    for i in range(world.economy.MODELS.size()):
        if key=="MODEL_"+world.economy.MODELS[i]: return r(207,155+i*100,83,43)
    for i in range(world.economy.EDITIONS.size()):
        var k: String=world.economy.EDITIONS[i]
        if key=="BUY_"+k or key=="USE_"+k: return r(207,146+i*100,83,36)
        if key=="SELL_"+k: return r(207,186+i*100,83,32)
    return Rect2()

func box(rect: Rect2,bg: Color,rad: int=12,border: Color=Color.TRANSPARENT,width: int=0) -> void:
    var key:=str(bg)+str(rad)+str(border)+str(width)
    if not styles.has(key):
        var style:=StyleBoxFlat.new()
        style.bg_color=bg
        style.set_corner_radius_all(rad)
        style.set_border_width_all(width)
        style.border_color=border
        style.anti_aliasing=true
        styles[key]=style
    ui.draw_style_box(styles[key],rect)

func fit(value: String,width: float,fs: int) -> String:
    var font:=ThemeDB.fallback_font
    if font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x<=width: return value
    var s:=value
    while s.length()>1 and font.get_string_size(s+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>width:
        s=s.left(-1)
    return s+"…"

func label(value: String,x: float,y: float,fs: int=13,col: Color=INK,center: bool=false,width: float=280) -> void:
    ui.txt(fit(value,width,fs),panel().position+Vector2(x,y),fs,col,center)

func tile(rect: Rect2,active: bool=false) -> void:
    box(rect,SURFACE if not active else Color("#284b49"),12,Color("#385464") if not active else Color("#65bca4"),1)

func btn(key: String,title: String,active: bool=false) -> void:
    var b:=button_rect(key)
    if not b.has_area(): return
    tile(b,active)
    ui.txt(fit(title,b.size.x-10,12),b.get_center()+Vector2(0,4),12,MINT if active else INK)

func money(v: int) -> String: return ui.phone_apps.money(v)
func notice(value: String) -> void:
    if value!="":
        label(value,22,450,11,GOLD,false,276)

func lens(c: Vector2,radius: float,metal: Color) -> void:
    ui.draw_circle(c,radius,metal.lightened(0.2),true,-1,true)
    ui.draw_circle(c,radius-2,Color("#11141d"),true,-1,true)
    ui.draw_circle(c,radius-5,Color("#283547"),true,-1,true)
    ui.draw_circle(c,radius-8,Color("#0a0f1e"),true,-1,true)
    ui.draw_circle(c+Vector2(-radius*.25,-radius*.26),radius*.15,Color("#7790c4"),true,-1,true)
    ui.draw_arc(c,radius-3,-PI*.85,-PI*.17,20,Color("#b6c8d0"),1.25,true)

func chassis() -> void:
    var col:=Color("#7e3b4d") if skin==0 else Color("#68748f")
    var radius:=36 if skin==0 else 20
    box(panel().grow(5),Color(0,0,0,.45),radius+4)
    box(panel(),col.darkened(.46),radius,col.lightened(.5),2)
    box(r(3,3,314,518),col,radius-2,col.lightened(.28),1)
    box(r(8,8,304,508),Color("#070b10"),radius-6,Color("#140e18"),1)
    box(r(12,12,296,500),BG,radius-9)
    # Separate machined side buttons and ear speaker.
    box(r(-2,94,5,48),col.lightened(.1),2)
    box(r(-2,149,5,44),col.lightened(.1),2)
    box(r(317,125,5,67),col.lightened(.1),2)
    box(r(127,9,66,4),Color("#11131b"),2)
    if ui.phone_page=="home":
        # Original abstract ribbon wallpaper, confined to a rounded screen.
        box(r(14,40,292,420),Color("#382634") if skin==0 else Color("#293855"),18)
        for i in range(9):
            var f:=float(i)/8.0
            var base:=Color("#772e46").lerp(Color("#d29b88"),f) if skin==0 else Color("#3a4879").lerp(Color("#a7a6da"),f)
            box(r(23+i*15,51+i*9,267-i*18,110-i*6),base,42)
            box(r(23+i*15,294-i*9,267-i*18,110-i*6),base.darkened(.3),35)
    label("%02d:%02d"%[int(world.world_hour),int(world.world_hour*60)%60],24,32,13)
    var phone: Node3D=world.field_phone
    var network_name: String=phone.network if is_instance_valid(phone) else "OFFLINE"
    label(network_name,232,32,10,MUTED,true,60)
    # Single camera dot, intentionally different from copied hardware cutouts.
    ui.draw_circle(r(160,25,0,0).position,7,Color("#05070b"),true,-1,true)
    ui.draw_circle(r(158,23,0,0).position,2,Color("#536e96"),true,-1,true)
    box(r(277,21,21,10),Color("#192632"),3,MUTED,1)
    var battery: int=phone.level() if is_instance_valid(phone) else 100
    if battery>0: box(r(280,24,maxf(1,13.0*battery/100.0),4),MINT if battery>15 else GOLD,1)
    label(str(battery)+"%",272,32,8,MUTED,true,26)
    # Original navigation dock.
    box(r(15,463,290,43),Color("#182633"),13)
    for i in range(TABS.size()):
        var b:=button_rect(TABS[i])
        var on: bool=ui.phone_page==TABS[i].to_lower() or (TABS[i]=="MARKET" and ui.phone_page=="fleet") or (TABS[i]=="CAMP" and ui.phone_page in ["life","service"])
        if on: box(b,Color("#3b615a"),9)
        ui.txt(["Home","Map","Car","Bank","Shop","Work","Me","Camp"][i],b.get_center()+Vector2(0,11),9,MINT if on else MUTED)
        var c:=b.get_center()-Vector2(0,6)
        if TABS[i]=="HOME":
            ui.path([[-6,0],[0,-6],[6,0],[5,6],[-5,6],[-6,0]],c,1,INK)
        elif TABS[i]=="CAMP":
            ui.path([[-7,5],[-7,-1],[0,-7],[7,-1],[7,5],[-7,5]],c,1,MINT)
        else:
            dock_icon(TABS[i],c)
    box(r(121,508,78,3),Color("#d9e0e5"),2)

func dock_icon(k: String,c: Vector2) -> void:
    if k=="VEHICLE": ui.ico("F",c,.48,INK)
    elif k=="MAP": ui.path([[-6,-4],[0,-6],[6,-4],[6,5],[0,3],[-6,5]],c,1,INK,true)
    elif k=="BANK": ui.path([[-6,-3],[0,-7],[6,-3],[-6,-3],[-6,6],[6,6]],c,1,INK)
    elif k=="MARKET": ui.path([[-5,-3],[5,-3],[6,6],[-6,6]],c,1,INK,true)
    elif k=="WORK": ui.path([[-6,-4],[6,-4],[6,6],[-6,6]],c,1,INK,true)
    else:
        ui.draw_arc(c+Vector2(0,-3),3,0,TAU,15,INK,1.5,true)
        ui.draw_arc(c+Vector2(0,7),6,PI,TAU,15,INK,1.5,true)

func header(title: String,subtitle: String="") -> void:
    label(title,21,65,22,INK,false,242)
    label(subtitle,22,85,11,MUTED,false,278)
    box(button_rect("CLOSE"),Color("#29333f"),13)
    ui.ico("CLOSE",button_rect("CLOSE").get_center(),.8,INK)

func home() -> void:
    var e: RefCounted=world.economy
    header("NOMAD Pocket","Your field companion")
    tile(r(20,98,280,67),true)
    label("WALLET",32,118,10,MUTED)
    label(money(e.wallet),32,148,24,INK,false,176)
    label("LOCAL",274,142,10,MINT,true,48)
    for i in range(APP_KEYS.size()):
        var k:=APP_KEYS[i]
        var b:=launcher(k)
        var c:=b.get_center()-Vector2(0,10)
        var colors: Array[Color]=[Color("#355c54"),Color("#48657e"),Color("#396b63"),Color("#795d4d"),Color("#4d537a"),Color("#64506f"),Color("#63714e"),Color("#4d687a"),Color("#6e4b62"),Color("#48776e"),Color("#5a6690"),Color("#75576b")]
        box(Rect2(c-Vector2(25,25),Vector2(50,50)),colors[i],15,colors[i].lightened(.25),1)
        if k=="CAMP":
            ui.path([[-16,11],[-16,-3],[0,-16],[16,-3],[16,11],[-16,11]],c,1,INK,true)
        elif k=="SERVICE": ui.ico("S",c,1.1,INK)
        elif k=="STYLE": ui.ico("P",c,1.1,INK)
        elif k=="POWER": ui.ico("G",c,1.1,INK)
        elif k=="NETWORK":
            for j in range(4): box(Rect2(c+Vector2(-16+j*9,12-(j+1)*7),Vector2(6,(j+1)*7)),INK,2)
        elif k=="CAMERA": ui.ico("C",c,1.1,INK)
        else: ui.phone_apps.app_icon(k,c)
        ui.txt(LABELS[i],b.get_center()+Vector2(0,31),11,INK)

func bank() -> void:
    var e: RefCounted=world.economy
    header("Bank","Virtual currency • Local")
    for i in range(2):
        tile(r(20+i*143,99,137,56),i==0)
        label(["WALLET","SAVINGS"][i],30+i*143,116,10,MUTED)
        label(money(e.wallet if i==0 else e.savings),30+i*143,142,19,INK,false,119)
    btn("TO_SAVINGS","TO SAVINGS",ui.phone_apps.to_savings)
    btn("FROM_SAVINGS","FROM SAVINGS",not ui.phone_apps.to_savings)
    for n in [500,1000,2500]: btn("AMOUNT_"+str(n),str(n),n==ui.phone_apps.amount)
    btn("TRANSFER","TRANSFER  "+money(ui.phone_apps.amount),true)
    label("Recent transactions",22,312,13,MUTED)
    for i in range(mini(4,e.ledger.size())):
        var entry: Dictionary=e.ledger[i]
        tile(r(20,320+i*27,280,25))
        label(entry.label,28,337+i*27,11,INK,false,160)
        label(("+" if entry.amount>0 else "")+money(entry.amount),247,337+i*27,11,MINT if entry.amount>0 else GOLD,true,97)
    notice(e.notice)

func vehicle_art(c: Vector2,col: Color,compact: bool=false) -> void:
    var a: Array=[[-33,6],[-33,-2],[-21,-4],[-12,-15],[12,-15],[26,-3],[33,1],[33,8],[-33,8]]
    if compact: a=[[-33,6],[-33,0],[-20,-3],[-7,-14],[8,-14],[25,-3],[33,1],[33,8],[-33,8]]
    var poly:=PackedVector2Array()
    for p in a: poly.append(c+Vector2(p[0],p[1]))
    ui.draw_colored_polygon(poly,col)
    ui.draw_colored_polygon(PackedVector2Array([c+Vector2(-17,-4),c+Vector2(-8,-12),c+Vector2(10,-12),c+Vector2(20,-4)]),Color("#b7c7d0"))
    for x in [-20,20]:
        ui.draw_circle(c+Vector2(x,8),7,Color("#0b1018"),true,-1,true)
        ui.draw_circle(c+Vector2(x,8),3,Color("#8798a5"),true,-1,true)

func garage(fleet: bool) -> void:
    var e: RefCounted=world.economy
    header("Vehicle fleet" if fleet else "Trail paints","Wallet "+money(e.wallet))
    btn("PAINT_PAGE" if fleet else "FLEET_PAGE","TRAIL PAINTS" if fleet else "OPEN VEHICLE FLEET",true)
    var keys: Array= e.MODELS if fleet else e.EDITIONS
    for i in range(keys.size()):
        var k: String=keys[i]
        var d: Dictionary=e.FLEET[k] if fleet else e.CATALOG[k]
        var active: bool=(e.active_model==k if fleet else e.active==k)
        var owned: bool=k in (e.fleet_owned if fleet else e.owned)
        var y:=139+i*100
        tile(r(20,y,280,94),active)
        vehicle_art(r(62,y+44,0,0).position,Color(d.color),k=="steppe")
        label(String(d.name) if fleet else "Trail "+String(d.name),102,y+20,14,INK,false,102)
        label("%s · %d kg"%[d.drive,d.mass] if fleet else "Paint edition",102,y+39,10,MUTED,false,102)
        label("ACTIVE" if active else ("OWNED" if owned else money(d.price)),102,y+60,11,MINT if owned else GOLD,false,102)
        if fleet:
            btn("MODEL_"+k,"DRIVE" if owned else "BUY",not active)
        elif not owned: btn("BUY_"+k,"BUY",true)
        elif not active:
            btn("USE_"+k,"USE",true)
            if k!="pine": btn("SELL_"+k,"SELL")
    notice(e.notice)

func work() -> void:
    var job: Node3D=world.activities
    var e: RefCounted=world.economy
    header("Contracts","Earn game currency in the valley")
    if job.kind=="":
        for i in range(2):
            var y:=105+i*126
            tile(r(20,y,280,119))
            label(["Road delivery","Pasture herding"][i],31,y+24,17,INK)
            label(["1 800 MNT · Pick up cargo","2 400 MNT · Guide 6 sheep"][i],31,y+49,12,MINT)
            btn(["DELIVERY","HERD"][i],"ACCEPT CONTRACT",true)
        label("Completed: %d deliveries · %d herds"%[e.deliveries,e.herd_contracts],22,385,12,MUTED)
    else:
        tile(r(20,105,280,225),true)
        label("CURRENT ASSIGNMENT",31,128,11,MUTED)
        label(job.objective(),31,155,17,INK,false,260)
        label("Target: %.0f m"%job.player_pos().distance_to(job.target()),31,179,13,MINT)
        label("Flock in corral: %d / 6"%job.flock_at_corral() if job.kind=="herd" and job.stage==1 else "Stage %d / 2"%(job.stage+1),31,201,12,MUTED)
        btn("ADVANCE","COLLECT / COMPLETE",true)
        btn("NAV","GPS")
        btn("CANCEL_JOB","CANCEL")
    notice(job.notice)

func profile() -> void:
    var e: RefCounted=world.economy
    header("Profile","Local identity and progress")
    tile(r(20,99,280,73),true)
    ui.draw_circle(r(53,136,0,0).position,23,Color("#366858"),true,-1,true)
    ui.phone_apps.app_icon("PROFILE",r(53,136,0,0).position)
    label(e.callsign,88,130,22,INK)
    label(e.profile_id,88,151,11,MINT,false,195)
    label("CALLSIGN",22,191,11,MUTED)
    for k in e.CALLSIGNS: btn("NAME_"+k,k,e.callsign==k)
    btn("AUTH_GOOGLE","Google account")
    btn("AUTH_PHONE","Phone number • SMS")
    btn("AUTH_LOGOUT","SIGN OUT" if world.account_ui.identity!="" else "LOCAL PROFILE")
    label("Online preview: not deployed" if not world.account_ui.enabled else world.account_ui.summary(),22,415,12,MUTED)
    notice(e.notice)

func camp() -> void:
    var e: RefCounted=world.economy
    var c: Node3D=world.camp
    header("Camp & supplies","Fuel storage and family life")
    btn("LIFE_PAGE","GER LIFE")
    btn("SERVICE_PAGE","SUM SERVICES")
    tile(r(20,139,280,124),c.near(c.home))
    label("Family camp · %.1f L stored"%(e.home_ml/1000.0),30,160,14,INK)
    btn("CAMP_NAV","NAVIGATE TO CAMP")
    btn("UNLOAD","UNLOAD")
    btn("REFILL","REFILL",true)
    tile(r(20,269,280,146),c.near(c.sum_center))
    label("Sum center · "+money(e.wallet),30,289,14,INK)
    btn("SUM_NAV","NAVIGATE TO SUM")
    btn("BUY_20","20 L · 2400",true)
    btn("BUY_40","40 L · 4800",true)
    label("Tank %.1f L · Cargo %d L"%[e.fuel_ml/1000.0,20*e.cans20+40*e.cans40],30,409,11,MUTED)
    notice(e.notice)

func life() -> void:
    var e: RefCounted=world.economy
    header("Ger life","Eat, drink and rest at home")
    btn("CAMP_PAGE","BACK TO CAMP")
    for i in range(3):
        var x:=20+i*95
        var val: int=[e.hunger,e.warmth,e.rest_level][i]
        tile(r(x,141,90,57))
        label(["Fullness","Warmth","Energy"][i],x+45,158,11,MUTED,true,86)
        label("%d%%"%val,x+45,179,18,MINT,true,86)
        box(r(x+7,186,76,5),Color("#354d55"),2)
        if val>0: box(r(x+7,186,76*val/100.0,5),MINT,2)
    btn("GER_DOOR","EXIT GER" if world.camp.ger_inside() else "ENTER GER",true)
    btn("EAT","EAT MEAL (%d)"%e.food)
    btn("DRINK","TEA (%d)"%e.tea)
    btn("REST","REST 6 HOURS")
    label("Supplies are available at the sum store.",22,381,11,MUTED)
    notice(e.notice)

func service() -> void:
    var e: RefCounted=world.economy
    var c: Node3D=world.camp
    header("Sum services","Park and switch off the engine")
    btn("CAMP_PAGE","BACK TO CAMP")
    tile(r(20,139,280,115),c.near(c.sum_center))
    label("Supply store",30,160,17,INK)
    label("Food %d · Tea %d · %s"%[e.food,e.tea,money(e.wallet)],30,184,11,MUTED)
    btn("FOOD","MEAL · 350")
    btn("TEA","TEA · 150")
    tile(r(20,262,280,171),c.near(c.workshop_point))
    label("Workshop",30,285,17,INK)
    var quality: int=e.fleet_condition[e.active_model]
    label("Condition %d%%"%quality,30,308,15,MINT if quality>60 else GOLD)
    label("Repair "+money((100-quality)*15),30,329,12,MUTED)
    btn("REPAIR","SERVICE VEHICLE",true)
    btn("WORKSHOP_NAV","GPS TO WORKSHOP")
    notice(e.notice)

func vehicle() -> void:
    var car: RigidBody3D=world.vehicle
    var e: RefCounted=world.economy
    header("Vehicle",String(e.FLEET[e.active_model].name)+" · Fuel %.1f L"%(e.fuel_ml/1000.0))
    var vals: Array[String]=["%d km/h"%roundi(car.speed_kph()),"%d rpm"%roundi(car.powertrain.rpm if car.engine_running else 0.0),"RUNNING" if car.engine_running else "OFF","FWD" if car.drive_front_only else ("4L" if car.low_range else "4H"),"ON" if car.lights_on else "OFF","CLOSED" if car.model.panels_closed() else "OPEN"]
    for i in range(6):
        var x:=20+(i%2)*143
        var y:=100+floori(i/2.0)*74
        tile(r(x,y,137,67))
        label(["Speed","Engine speed","Ignition","Drive range","Lights","Body panels"][i],x+10,y+21,11,MUTED)
        label(vals[i],x+10,y+49,20,INK,false,118)
    btn("BODY","BODY CONTROLS",true)
    btn("SETTINGS","HUD SETTINGS")

func map_page() -> void:
    header("Maps","Valley navigation • Offline")
    var m: Rect2=map_rect()
    if ui.phone_map.texture!=null: ui.draw_texture_rect_region(ui.phone_map.texture,m,ui.phone_map.source_rect(),Color.WHITE)
    ui.draw_rect(m,Color("#466575"),false,1.5)
    for i in range(2):
        var poi: Vector2=world.camp.home if i==0 else world.camp.sum_center
        var dot: Vector2=ui.phone_map.to_screen(poi,m)
        if m.grow(-8).has_point(dot):
            ui.draw_circle(dot,6,BG,true,-1,true)
            ui.draw_circle(dot,4,MINT if i==0 else GOLD,true,-1,true)
    var route: PackedVector2Array=ui.phone_map.road_route(world,ui.player_location())
    if ui.phone_map.has_waypoint:
        for i in range(1,route.size()):
            var points: PackedVector2Array=ui.clip_line(ui.phone_map.to_screen(route[i-1],m),ui.phone_map.to_screen(route[i],m),m.grow(-2))
            if points.size()==2: ui.draw_line(points[0],points[1],GOLD,2.0,true)
        var target: Vector2=ui.phone_map.to_screen(ui.phone_map.waypoint,m)
        if m.grow(-7).has_point(target):
            ui.draw_circle(target,7,BG,true,-1,true)
            ui.draw_arc(target,5,0,TAU,24,GOLD,2,true)
    var my: Vector2=ui.phone_map.to_screen(ui.player_location(),m)
    if m.grow(-9).has_point(my):
        var heading: float=world.vehicle.heading if world.seated else world.walk_yaw
        var f:=Vector2(-sin(heading),-cos(heading))
        var side:=Vector2(-f.y,f.x)
        ui.draw_circle(my,10,BG,true,-1,true)
        ui.draw_colored_polygon(PackedVector2Array([my+f*8,my-f*5+side*5,my-f*2,my-f*5-side*5]),MINT)
    box(r(25,103,25,25),BG,5)
    label("N",37,120,12,INK,true)
    tile(r(191,98,109,270))
    label("LOCATION",201,120,10,MUTED,false,92)
    label("E %.0f m"%ui.player_location().x,201,142,12,INK,false,92)
    label("N %.0f m"%-ui.player_location().y,201,160,12,INK,false,92)
    label("ROUTE",201,194,10,MUTED,false,92)
    label("%.0f m"%ui.phone_map.route_length(route) if ui.phone_map.has_waypoint else "Not set",201,218,14,GOLD,false,92)
    label("Zoom %.1fx"%ui.phone_map.zoom,201,240,11,MUTED,false,92)
    label("● Camp",201,274,11,MINT,false,92)
    label("● Sum",201,294,11,GOLD,false,92)
    label("Tap to mark",201,328,10,MUTED,false,92)
    label("Drag to pan",201,345,10,MUTED,false,92)
    btn("ZOOM-","−")
    btn("ZOOM+","+")
    btn("CENTER","MY LOCATION")
    btn("CLEAR","CLEAR WAYPOINT",ui.phone_map.has_waypoint)

func device_back(rect: Rect2,kind: int) -> void:
    var col:=Color("#89465b") if kind==0 else Color("#687890")
    var rad:=17 if kind==0 else 10
    box(rect.grow(2),col.darkened(.45),rad+2,col.lightened(.25),1)
    box(rect,col,rad,col.lightened(.4),1)
    box(rect.grow(-4),col.darkened(.12),rad-2)
    # Proprietary logos and distinctive camera arrangements are not copied.
    if kind==0:
        var island:=Rect2(rect.position+Vector2(9,11),Vector2(rect.size.x-18,64))
        box(island,col.darkened(.36),19,col.lightened(.4),1)
        for i in range(2): lens(island.position+Vector2(19+i*38,21),16,col)
        lens(island.position+Vector2(island.size.x*.5,49),10,col)
        ui.draw_circle(island.position+Vector2(island.size.x-11,48),4,Color("#f5e8bf"))
    else:
        var island:=Rect2(rect.position+Vector2(9,11),Vector2(40,114))
        box(island,col.darkened(.35),12,col.lightened(.3),1)
        for i in range(3): lens(island.position+Vector2(20,19+i*37),14,col)
        ui.draw_circle(rect.position+Vector2(65,25),4,Color("#eee6c5"))
        box(Rect2(rect.position+Vector2(60,43),Vector2(9,20)),col.darkened(.6),4)
    ui.txt("N",rect.get_center()+Vector2(0,55),24,col.lightened(.34))

func devices() -> void:
    header("Choose device","Two original handset styles")
    for i in range(2):
        tile(r(20+i*144,101,138,242),skin==i)
        device_back(r(37+i*144,116,104,185),i)
        label(["NOMAD Aura","NOMAD Ridge"][i],89+i*144,321,13,INK,true,128)
        label(["Wine metal","Slate alloy"][i],89+i*144,337,11,MUTED,true,128)
    btn("STYLE_WINE","SELECT AURA" if skin==1 else "ACTIVE",skin==0)
    btn("STYLE_SLATE","SELECT RIDGE" if skin==0 else "ACTIVE",skin==1)
    label("Style changes the device, not your progress.",22,427,11,MUTED)

func power() -> void:
    var phone: Node3D=world.field_phone
    var level: int=phone.level()
    header("Power","Simulated device battery")
    tile(r(20,104,280,108),level>15)
    label("%d%%"%level,34,144,34,INK)
    label("CHARGING" if phone.charging else "BATTERY",286,139,11,MINT,true,100)
    box(r(34,164,252,27),Color("#283a48"),8,MUTED,1)
    if level>0: box(r(38,168,244*level/100.0,19),MINT if level>15 else GOLD,5)
    btn("CHARGE","UNPLUG" if phone.charging else "CONNECT CHARGER",phone.charging)
    label("Power source",22,301,13,MUTED)
    label(phone.charge_source() if phone.charge_source()!="" else "Unavailable",22,326,19,INK)
    label("Car: ignition ON • USB",22,361,12,MUTED)
    label("Home: enter family ger",22,383,12,MUTED)
    if level==0: label("Battery empty — connect charger.",22,417,12,GOLD)
    notice(phone.photo_message)

func network_page() -> void:
    var phone: Node3D=world.field_phone
    var e: RefCounted=world.economy
    header("Network","Simulated coverage • No real data")
    tile(r(20,102,280,120),true)
    label(phone.network,31,148,32,INK)
    for i in range(4):
        var height2: float=10+i*8
        box(r(212+i*17,159-height2,11,height2),MINT if i<phone.bars else Color("#344553"),3)
    label("Cellular signal: %d/4"%phone.bars,31,178,14,MUTED)
    label("Satellite available" if phone.satellite_available() else "No satellite terminal in range",31,201,12,MINT if phone.satellite_available() else MUTED)
    btn("SAT_CAR","CAR TERMINAL · INSTALLED" if e.satellite_car else "CAR TERMINAL · "+money(e.SAT_CAR_PRICE),e.satellite_car)
    btn("SAT_HOME","HOME DISH · INSTALLED" if e.satellite_home else "HOME DISH · "+money(e.SAT_HOME_PRICE),e.satellite_home)
    btn("NET_AUTO","AUTO",phone.satellite_mode=="auto")
    btn("NET_CELL","CELLULAR",phone.satellite_mode=="cellular")
    btn("NET_SAT","SATELLITE",phone.satellite_mode=="satellite")
    label("Virtual in-game hardware only.",22,412,11,MUTED)
    notice(e.notice)

func camera_page() -> void:
    var phone: Node3D=world.field_phone
    header("Camera","Local game-world photos")
    tile(r(20,103,280,181))
    if phone.preview!=null:
        ui.draw_texture_rect(phone.preview,r(25,108,270,152),false)
        label("Photo %d of %d"%[phone.photo_index+1,phone.photos.size()],30,278,11,MUTED)
    else:
        ui.ico("C",r(160,174,0,0).position,2.5,INK)
        label("No photos yet",160,213,16,INK,true)
        label("Capture the current view.",160,236,12,MUTED,true)
    btn("PHOTO_CAPTURE","CAPTURING..." if phone.photo_busy else "TAKE PHOTO",true)
    btn("PHOTO_NEXT","NEXT PHOTO")
    btn("PHOTO_DELETE","DELETE PHOTO")
    label("Gallery %d / %d"%[phone.photos.size(),phone.MAX_PHOTOS],22,416,11,MUTED)
    notice(phone.photo_message)

func draw() -> void:
    chassis()
    match ui.phone_page:
        "home": home()
        "map": map_page()
        "vehicle": vehicle()
        "bank": bank()
        "market": garage(false)
        "fleet": garage(true)
        "work": work()
        "profile": profile()
        "camp": camp()
        "life": life()
        "service": service()
        "style": devices()
        "power": power()
        "network": network_page()
        "camera": camera_page()
