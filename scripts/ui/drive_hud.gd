extends CanvasLayer

const UI = preload("res://scripts/ui/interface.gd")
const INK := UI.SURFACE
const ACCENT := UI.ACCENT
var recovery_line=preload("res://scripts/vehicles/recovery_line.gd").new()
var windows_open:=false
var dome:=OmniLight3D.new()
var panes:=Node3D.new()
var w
var car
var mobile
var handset=preload("res://scripts/ui/steppe_phone.gd").new()
var compact := Control.new()
var shortcuts=preload("res://scripts/ui/drive_icons.gd").new()
var sheet := PanelContainer.new()
var sheet_title := Label.new()
var grid := GridContainer.new()
var gauge := Label.new()
var route := Label.new()
var warning := Label.new()
var warning_style:=UI.card(Color("#971e19f5"),Color("#ffad73"))
var notice_style:=UI.card(Color("#102536f2"),Color("#80dace"))
var engine: Button
var mode: Button
var enter: Button
var camera: Button
var cabin: Button
var walk := HBoxContainer.new()
var cluster := HBoxContainer.new()
var windshield = preload("res://scripts/ui/windshield.gd").new()
var lan := false
var old_lan
var elapsed := 0.0
var prius = preload("res://scripts/vehicles/prius_cabin.gd").new()
var fleet = preload("res://scripts/vehicles/fleet_cabin.gd").new()
var models = preload("res://scripts/vehicles/bodies.gd").new()
var nearby:Button
var food_pack:Button
var can_index:=0
var testing := -1
var last_open := false
const TITLES := {
    "Spare":"Запас дугуй","Trail":"Бартаат зам","Winch":"Татлага","Windows":"Цонх","Dome light":"Салоны гэрэл","Lock":"Түгжээ","Pressure +":"Даралт +","Pressure -":"Даралт −","Tow":"Чирэх",

    "Winter pen":"Өвөлжөө","Cover":"Хучлага","Jump start":"Цэнэглэх","Garage+":"Гарааш","Workshop":"Засах ₮500","Estate":"Эдлэн","Fence":"Хашаа","Solar":"Нарны хавтан","Barn":"Амбаар","Lamp":"Гэрэл","Bankhar":"Банхар","Name dog":"Нэр солих","Feed dog":"Хооллох",
    "Pack":"Үүргэвч","Key":"Түлхүүр","Ride":"Мориор явах","Context":"Үйлдэл",
    "Supplies":"Түлшний сав","Mount":"Морь","Pump GPS":"ШТС • GPS","Barn GPS":"Амбаар • GPS",
    "hand":"Гартаа авах","load":"Машинд ачих","store":"Амбаарт тавих","fill":"Дүүргэх","pour":"Машинд юүлэх","buy":"Сав авах",
    "Phone":"Утас",
    "Deel":"Дээл","Boots":"Гутал","Hat":"Малгай","High":"Холын гэрэл","Passenger":"Баруун хаалга","Panels":"Тоноглол","Suspension":"Амортизатор","Trailer":"Чиргүүл","Repair":"Засвар","Door":"Хаалга","Hood":"Капот","Boot":"Тээш","Wash":"Угаах","View":"Харагдац","Outfit":"Хувцас","Drive":"Машин","Garage":"Гарааш","World":"Амьдрал","V7":"Нэмэлт","Settings":"Тохиргоо","Recover":"Босгох",
    "Jobs":"Ажил","Close":"Хаах","Back":"Буцах","Trial":"Турших","Buy":"Худалдан авах",
    "Enter":"Суух","Exit":"Буух","Camera":"Камер","Menu":"Цэс","Run":"Гүйх","Jump":"Үсрэх","Horse":"Морь","Ger":"Гэр",
    "More":"Бусад","Controls":"Удирдлага","Drive mode":"Хөтлөгч","Job":"Ажил","Rest":"Амрах","Buy sheep":"Хонь авах","Herd":"Мал туух","Map":"Газрын зураг",
    "Oil":"Тос солих","Field repair":"Түр засвар","Buy oil":"Тос авах","Buy kit":"Багаж авах","Full service":"Бүрэн засвар",
    "Start":"Асаах","Stop":"Унтраах","Park":"Гар тоормос","Light":"Гэрэл","Horn":"Дохио","Signal":"Эргэх","Service":"Засвар","Save":"Хадгалах","Load":"Сэргээх"}

func title(key:String) -> String:
    if w.language=="mn" and key in ["Trip","Replay","Main menu","Continue","Route"]:
        return {"Trip":"Аялал","Replay":"Дахин тоглох","Main menu":"Үндсэн цэс","Continue":"Үргэлжлүүлэх","Route":"Зам заах"}[key]
    if w.language=="mn": return TITLES.get(key,key)
    return "More" if key=="V7" else key

func style(tint: Color, border: Color) -> StyleBoxFlat:
    return UI.card(tint,border)

func clear_skin(b:Button) -> void:
    for state in ["normal","hover","focus","disabled"]:
        b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
    b.add_theme_stylebox_override("pressed",UI.card(Color("#ffffff29"),Color.TRANSPARENT,24))
    b.add_theme_color_override("font_outline_color",Color("#000000aa"))
    b.add_theme_constant_override("outline_size",4)

func draw_power() -> void:
    var c:=engine.size/2
    var ink:=ACCENT if car.motor.running else Color.WHITE
    for width in [5,2.5]:
        var tint:=Color("#00000077") if width==5 else ink
        engine.draw_arc(c,14,-1.05,PI+1.05,36,tint,width,true)
        engine.draw_line(c+Vector2.UP*18,c+Vector2.UP*2,tint,width,true)

func draw_exit() -> void:
    var c:=enter.size/2
    var d:=1 if w.rider.walking else -1
    var path:=PackedVector2Array([c+Vector2(-4,-12),c+Vector2(11,-12),c+Vector2(11,12),c+Vector2(-4,12)])
    for width in [5,2.4]:
        var ink:=Color("#00000077") if width==5 else Color.WHITE
        enter.draw_polyline(path,ink,width,true)
        enter.draw_line(c+Vector2(-15,0),c+Vector2(4,0),ink,width,true)
        var tip:=c+Vector2(4 if d==1 else -15,0)
        for side in [-1,1]: enter.draw_line(tip,tip+Vector2(-6*d,6*side),ink,width,true)

func button(parent: Node, key:String, action:String, width:=84) -> Button:
    var b := Button.new()
    b.text = title(key)
    b.focus_mode = Control.FOCUS_NONE
    b.custom_minimum_size = Vector2(width,52)
    UI.apply(b,action=="Context")
    if action=="Menu":
        b.text = ""
        b.tooltip_text = title(key)
        b.custom_minimum_size.x = 56
        b.draw.connect(draw_menu.bind(b))
    b.add_theme_font_size_override("font_size",17)
    b.pressed.connect(perform.bind(action))
    parent.add_child(b)
    return b

func anchor(node: Control, spot: int, x:float,y:float,width:float,height:float) -> void:
    node.set_anchors_preset(spot)
    node.offset_left = x
    node.offset_top = y
    node.offset_right = x+width
    node.offset_bottom = y+height

func setup(world) -> void:
    w = world
    car = w.vehicle
    SettingsMenu.car=car
    mobile = car.mobile_controls
    models.setup(w)
    recovery_line.setup(w)
    car.add_child(panes)
    car.add_child(dome)
    dome.light_color=Color("#ffdfae")
    dome.omni_range=2.1
    dome.light_energy=0.65
    dome.position=Vector3(0,1.65,0.3)
    dome.hide()
    var tint:=StandardMaterial3D.new()
    tint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    tint.albedo_color=Color(0.42,0.69,0.88,0.15)
    for side in [-1,1]:
        var pane:=MeshInstance3D.new()
        var glass:=BoxMesh.new()
        glass.size=Vector3(0.006,0.53,1.39)
        pane.mesh=glass
        pane.material_override=tint
        pane.position=Vector3(side*0.976,0.055,0.45)
        pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        panes.add_child(pane)
    panes.hide()
    layer = 23
    w.get_node("ContractHUD").hide()
    w.get_node("VehicleRecovery/RecoveryHUD").hide()
    w.layer.get_node("LegacyBar").hide()
    w.layer.get_node("LegacyV7").hide()
    w.rider.controls.hide()
    var old_walk = w.layer.get_node("WalkActions")
    old_walk.modulate.a = 0
    for b in old_walk.get_children(): b.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var contract = w.info.get_parent()
    old_lan = contract.get_child(2)
    contract.get_child(1).hide()
    w.info.hide()
    SettingsMenu.get_node("SettingsButton").hide()
    SettingsMenu.fps_label.position = Vector2(24,183)
    w.map.position = Vector2(14,9)
    w.map.scale = Vector2.ONE*0.88
    w.map.enable_navigation(self)
    add_child(compact)
    compact.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    compact.mouse_filter = Control.MOUSE_FILTER_IGNORE
    compact.add_child(windshield)
    windshield.setup(w)
    compact.add_child(preload("res://scripts/ui/rear_view.gd").new(w,route))
    prius.setup(w,compact)
    fleet.setup(w,compact)
    compact.add_child(shortcuts)
    shortcuts.setup(self)
    var right := HBoxContainer.new()
    compact.add_child(right)
    anchor(right,Control.PRESET_TOP_RIGHT,-330,18,310,52)
    right.alignment = BoxContainer.ALIGNMENT_END
    var config:=button(right,"Controls","Controls",54)
    config.text=""
    config.tooltip_text=title("Controls")
    config.draw.connect(draw_symbol.bind(config,"Controls",true))
    camera = button(right,"Camera","Camera",54)
    camera.tooltip_text=title("Camera")
    camera.draw.connect(draw_camera)
    enter = button(right,"Exit","Exit",54)
    enter.draw.connect(draw_exit)
    button(right,"Menu","Menu")
    for shortcut in right.get_children():
        clear_skin(shortcut)
    compact.add_child(warning)
    anchor(warning,Control.PRESET_CENTER_TOP,-242,150,484,56)
    warning.mouse_filter=Control.MOUSE_FILTER_IGNORE
    warning.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    warning.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    warning.add_theme_font_size_override("font_size",23)
    warning.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    warning.add_theme_stylebox_override("normal",warning_style)
    warning.hide()
    compact.add_child(route)
    anchor(route,Control.PRESET_TOP_LEFT,187,20,355,48)
    route.add_theme_stylebox_override("normal",UI.card(Color("#0b101739"),Color.TRANSPARENT,20))
    route.add_theme_constant_override("outline_size",4)
    route.add_theme_color_override("font_outline_color",Color("#000000aa"))
    route.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    route.clip_text = true
    route.mouse_filter = Control.MOUSE_FILTER_IGNORE
    car.get_node("Cockpit").dashboard.hide()
    car.get_node("Cockpit").tach.hide()
    compact.add_child(cluster)
    anchor(cluster,Control.PRESET_CENTER_BOTTOM,-195,-79,390,58)
    cluster.alignment = BoxContainer.ALIGNMENT_CENTER
    engine = button(cluster,"Start","Start",94)
    clear_skin(engine)
    engine.draw.connect(draw_power)
    cluster.add_child(gauge)
    gauge.draw.connect(draw_rev_strip)
    gauge.custom_minimum_size = Vector2(184,58)
    gauge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    gauge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    gauge.add_theme_constant_override("outline_size",4)
    gauge.add_theme_font_size_override("font_size",16)
    gauge.add_theme_color_override("font_outline_color",Color("#000000bb"))
    mode = button(cluster,"AT","Mode",78)
    clear_skin(mode)
    compact.add_child(walk)
    anchor(walk,Control.PRESET_BOTTOM_RIGHT,-326,-88,304,62)
    walk.alignment = BoxContainer.ALIGNMENT_END
    button(walk,"Run","Run")
    button(walk,"Jump","Jump")
    cabin = button(walk,"Horse","Horse")
    nearby=button(compact,"Context","Context",165)
    anchor(nearby,Control.PRESET_CENTER_BOTTOM,-102,-157,204,52)
    food_pack=button(compact,"FoodPack","FoodPack",204)
    food_pack.text="Хүнс +3 • ₮1,500"
    anchor(food_pack,Control.PRESET_CENTER_BOTTOM,-102,-215,204,52)
    food_pack.hide()
    add_child(sheet)
    sheet.add_theme_stylebox_override("panel",style(Color("#0d161ef5"),Color("#758da566")))
    anchor(sheet,Control.PRESET_CENTER,-314,-158,628,316)
    sheet.grow_horizontal = Control.GROW_DIRECTION_BOTH
    sheet.grow_vertical = Control.GROW_DIRECTION_BOTH
    var box := VBoxContainer.new()
    sheet.add_child(box)
    box.alignment = BoxContainer.ALIGNMENT_CENTER
    box.add_theme_constant_override("separation",15)
    sheet_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    sheet_title.add_theme_font_size_override("font_size",20)
    sheet_title.modulate = ACCENT
    box.add_child(sheet_title)
    grid.columns = 3
    grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    grid.add_theme_constant_override("h_separation",10)
    grid.add_theme_constant_override("v_separation",9)
    box.add_child(grid)
    sheet.hide()
    for item in w.get_children():
        if item is Label3D and item.billboard != BaseMaterial3D.BILLBOARD_DISABLED:
            item.visibility_range_end = 55
            item.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
    add_child(handset)
    handset.setup(self)
    car.saving.connect(save_profile)
    car.loaded.connect(func(_config): testing = -1)
    refresh()

func save_profile(cfg: ConfigFile) -> void:
    if testing>=0 and not (w.career.data.fleet & (1<<w.career.data.model)):
        var saved = cfg.get_value("frontier","career",{}).duplicate(true)
        saved.model = testing
        cfg.set_value("frontier","career",saved)

const LC_STYLES:=preload("res://scripts/vehicles/fleet_cabin.gd").STYLES
const LC_GRADES:=["A · VX Classic","B · Standard","C · VX Premium"]

func show_page(page:String) -> void:
    for child in grid.get_children():
        grid.remove_child(child)
        child.queue_free()
    sheet_title.text = title(page)
    var keys := ["Drive","Garage","Jobs","World","V7","Phone","Map","Controls","Recover","Supplies","Close"]
    if page=="Menu" and w.rider.walking: keys=["Outfit","Jobs","World","V7","Phone","Map","Controls","Garage","Supplies","Mount","Save","Close"]
    if page=="Menu":
        keys.insert(2,"Pack")
        if w.rider.walking: keys.insert(3,"Key")
        if w.rider.mounted: keys.insert(1,"Ride")
    if page=="Pack":
        var s:Dictionary=w.household.s
        sheet_title.text="Үүргэвч   •   ₮%d\nХүнс %d     Өвс %d     Түлээ %d     Сүү %d     Ноос %d\n%s     /     %s"%[w.life.cash,w.career.data.food,s.hay,s.wood,s.milk,s.wool,w.journey.describe(0),w.journey.describe(1)]
        keys=["Estate","Supplies","Outfit","Phone","Back","Close"]
    if page=="Estate":
        var home = w.household
        var state:Dictionary = home.s
        var animal:String = home.DOG_NAMES[state.dog_name] if state.Bankhar else "—"
        if state.dog_meal==home.day(): animal+=" ✓"
        sheet_title.text = "%s   •   ₮%d   •   %d%%   •   %s" % [title("Estate"),w.life.cash,state.power,animal]
        keys=["Fence","Barn","Garage+","Winter pen","Solar","Lamp","Bankhar","Name dog","Feed dog","Pack","Close"]
    if page=="Outfit": keys=["Deel","Hat","Boots","Back"]
    if page=="Trail":
        keys=["Winch","Tow","Drive mode","Lock","Pressure -","Pressure +","Windows","Dome light","Wash","Back","Close"]
        if w.career.data.model!=5: keys.insert(1,"Spare")
        sheet_title.text="%s   /   %s   •   %.1f bar   •   %s"%[title(page),car.drive_modes[car.drive_mode],car.transmission.pressure,"LOCK" if car.transmission.locked else "OPEN"]
    if page=="Service":
        var state=w.household.s
        var flat:int=car.transmission.flat
        var corner:String=["FL","FR","RL","RR"][flat] if flat>=0 else "OK"
        sheet_title.text="Мотор %d%%   •   %d°C   •   Тос %d%%   •   ACC %d%%\nДугуй %s   •   Запас %d   •   Тос ×%d   •   Багаж ×%d"%[car.condition.health,car.condition.temperature,car.condition.oil(),state.auto_power,corner,int(car.transmission.spare),state.oil_stock,state.repair_stock]
        keys=["Oil","Field repair","Jump start","Buy oil","Buy kit","Full service","Drive","Close"]
        if w.career.data.model!=5: keys.insert(2,"Spare")
    if page=="Drive": keys = ["Park","Light","Horn","Signal","Service","Drive mode","Save","Load","High","Panels","Trail","Back"]
    if page=="Panels":
        w.household.sync_fittings()
        keys=["Door","Hood","Boot","Paint","Plate","Trailer","Suspension","Repair","Cover","Jump start","Back"]
        if w.career.data.model in [1,3,4]: keys.insert(1,"Passenger")
        if w.household.in_workshop(): keys[keys.find("Repair")]="Workshop"
        var mn:bool = w.language=="mn"
        var ride := ("Хатуу" if mn else "Firm") if w.household.firm else ("Зөөлөн" if mn else "Soft")
        sheet_title.text = "%s  •  %04d УБА  •  %s" % [w.career.FLEET[w.career.data.model],w.household.s.plate,ride]
        sheet_title.text += "\n"+(("Гэмтэл %d%%   •   Дугуйн элэгдэл %d%%" if mn else "Damage %d%%   •   Tyre wear %d%%") % [car.transmission.damage,car.transmission.wear])
    if page=="Panels":
        sheet_title.text+="   •   ACC %d%%"%w.household.s.auto_power
    if page=="Jobs": keys = ["Parcel","Job","Rest","Buy sheep","Herd","Ger","LAN","Back"]
    if page=="Jobs" and w.journey.mode=="career":
        keys.push_front("Milk run")
        keys.push_front("Relief")
        keys.push_front("Freight")
        sheet_title.text = w.journey.job_summary()
    if page=="Garage":
        keys = ["Porter","Prius 20","Prius 30","UAZ-469","LC 80","LC 100","Steppe 150","Buy","Back"]
        sheet_title.text = "Гарааш   /   Үнэгүй турших • Машинаа зогсооно уу" if w.language=="mn" else "GARAGE   /   Free test drive • Stop first"
        if w.journey.mode=="career":
            keys.erase("Buy")
            sheet_title.text="Сумын гарааш   /   Машин сонгох"
        if w.career.data.model==1: keys.insert(5,"Interior")
    if page=="Interior":
        keys=["A · Classic","B · Luxury","C · Expedition","Garage"]
        sheet_title.text="LC80 / "+("Салон" if w.language=="mn" else "Interior")
    if page=="LC80 trim":
        keys=["A · VX Classic","B · Standard","C · VX Premium","Garage"]
        sheet_title.text="LC80  /  Үйлдвэрийн өнгө, тоноглол" if w.language=="mn" else "LC80  /  Factory paint and trim"
    if page=="Supplies":
        keys=["20 L","40 L","Pump GPS","hand","load","store","fill","pour","Barn GPS","Back","Close"]
        if w.journey.place[can_index]==w.journey.NONE: keys=["20 L","40 L","Pump GPS","buy","Back","Close"]
        sheet_title.text=w.journey.describe(can_index)+"   /   ₮%d"%w.life.cash
    if w.ikhtamir:
        keys.erase("Save")
        keys.erase("Load")
        if page=="Menu": keys.insert(0,"Trip")
        if page=="Trip":
            var trip=w.ikhtamir
            if trip.stage==trip.Stage.DONE:
                sheet_title.text=trip.summary
                keys=["Continue","Replay","Main menu"]
            else:
                sheet_title.text="LC80   /   "+trip.hint()+"   •   ₮%d"%w.life.cash
                keys=["Route","Replay","Main menu","Close"]
    for key in keys:
        var b := button(grid,key,"LC80 trim" if key=="LC 80" else key,184)
        if key=="LC 80": b.text="LC80 · A / B / C"
        if key=="Interior" and w.language=="mn": b.text="Салон"
        if key in LC_STYLES:
            b.disabled=not can_select_lc80()
            if LC_STYLES.find(key)==w.household.s.lc_cabin: UI.apply(b,true)
        if key in LC_GRADES:
            if w.journey.mode=="career" and not (w.career.data.fleet & 2):
                sheet_title.text="LC80  •  ₮%d  /  "%w.career.cost(1)+("Худалдаж авах" if w.language=="mn" else "Purchase")
            b.disabled=not can_select_lc80()
            if LC_GRADES.find(key)==w.household.s.lc_grade: UI.apply(b,true)
        if page=="Menu" and key in ICONS:
            b.alignment = HORIZONTAL_ALIGNMENT_LEFT
            for state in ["normal","pressed","hover","disabled","focus"]:
                b.get_theme_stylebox(state).content_margin_left = 43
            b.draw.connect(draw_symbol.bind(b,key))
        if page=="Estate" and key in w.household.COST:
            b.disabled = w.household.s[key]
            b.text += " ✓" if b.disabled else " ₮%d"%w.household.COST[key]
        if key=="Paint" and w.journey.mode=="career":
            b.text=["Будаг • II +","Будаг • III +","Будаг • 6"][mini(2,w.journey.level()-1)]
        if key=="Buy oil": b.text+=" ₮350"
        if key=="Buy kit": b.text+=" ₮600"
        if page=="Service" and key=="Jump start": b.text+=" ₮300"
        if key=="Full service" and w.journey.mode=="career": b.text+=" ₮1000"
        if key=="Repair": b.text+="  ₮1000"
        if key=="Parcel":
            b.text = "Зах руу хүргэх" if w.progress.d.parcel else "Илгээмж • ₮1800"
            b.disabled = w.progress.d.parcel_day==w.household.day()
        if key=="Freight":
            b.text="Их тамир • 120 кг" if w.journey.cargo else "Сум хооронд ₮4500"
            b.disabled=w.journey.cargo_day==w.household.day()
        if key=="Relief":
            b.text="Ачаа хүргэх" if w.journey.relief!="" else "Тусламж ₮%d"%w.journey.RELIEF_PAY[w.journey.relief_site()]
            b.disabled=w.journey.relief_day==w.household.day()
        if key=="Milk run": b.text="Сүү хүргэх" if w.journey.delivery else "Сүү авах  •  ₮2500"
        if key=="buy": b.text+=" ₮%d"%w.journey.COST[can_index]
        if key=="fill":
            var needed:float=w.journey.CAP[can_index]-w.journey.litres[can_index]
            b.text+=" ₮%d"%ceili(needed*w.household.fuel_price()/20.0)
        if key in w.career.FLEET:
            var i:int=w.career.FLEET.find(key)
            if w.journey.mode=="career" and not (w.career.data.fleet & (1<<i)):
                b.text+=" ₮%d"%w.career.cost(i)
            elif w.career.data.model==i: UI.apply(b,true)
        if key==["20 L","40 L"][can_index]: b.modulate=ACCENT
    if not sheet.visible: UI.reveal(sheet)
    sheet.show()
    refresh()

func can_select_lc80() -> bool:
    if w.actor_speed()>.45: return false
    if w.rider.walking: return w.journey.mode=="career" and w.household.near("Garage")
    return true

func perform(action:String) -> void:
    if action=="Interior" or action in LC_STYLES:
        if w.career.data.model!=1: return
        if action=="Interior":
            show_page(action)
        elif can_select_lc80():
            w.household.s.lc_cabin=LC_STYLES.find(action)
            perform("Close")
        return
    if action=="LC80 trim" or action in LC_GRADES:
        if action=="LC80 trim":
            show_page(action)
            return
        if not can_select_lc80(): return
        if w.career.data.model!=1 or w.rider.walking or (w.journey.mode=="career" and not w.journey.owns_car()):
            perform("LC 80")
            if w.journey.mode=="career" and not w.journey.owns_car(): return
            if w.career.data.model!=1: return
        w.household.sync_fittings()
        if w.household.s.lc_grade!=LC_GRADES.find(action): w.household.s.paint=0
        w.household.s.lc_grade=LC_GRADES.find(action)
        w.household.remember_fittings()
        models.update()
        perform("Close")
        return
    if w.ikhtamir:
        if action=="Trip":
            show_page("Trip")
            return
        if action in ["Replay","Main menu"]:
            w.ikhtamir.leave(action=="Replay")
            return
        if action=="Route":
            w.ikhtamir.guide()
            action="Close"
        if action=="Continue": action="Close"
    if action=="Menu" or action=="Back":
        show_page("Menu")
        return
    if action=="Context":
        action=w.journey.context()
        if action=="": return
    if w.ikhtamir and action in ["Groceries","Clinic","HandPump","FoodPack"]:
        w.ikhtamir.serve(action)
        refresh()
        return
    if action=="DemoFuel" and w.ikhtamir:
        w.ikhtamir.buy()
        return
    if action in ["20 L","40 L"]:
        can_index=int(action=="40 L")
        show_page("Supplies")
        return
    if action in ["Service","Trail","Drive","Garage","Jobs","Panels","Outfit","Supplies","Pack","Estate"]:
        show_page(action)
        return
    sheet.hide()
    if action in ["Oil","Field repair","Buy oil","Buy kit","Full service"]:
        if action=="Full service":
            if w.journey.mode=="career": w.choose("Repair")
            else: car.vehicle_action("SERVICE")
        else: w.tell(w.household.act(action))
        refresh()
        return
    if action=="Spare":
        var mn:bool=w.language=="mn"
        if car.transmission.flat<0:
            w.tell("Дугуй бүтэн байна" if mn else "No flat tyre")
        elif not car.transmission.spare:
            w.tell("Засварын газраас запас авна уу" if mn else "Service needed for a new spare")
        elif car.transmission.change_tyre(car.linear_velocity.length(),car.parking_brake,car.motor.running):
            w.career.data.flat=false
            w.tell("Запас дугуй тавилаа" if mn else "Spare fitted")
        else:
            w.tell("Зогсоод гар тоормос татаж, мотороо унтраа" if mn else "Stop, set handbrake and switch off engine")
        refresh()
        return
    if action in ["Winch","Windows","Dome light","Tow","Lock","Pressure +","Pressure -"]:
        match action:
            "Winch":
                if w.tow_target>=0: w.tell("Эхлээд олсоо салга" if w.language=="mn" else "Detach rope first")
                else: recovery_line.toggle()
            "Windows": windows_open=not windows_open
            "Dome light": dome.visible=not dome.visible
            "Tow":
                recovery_line.cancel()
                w.choose(action)
            _: w.use(action)
        refresh()
        return
    if action in ["buy","hand","fill","pour","store","load"]:
        w.tell(w.journey.use(can_index,action))
        refresh()
        return
    if action in ["Pump GPS","Barn GPS"]:
        w.household.at("Fuel" if action=="Pump GPS" else "Plot")
        refresh()
        return
    if action in ["Key","Ride"]:
        w.tell(w.journey.switch_lock() if action=="Key" else w.journey.ride_route())
        refresh()
        return
    if action=="Freight":
        w.tell(w.journey.freight())
        refresh()
        return
    if action=="Relief":
        w.tell(w.journey.relief_run())
        refresh()
        return
    if action=="Milk run":
        w.tell(w.journey.milk_run())
        refresh()
        return
    if action=="Mount":
        w.choose("Horse")
        refresh()
        return
    if action=="Phone":
        handset.open()
        return
    if action in w.career.FLEET:
        if w.journey.mode=="career":
            w.choose(action)
            models.update()
        elif w.rider.walking or car.linear_velocity.length()>0.45:
            w.tell("Машинаа зогсоо • Stop first")
        else:
            var idx: int = w.career.FLEET.find(action)
            if testing<0: testing = w.career.data.model
            w.career.select_vehicle(idx)
            if w.career.data.fleet & (1<<idx): testing = -1
            w.career.apply_car()
            if idx==5: w.household.s.trailer = false
            car.transmission.switch(car,true if idx in [3,4] else car.transmission.automatic)
            car.transmission.set_hybrid(car,w.career.data.model==4)
            models.update()
            w.garage.update(0,w.household.s)
            w.tell(action+" • "+title("Trial"))
    else:
        match action:
            "Exit":
                if w.rider.seated: w.online.leave_team()
                else: w.choose("Exit / Enter")
            "Camera":
                if w.rider.walking: w.rider.set_view(not w.rider.first_person)
                else: car.get_node("Camera").next_mode()
            "Deel","Hat","Boots":
                if w.household.s[action]:
                    Settings.set_value("wear_"+action,not Settings.values["wear_"+action])
                else: w.choose(action)
            "Start": car.vehicle_action("START")
            "Mode":
                if not car.transmission.switch(car,not car.transmission.automatic):
                    w.tell("Зогсоод солино • Stop first")
            "Drive mode": car.change_drive_mode()
            "Recover":
                if not w.rider.walking: w.get_node("VehicleRecovery").recover_vehicle()
            "Parcel": w.use("Parcel")
            "Garage+","Workshop","Cover","Jump start","Winter pen","Fence","Barn","Solar","Lamp","Bankhar","Name dog","Feed dog": w.choose(action)
            "Door","Passenger","Hood","Boot","Paint","Plate","Wash","Suspension","Trailer","Repair": w.choose(action)
            "World": w.choose("Menu")
            "Map": w.map.open_map(true)
            "Buy":
                w.choose("Menu")
                w.menu.get_child(0).get_child(1).current_tab = 1
            "V7": w.toggle()
            "Controls":
                SettingsMenu.toggle_menu()
                SettingsMenu.show_tab("Controls")
            "Job","Rest","Buy sheep": w.act(action)
            "Herd","Run","Jump": w.choose(action)
            "Horse":
                if w.household.inside or (w.career.data.camp and w.household.near("Plot") and not w.rider.mounted): w.choose("Enter ger")
                else: w.choose("Horse")
            "Ger": w.choose("Enter ger")
            "LAN":
                lan = not lan
                old_lan.visible = lan
                w.get_node("ContractHUD").visible = lan
            "Close": pass
            _: car.vehicle_action(action.to_upper())
    refresh()

func _process(delta: float) -> void:
    var cam=car.get_node("Camera")
    panes.visible=cam.current and cam.mode==1 and w.career.data.model!=5
    panes.position.x=(0.2 if w.career.data.model==4 else 0.43)-0.18
    panes.position.y=move_toward(panes.position.y,0.91 if windows_open else 1.46,delta*0.65)
    elapsed -= delta
    if elapsed<=0 or last_open!=(sheet.visible or handset.visible or w.menu.visible or w.screen.visible or w.map.expanded):
        refresh()
        elapsed = 0.08

func refresh() -> void:
    var walking: bool = w.rider.walking
    last_open = sheet.visible or handset.visible or w.menu.visible or w.screen.visible or w.map.expanded
    compact.visible = not last_open
    shortcuts.visible=not walking and not w.household.inside
    if shortcuts.visible: shortcuts.sync()
    w.map.visible = w.map.expanded or not last_open and not w.household.inside
    mobile.blocked = last_open or walking
    if mobile.blocked: mobile.clear_controls()
    w.rider.locked = last_open or w.household.inside or w.rider.seated
    w.rider.joystick.visible = walking and not w.rider.locked
    car.get_node("HUD").hide()
    car.actions.hide()
    car.get_node("Camera").camera_button.hide()
    w.layer.get_node("WalkActions").hide()
    camera.visible = not w.household.inside and not w.rider.seated
    camera.text = ("3P" if w.rider.first_person else "1P") if walking else ""
    enter.text=""
    enter.tooltip_text=title("Enter" if walking and not w.rider.seated else "Exit")
    enter.queue_redraw()
    var context:String=w.journey.context()
    nearby.visible=not w.rider.seated and context!="" and w.actor_speed()<0.55 and (walking or context in ["Supplies","DemoFuel"]) and not w.household.inside
    food_pack.visible=nearby.visible and context=="Groceries"
    nearby.text=title(context)
    if context=="Groceries": nearby.text="Хүнс +1 • ₮500"
    if context=="Clinic": nearby.text="Эмчилгээ • ₮500"
    if context in ["DemoFuel","HandPump"]: nearby.text="20 L • ₮%d"%w.household.fuel_price()
    if context=="Ride": nearby.text="Сум руу • 2 цаг" if w.household.near("Plot",32) else "Гэр рүү • 2 цаг"
    if context=="Key": nearby.text="Түгжээ тайлах" if w.journey.locked() else "Машин түгжих"
    if context=="Milk run": nearby.text="Сүү хүргэх" if w.journey.delivery else "Сүү авах  •  ₮2500"
    walk.visible = walking
    cabin.text = title("Ger" if w.household.inside or (w.career.data.camp and w.household.near("Plot") and not w.rider.mounted) else "Horse")
    cluster.visible = not walking
    engine.text=""
    engine.tooltip_text=title("Stop" if car.motor.running else "Start")
    engine.queue_redraw()
    mode.text = "AT" if car.transmission.automatic else "MT"
    var gear := str(car.motor.gear)
    if car.motor.gear==0: gear="N"
    if car.motor.gear==-1: gear="R"
    if car.transmission.automatic:
        gear = car.transmission.selector
        if gear=="D": gear += str(car.motor.gear)
    elif car.parking_brake: gear+=" • P"
    var unit:="mph" if Settings.values.mph else "km/h"
    var speed:float=car.linear_velocity.length()*(2.236936 if Settings.values.mph else 3.6)
    gauge.text = "%03d %s   %s\n%d rpm   %.1f L" % [speed,unit,gear,car.motor.rpm,car.condition.fuel]
    gauge.queue_redraw()
    gauge.custom_minimum_size.x=116 if Settings.values.small_hud else 184
    if Settings.values.small_hud: gauge.text="%d %s  %s"%[speed,unit,gear]
    route.visible=walking or w.journey.mode=="career" or w.notice_time>0 or w.progress.d.mode==1 or w.journey.delivery or w.journey.relief!=""
    route.text = w.notice if w.notice_time>0 else "%s   •   ₮%d" % [w.career.FLEET[w.career.data.model] if not walking else title("World"),w.life.cash]
    if w.journey.mode=="career" and not w.journey.owns_car() and w.notice_time<=0: route.text="₮%d   •   Цэс → Гарааш"%w.life.cash
    if w.journey.delivery and w.notice_time<=0: route.text="Сум → Цэс → Ажил → Сүү хүргэх"
    if w.journey.relief!="" and w.notice_time<=0: route.text="80 кг  •  Цэс → Ажил → Ачаа хүргэх"
    if w.journey.mode=="free" and w.notice_time<=0: route.text="Free Mode   •   ∞"
    if w.progress.d.mode==1 and w.notice_time<=0: route.text = w.progress.task()
    if w.ikhtamir and w.notice_time<=0:
        route.show()
        route.text=w.ikhtamir.hint()
    if not walking and w.notice_time<=0 and car.cold_output<1 and car.motor.running:
        route.show()
        route.text="Халаалт %d%% • ACC %d%%"%[roundi(w.household.warmup*100/30),w.household.s.auto_power]
    if w.gps and w.map.title.contains(" · ") and w.notice_time<=0 and w.map.atlas.route.goal==w.map.destination and not w.map.atlas.route.points.is_empty():
        route.show()
        route.text=w.map.atlas.route.summary()
    var ford:String=car.condition.ford_status(car.water_depth)
    warning.visible=not walking and not car.ice_support and ford!="" and (car.condition.water_stall or car.condition.ingress>0)
    if warning.visible:
        warning.add_theme_stylebox_override("normal",warning_style)
        warning.text=ford
    elif not walking and w.notice_time>0 and w.notice!="":
        warning.add_theme_stylebox_override("normal",notice_style)
        warning.text=w.notice
        warning.show()
        route.hide()
    else:
        warning.text=""
    if not walking and w.notice_time<=0:
        if car.transmission.flat>=0 and w.career.data.model!=5:
            var corner:String=["FL","FR","RL","RR"][car.transmission.flat]
            route.text=corner+" · "+title("Trail")+" → "+title("Spare")
            route.show()
        if car.ice_support:
            route.text="Мөс · Ачаалал %d%%"%roundi(car.ice_stress*100)
            route.show()
        elif ford!="" and not warning.visible:
            route.text=ford
            route.show()
        if recovery_line.remaining>0:
            route.text="%s   •   %.1f s"%[title("Winch"),recovery_line.remaining]
            route.show()
        elif w.tow_target>=0:
            route.text=w.rope.status()
            route.show()
        elif w.household.s.stuck or recovery_line.bog>0.1:
            route.text=title("Trail")+" → "+title("Winch") if w.household.s.stuck else "Шигдэлт %d%%  ·  %s%s"%[roundi(recovery_line.bog*100),car.drive_modes[car.drive_mode]," LOCK" if car.transmission.locked else ""]
            route.show()
    if not walking and not warning.visible and w.notice_time<=0 and ford=="":
        var issue:=""
        if car.condition.overheated: issue="Мотор хэт халлаа • %d°C • 98°C хүртэл хүлээнэ үү"%ceili(car.condition.temperature)
        elif car.condition.temperature>105.: issue="Мотор %d°C • Ачааллаа багасга"%ceili(car.condition.temperature)
        elif car.condition.health<=0: issue="Мотор эвдэрсэн • Засвар → Түр засвар"
        elif w.household.s.auto_power<5 and not car.motor.running: issue="ACC сул • Засвар → Цэнэглэх"
        elif car.condition.oil()<20: issue="Тос %d%% • Засвар → Тос солих"%car.condition.oil()
        if issue!="":
            warning.add_theme_stylebox_override("normal",warning_style)
            warning.text=issue
            warning.show()
    if w.career.data.fleet & (1<<w.career.data.model): testing = -1
    car.transmission.set_hybrid(car,w.career.data.model==4)
    models.update()

func _exit_tree() -> void:
    if is_instance_valid(SettingsMenu) and SettingsMenu.has_node("SettingsButton"):
        SettingsMenu.get_node("SettingsButton").show()

func draw_camera() -> void:
    if camera.text!="": return
    var c:=camera.size/2
    camera.draw_rect(Rect2(c-Vector2(12,8),Vector2(24,17)),Color.WHITE,false,2,true)
    camera.draw_arc(c,5,0,TAU,20,Color.WHITE,2,true)
    camera.draw_line(c+Vector2(-6,-11),c+Vector2(6,-11),Color.WHITE,3,true)

func draw_menu(button_node:Button) -> void:
    var center := button_node.size*0.5
    for y in [-7,0,7]:
        var start := center+Vector2(-11,y)
        button_node.draw_line(start,start+Vector2(22 if y!=7 else 14,0),Color.WHITE,2.5,true)

const ICONS := {
    "Drive":[[-10,4,-10,-2,-6,-8,6,-8,10,-2,10,5,-10,5],[-9,-2,9,-2],[-7,6,-7,9],[7,6,7,9]],
    "Garage":[[-10,9,-10,-4,0,-10,10,-4,10,9],[-6,9,-6,-2,6,-2,6,9],[-6,3,6,3]],
    "Pack":[[-8,9,-8,-4,-4,-7,4,-7,8,-4,8,9,-8,9],[-3,-7,-3,-10,3,-10,3,-7],[-5,7,-5,2,5,2,5,7]],
    "Jobs":[[-10,-5,10,-5,10,8,-10,8,-10,-5],[-4,-5,-4,-9,4,-9,4,-5],[-10,0,10,0],[0,0,0,3]],
    "Phone":[[-6,-10,6,-10,6,10,-6,10,-6,-10],[-2,7,2,7]],
    "Map":[[-10,-7,-3,-10,3,-7,10,-10,10,7,3,10,-3,7,-10,10,-10,-7],[-3,-10,-3,7],[3,-7,3,10]],
    "Controls":[[-10,-5,10,-5],[-10,5,10,5],[-4,-9,-4,-1],[4,1,4,9]],
    "World":[[-11,7,-3,-8,6,7,-11,7],[1,-2,5,-6,11,7,6,7]],
    "Recover":[[-9,-3,-4,-8,4,-8,9,-3,9,4,4,9,-4,9,-8,5],[-9,-9,-9,-2,-2,-2]],
    "Supplies":[[-9,-5,0,-10,9,-5,9,5,0,10,-9,5,-9,-5],[-9,-5,0,0,9,-5],[0,0,0,10]],
    "Save":[[-9,-9,5,-9,9,-5,9,9,-9,9,-9,-9],[-5,9,-5,2,5,2,5,9],[-4,-9,-4,-4,3,-4,3,-9]],
    "Close":[[-7,-7,7,7],[-7,7,7,-7]],
    "V7":[[-9,1,-2,1,-2,-9,9,-9,9,2,2,2,2,9,-9,9,-9,1]],
    "Key":[[-9,9,1,-1],[-6,6,-3,9],[0,-2,0,-7,4,-10,9,-7,9,-2,4,1,0,-2]],
    "Outfit":[[-4,-9,0,-5,4,-9,11,-4,8,1,5,-1,5,9,-5,9,-5,-1,-8,1,-11,-4,-4,-9]],
    "Mount":[[-8,9,-5,0,-10,-2,-4,-9,-2,-6,5,-8,9,-2,9,9]],
    "Ride":[[-9,0,9,0],[2,-7,9,0,2,7]]
}

func draw_symbol(b:Button,key:String,centered:=false) -> void:
    for path in ICONS[key]:
        var points := PackedVector2Array()
        for i in range(0,path.size(),2):
            points.append(Vector2(b.size.x/2 if centered else 22,b.size.y/2)+Vector2(path[i],path[i+1]))
        b.draw_polyline(points,Color.WHITE if centered else ACCENT,2,true)


func draw_rev_strip() -> void:
    if Settings.values.small_hud: return
    var center:=Vector2(gauge.size.x/2,54)
    var lit:=clampf(car.motor.rpm/float(car.motor.MAX_RPM),0,1)
    for i in 49:
        var dir:=Vector2.from_angle(PI+PI*i/48.0)
        var tint:=Color("#ff765e") if i>=41 else Color.WHITE
        var outer:=center+dir*Vector2(88,67)
        var inner:=outer-dir*(10 if i%6==0 else 5)
        gauge.draw_line(inner,outer,Color("#00000088"),3.5,true)
        gauge.draw_line(inner,outer,Color(tint,1.0 if i/48.0<=lit else 0.54),1.8,true)
