extends "res://scripts/steppe/v6.gd"

var ikhtamir
var journey
var pasture=preload("res://scripts/steppe/pasture.gd").new()
var progress
var region = preload("res://scripts/realism/region.gd").new()
var screen := PanelContainer.new()
var display := Label.new()
var tabs := TabContainer.new()
var meter := ProgressBar.new()
var drive_hud = preload("res://scripts/ui/drive_hud.gd").new()
var taking_photo:=false
var ui_time := 0.0
const PAGES := {
    "31":["Automatic","Lock","Pressure +","Pressure -","Tyres","Station","Hotel","Cafe"],
    "33":["Talk","Family","Face","Hair style","Health","Mode","Mission","Wrestle","Archery","Car race","Trail"],
    "35":["Materials","Well","Grid","Farm","Wall","Table","Pump","Charge"],
    "36":["Tractor","Combine","Car","Mow","Plough","Sow","Harvest","Mill","Cheese","Sell"],
    "37":["Chat","Map","Money","Cars","Real estate","Forecast","Camera","Invite"]}
const MN := {
    "Automatic":"Автомат","Lock":"Түгжээ","Pressure +":"Даралт +","Pressure -":"Даралт −","Tyres":"Дугуй","Station":"ШТС","Hotel":"Буудал","Cafe":"Ресторан",
    "Talk":"Ярих","Family":"Гэр бүл","Face":"Нүүр","Hair style":"Үс","Health":"Эрүүл мэнд","Mode":"Горим","Mission":"Даалгавар","Wrestle":"Бөх","Archery":"Сур","Car race":"Уралдаан","Trail":"Бартаат зам",
    "Materials":"Материал","Well":"Худаг","Grid":"Цахилгаан","Farm":"Ферм","Wall":"Хана","Table":"Ширээ","Pump":"Ус татах","Charge":"Цэнэглэх",
    "Tractor":"Трактор","Combine":"Комбайн","Car":"Машин","Mow":"Хадах","Plough":"Хагалах","Sow":"Тарих","Harvest":"Хураах","Mill":"Гурил","Cheese":"Бяслаг","Sell":"Зарах",
    "Chat":"Зурвас","Map":"Газрын зураг","Money":"Банк","Cars":"Машины зар","Real estate":"Газар","Forecast":"Цаг агаар","Camera":"Зураг авах","Invite":"Урилга"}

func _ready() -> void:
    progress = preload("res://scripts/realism/progression.gd").new(self)
    super()

func after_build() -> void:
    progress.life = life
    progress.home = household
    add_child(region)
    region.setup(self)
    var district = preload("res://scripts/realism/district.gd").new()
    district.name="District"
    add_child(district)
    district.setup(self)
    $UAZ.saving.connect(progress.save)
    $UAZ.loaded.connect(progress.restore)
    build_screen()
    add_child(drive_hud)
    journey=preload("res://scripts/steppe/journey.gd").new(self)
    drive_hud.setup(self)
    add_child(pasture)
    pasture.setup(self)
    journey.begin()
    if get_tree().has_meta("showroom_launch"):
        var request:Dictionary = get_tree().get_meta("showroom_launch")
        get_tree().remove_meta("showroom_launch")
        launch_from_menu(request)
    vehicle.allow_save=journey.can_save
    drive_hud.refresh()
    print("REALISM V7 READY")

func rebuild() -> void:
    region.rebuild()

func build_screen() -> void:
    var open := Button.new()
    open.name = "LegacyV7"
    open.text = "V7 • 31–40"
    layer.add_child(open)
    open.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    open.offset_left = -120
    open.offset_right = -10
    open.offset_top = 132
    open.offset_bottom = 180
    open.pressed.connect(toggle)
    layer.add_child(screen)
    var frame := StyleBoxFlat.new()
    frame.bg_color = Color("#0e2732f2")
    frame.set_corner_radius_all(14)
    frame.set_content_margin_all(14)
    frame.set_border_width_all(2)
    frame.border_color = Color("#489d9d")
    screen.add_theme_stylebox_override("panel",frame)
    screen.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    screen.grow_horizontal = Control.GROW_DIRECTION_BOTH
    screen.grow_vertical = Control.GROW_DIRECTION_BOTH
    var column := VBoxContainer.new()
    screen.add_child(column)
    column.add_child(display)
    display.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    meter.show_percentage = false
    column.add_child(meter)
    column.add_child(tabs)
    tabs.custom_minimum_size = Vector2(660,250)
    for page in PAGES:
        var grid := GridContainer.new()
        grid.name = "Page"+page
        grid.columns = 4
        tabs.add_child(grid)
        for key in PAGES[page]:
            var b := Button.new()
            b.custom_minimum_size = Vector2(156,46)
            b.name = key
            b.set_meta("key",key)
            b.focus_mode = Control.FOCUS_NONE
            grid.add_child(b)
            b.pressed.connect(use.bind(key))
    var close := Button.new()
    close.text = "×"
    close.pressed.connect(toggle)
    column.add_child(close)
    screen.hide()

func toggle() -> void:
    if household.inside: return
    menu.hide()
    screen.visible = not screen.visible
    rider.locked = screen.visible
    var names := ["Жолоо","Амьдрал","Барилга","Тариалан","Утас"] if language=="mn" else ["Drive","Life","Build","Farm","Phone"]
    for i in tabs.get_tab_count():
        tabs.set_tab_title(i,names[i])
        for b in tabs.get_tab_control(i).get_children():
            var key: String = b.get_meta("key")
            b.text = MN.get(key,key) if language=="mn" else key
    ui_time = 0

func choose(action: String) -> void:
    if action=="Exit / Enter" and rider.walking and journey.locked():
        tell("Түгжээтэй • Цэс → Түлхүүр")
        return
    if journey.mode=="career" and action=="Exit / Enter" and rider.walking and not journey.owns_car():
        household.at("Garage")
        tell("Цэс → Гарааш • Машин авна уу")
        return
    if action in career.FLEET and journey.mode=="career" and rider.walking and (rider.mounted or not household.near("Garage")):
        household.at("Garage")
        tell("Гарааш дээр мориноос бууна уу")
        return
    if action in ["Bank","Listings","Company"] and not drive_hud.handset.net.connected():
        tell("Сүлжээгүй")
        return
    if drive_hud.sheet.visible: drive_hud.sheet.hide()
    if action in career.FLEET and career.data.fleet & (1 << career.FLEET.find(action)): drive_hud.testing = -1
    if screen.visible: toggle()
    super(action)
    if journey.mode=="career" and action in career.FLEET and rider.walking and career.data.model==career.FLEET.find(action) and journey.owns_car() and household.near("Garage") and actor_speed()<0.5:
        vehicle.global_position=ground(career.SITES.Garage)+Vector3.UP*0.69
        vehicle.parking_pose=vehicle.global_transform
        tell("Машин гараашийн урд байна • Суух")

func _unhandled_key_input(event: InputEvent) -> void:
    if drive_hud.handset.visible:
        if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE,KEY_O]:
            drive_hud.handset.close()
        return
    if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_O and not drive_hud.last_open and not get_viewport().gui_get_focus_owner() is LineEdit:
        drive_hud.handset.open()
        return
    if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_Q and not get_viewport().gui_get_focus_owner() is LineEdit:
        toggle()
    else: super(event)

func use(key: String) -> void:
    if key in ["Chat","Money","Cars","Real estate","Forecast","Invite"] and not drive_hud.handset.net.connected():
        tell("Сүлжээгүй")
        return
    var tx = $UAZ.transmission
    var result := ""
    match key:
        "Automatic","Lock","Pressure +","Pressure -","Tyres":
            if rider.walking or actor_speed()>0.5:
                tell("Зогс • Stop")
                return
            match key:
                "Automatic": tx.switch($UAZ,not tx.automatic)
                "Lock": tx.locked = not tx.locked
                "Pressure +": tx.pressure = minf(3,tx.pressure+0.2)
                "Pressure -": tx.pressure = maxf(1.2,tx.pressure-0.2)
                "Tyres":
                    if household.at("Garage") and career.pay(1200):
                        tx.service()
                        career.data.flat = false
                    else: result = "Garage • ₮1200"
        "Chat","Map","Money","Cars","Real estate":
            var page: int = {"Chat":4,"Map":0,"Money":3,"Cars":1,"Real estate":3}[key]
            if screen.visible: toggle()
            choose("Menu")
            menu.get_child(0).get_child(1).current_tab = page
            return
        "Invite":
            if online.account!="":
                DisplayServer.clipboard_set(online.room.text)
                result = "Room • "+online.room.text
            else: result = "Online → Connect"
        "Forecast": result = "%s → %s" % [household.event(),household.EVENTS[(household.day()+1)%12]]
        "Health": result = "HP %d • %s" % [progress.d.health,"!" if progress.d.sick else "✓"]
        "Camera":
            if screen.visible: toggle()
            if DisplayServer.get_name()=="headless" or taking_photo: return
            taking_photo=true
            var hidden: Array[CanvasLayer]=[]
            for hud in [drive_hud,layer,vehicle.mobile_controls]:
                if hud.visible:
                    hidden.append(hud)
                    hud.hide()
            await RenderingServer.frame_post_draw
            for hud in hidden: hud.show()
            taking_photo=false
            var file := "user://nomad-%d.png" % int(Time.get_unix_time_from_system()*1000)
            tell(file if get_viewport().get_texture().get_image().save_png(file)==OK else "PNG error")
            return
        _: result = progress.act(key)
    if result!="": tell(result)
    ui_time = 0

func _process(delta: float) -> void:
    super(delta)
    if ikhtamir: ikhtamir.tick()
    journey.update()
    progress.tick(delta)
    if progress.d.mode==1 and progress.d.quest<60 and not find_sheep and progress.challenge=="" and notice_time<=0:
        info.text = progress.task()+" • ₮"+str(life.cash)
    region.update(delta)
    var d: Dictionary = progress.d
    if d.machine>0: $UAZ.drive_power *= 0.58
    if not screen.visible: return
    meter.value = 50+sin(progress.phase*2)*50
    ui_time -= delta
    if ui_time>0: return
    ui_time = 0.12
    var tx = $UAZ.transmission
    var mn := language=="mn"
    var line := "Материал %d • Ус %d • Эрчим %d • Үр %d • Гурил %d • Бяслаг %d" if mn else "Stock %d • Water %d • Power %d • Grain %d • Flour %d • Cheese %d"
    display.text = "%s • HP %d • ₮%d • %s • %s • %.1f bar • %d%% / %d%%\n%s\n%s\n%s" % [
        progress.MODES[d.mode] if mn else progress.MODES_EN[d.mode],d.health,life.cash,"AT" if tx.automatic else "MT","LOCK" if tx.locked else "OPEN",tx.pressure,tx.wear,tx.damage,
        line % [d.stock,d.water,d.power,d.grain,d.flour,d.cheese],progress.task(),notice if notice_time>0 else "Q • V7"]

func launch_from_menu(request:Dictionary) -> void:
    if request.kind=="job":
        if journey.delivery and request.place=="Plot":
            household.at("Town")
        else:
            household.at(request.place)
        return
    vehicle.allow_save = false
    journey.can_save = false
    life.unlimited = true
    career.data.fleet = (1<<career.FLEET.size())-1
    career.data.model = 1 if request.kind=="ikhtamir" else request.model
    if career.data.model==1 and request.get("lc_grade") in [0,1,2]:
        household.s.lc_grade=request.lc_grade
    if career.data.model==1 and request.get("lc_cabin") in [0,1,2]:
        household.s.lc_cabin=request.lc_cabin
    career.apply_car()
    household.s.female = get_tree().get_meta("avatar_female",false)
    if request.kind=="ikhtamir":
        ikhtamir=preload("res://scripts/steppe/ikhtamir.gd").new(self)
        return
    if request.kind=="online":
        choose("Menu")
        online.get_parent().current_tab = online.get_index()
        return
    var point:Vector2 = career.SITES[request.place]
    if request.place=="Town": point = Vector2(12,-95)
    vehicle.position = ground(point)+Vector3.UP*1.1
    vehicle.linear_velocity = Vector3.ZERO
    vehicle.angular_velocity = Vector3.ZERO
    terrain.vehicle = vehicle
