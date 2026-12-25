extends CanvasLayer

const INK := Color("#11202be6")
const MINT := Color("#66efc5")
var w
var car
var mobile
var handset=preload("res://scripts/ui/steppe_phone.gd").new()
var compact := Control.new()
var sheet := PanelContainer.new()
var sheet_title := Label.new()
var grid := GridContainer.new()
var gauge := Label.new()
var route := Label.new()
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
var testing := -1
var last_open := false
const TITLES := {
    "Phone":"Утас",
    "Deel":"Дээл","Boots":"Гутал","Hat":"Малгай","High":"Холын гэрэл","Panels":"Кузов","Door":"Хаалга","Hood":"Капот","Boot":"Тээш","Wash":"Угаах","View":"Харагдац","Outfit":"Хувцас","Drive":"Машин","Garage":"Гарааш","World":"Амьдрал","V7":"V7","Settings":"Тохиргоо","Recover":"Босгох",
    "Jobs":"Ажил","Close":"Хаах","Back":"Буцах","Trial":"Турших","Buy":"Худалдан авах",
    "Enter":"Суух","Exit":"Буух","Camera":"Камер","Menu":"Цэс","Run":"Гүйх","Jump":"Үсрэх","Horse":"Морь","Ger":"Гэр",
    "More":"Бусад","Controls":"Удирдлага","Drive mode":"Хөтлөгч","Job":"Ажил","Rest":"Амрах","Buy sheep":"Хонь авах","Herd":"Мал туух","Map":"Газрын зураг",
    "Start":"Асаах","Stop":"Унтраах","Park":"Гар тоормос","Light":"Гэрэл","Horn":"Дохио","Signal":"Эргэх","Service":"Засвар","Save":"Хадгалах","Load":"Сэргээх"}

func title(key:String) -> String:
    return TITLES.get(key,key) if w.language=="mn" else key

func style(tint: Color, border: Color) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = tint
    box.border_color = border
    box.set_border_width_all(1)
    box.set_corner_radius_all(15)
    box.content_margin_left = 14
    box.content_margin_right = 14
    return box

func button(parent: Node, key:String, action:String, width:=84) -> Button:
    var b := Button.new()
    b.text = title(key)
    b.focus_mode = Control.FOCUS_NONE
    b.custom_minimum_size = Vector2(width,52)
    b.add_theme_stylebox_override("normal",style(INK,Color("#547180")))
    b.add_theme_stylebox_override("hover",style(Color("#214051"),MINT))
    b.add_theme_stylebox_override("pressed",style(Color("#126856"),MINT))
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
    mobile = car.mobile_controls
    models.setup(w)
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
    var right := HBoxContainer.new()
    compact.add_child(right)
    anchor(right,Control.PRESET_TOP_RIGHT,-330,18,310,52)
    right.alignment = BoxContainer.ALIGNMENT_END
    camera = button(right,"Camera","Camera")
    enter = button(right,"Exit","Exit")
    button(right,"Menu","Menu")
    compact.add_child(route)
    anchor(route,Control.PRESET_TOP_LEFT,187,20,355,48)
    route.add_theme_stylebox_override("normal",style(INK,Color.TRANSPARENT))
    route.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    route.clip_text = true
    route.mouse_filter = Control.MOUSE_FILTER_IGNORE
    car.get_node("Cockpit").dashboard.hide()
    car.get_node("Cockpit").tach.hide()
    compact.add_child(cluster)
    anchor(cluster,Control.PRESET_CENTER_BOTTOM,-195,-79,390,58)
    cluster.alignment = BoxContainer.ALIGNMENT_CENTER
    engine = button(cluster,"Start","Start",94)
    cluster.add_child(gauge)
    gauge.custom_minimum_size = Vector2(184,58)
    gauge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    gauge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    gauge.add_theme_stylebox_override("normal",style(INK,Color("#547180")))
    gauge.modulate = MINT
    mode = button(cluster,"AT","Mode",78)
    compact.add_child(walk)
    anchor(walk,Control.PRESET_BOTTOM_RIGHT,-326,-88,304,62)
    walk.alignment = BoxContainer.ALIGNMENT_END
    button(walk,"Run","Run")
    button(walk,"Jump","Jump")
    cabin = button(walk,"Horse","Horse")
    add_child(sheet)
    sheet.add_theme_stylebox_override("panel",style(Color("#10202bfa"),Color("#668596")))
    anchor(sheet,Control.PRESET_CENTER,-314,-158,628,316)
    sheet.grow_horizontal = Control.GROW_DIRECTION_BOTH
    sheet.grow_vertical = Control.GROW_DIRECTION_BOTH
    var box := VBoxContainer.new()
    sheet.add_child(box)
    box.alignment = BoxContainer.ALIGNMENT_CENTER
    box.add_theme_constant_override("separation",15)
    sheet_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    sheet_title.add_theme_font_size_override("font_size",20)
    sheet_title.modulate = MINT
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

func show_page(page:String) -> void:
    for child in grid.get_children():
        grid.remove_child(child)
        child.queue_free()
    sheet_title.text = title(page)
    var keys := ["Drive","Garage","Jobs","World","V7","Phone","Map","Controls","Recover","Close"]
    if page=="Menu" and w.rider.walking: keys=["Outfit","Jobs","World","V7","Phone","Map","Controls","Close"]
    if page=="Outfit": keys=["Deel","Hat","Boots","Back"]
    if page=="Drive": keys = ["Park","Light","Horn","Signal","Service","Drive mode","Save","Load","High","Panels","Wash","Back"]
    if page=="Panels": keys=["Door","Hood","Boot","Paint","Plate","Back"]
    if page=="Jobs": keys = ["Job","Rest","Buy sheep","Herd","Ger","LAN","Back"]
    if page=="Garage":
        keys = ["Porter","Prius 20","Prius 30","UAZ-469","LC 80","LC 100","Steppe 150","Buy","Back"]
        sheet_title.text = "Гарааш   /   Үнэгүй турших • Машинаа зогсооно уу" if w.language=="mn" else "GARAGE   /   Free test drive • Stop first"
    for key in keys:
        var b := button(grid,key,key,184)
        if key in w.career.FLEET and w.career.FLEET[w.career.data.model]==key: b.modulate = MINT
    sheet.show()
    refresh()

func perform(action:String) -> void:
    if action=="Menu" or action=="Back":
        show_page("Menu")
        return
    if action in ["Drive","Garage","Jobs","Panels","Outfit"]:
        show_page(action)
        return
    sheet.hide()
    if action=="Phone":
        handset.open()
        return
    if action in w.career.FLEET:
        if w.rider.walking or car.linear_velocity.length()>0.45:
            w.tell("Машинаа зогсоо • Stop first")
        else:
            var idx: int = w.career.FLEET.find(action)
            if testing<0: testing = w.career.data.model
            w.career.data.model = idx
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
            "Exit": w.choose("Exit / Enter")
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
            "Door","Hood","Boot","Paint","Plate","Wash": w.choose(action)
            "World": w.choose("Menu")
            "Map": w.choose("GPS")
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
    elapsed -= delta
    if elapsed<=0 or last_open!=(sheet.visible or handset.visible or w.menu.visible or w.screen.visible or w.map.expanded):
        refresh()
        elapsed = 0.08

func refresh() -> void:
    var walking: bool = w.rider.walking
    last_open = sheet.visible or handset.visible or w.menu.visible or w.screen.visible or w.map.expanded
    compact.visible = not last_open
    w.map.visible = w.map.expanded or not last_open and not w.household.inside
    mobile.blocked = last_open or walking
    if mobile.blocked: mobile.clear_controls()
    w.rider.locked = last_open or w.household.inside
    w.rider.joystick.visible = walking and not w.rider.locked
    car.get_node("HUD").hide()
    car.actions.hide()
    car.get_node("Camera").camera_button.hide()
    w.layer.get_node("WalkActions").hide()
    camera.visible = not w.household.inside
    camera.text = ("3P" if w.rider.first_person else "1P") if walking else title("Camera")
    enter.text = title("Enter" if walking else "Exit")
    walk.visible = walking
    cabin.text = title("Ger" if w.household.inside or (w.career.data.camp and w.household.near("Plot") and not w.rider.mounted) else "Horse")
    cluster.visible = not walking
    engine.text = title("Stop" if car.motor.running else "Start")
    if w.career.data.model==4: engine.text = "POWER"
    mode.text = "AT" if car.transmission.automatic else "MT"
    var gear := str(car.motor.gear)
    if car.motor.gear==0: gear="N"
    if car.motor.gear==-1: gear="R"
    if car.transmission.automatic:
        gear = car.transmission.selector
        if gear=="D": gear += str(car.motor.gear)
    elif car.parking_brake: gear+=" • P"
    gauge.text = "%03d km/h   %s\n%d rpm   %.1f L" % [car.linear_velocity.length()*3.6,gear,car.motor.rpm,car.condition.fuel]
    gauge.custom_minimum_size.x=116 if Settings.values.small_hud else 184
    if Settings.values.small_hud: gauge.text="%d km/h  %s"%[car.linear_velocity.length()*3.6,gear]
    route.visible=not Settings.values.small_hud or w.notice_time>0 or w.progress.d.mode==1
    route.text = w.notice if w.notice_time>0 else "%s   •   ₮%d" % [w.career.FLEET[w.career.data.model] if not walking else title("World"),w.life.cash]
    if w.progress.d.mode==1 and w.notice_time<=0: route.text = w.progress.task()
    if w.career.data.fleet & (1<<w.career.data.model): testing = -1
    car.transmission.set_hybrid(car,w.career.data.model==4)
    models.update()

func _exit_tree() -> void:
    if is_instance_valid(SettingsMenu) and SettingsMenu.has_node("SettingsButton"):
        SettingsMenu.get_node("SettingsButton").show()
