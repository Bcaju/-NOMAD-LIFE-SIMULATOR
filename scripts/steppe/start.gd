extends Control
const UI = preload("res://scripts/ui/interface.gd")

const SCENE := "res://scenes/world/open_world_v7.tscn"
var language := "mn"
var resume := false
var waiting := false
var slot:=""
const Career = preload("res://scripts/frontier/career.gd")
const SLOTS = preload("res://scripts/steppe/journey.gd").SLOTS
const CARS := [1,4,6,0,2,3]
const PLACES := ["Town","Forest","Pass","Aimag","Gobi","Khangai"]
const NAMES := ["Сум","Ой","Даваа","Аймаг","Говь","Хангай"]
var showroom = preload("res://scripts/ui/showroom.gd").new()
var model := 1
var lc_grade:=0
var lc_cabin:=0
var female := false
var launch := {}
var page := "home"
var help := Label.new()
var column := VBoxContainer.new()
var progress := ProgressBar.new()

func _ready() -> void:
    language = Settings.values.language
    resized.connect(queue_redraw)
    add_child(showroom)
    showroom.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    showroom.anchor_left = 0.4
    showroom.anchor_top = 0.07
    showroom.anchor_bottom = 0.93
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    center.anchor_right = 0.43
    add_child(center)
    center.add_child(column)
    column.custom_minimum_size.x = 366
    column.add_theme_constant_override("separation",9)
    column.add_child(help)
    column.add_child(progress)
    progress.hide()
    translate_menu()
    if "--smoke" in OS.get_cmdline_user_args(): begin(false)

func option(text:String, action:Callable, primary:=false) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size.y = 48
    b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    UI.apply(b,primary)
    if page=="home":
        b.add_theme_font_size_override("font_size",19)
        b.custom_minimum_size.y=55
        for state in ["normal","hover","pressed","disabled","focus"]:
            b.get_theme_stylebox(state).content_margin_left=52
        b.draw.connect(draw_shortcut.bind(b,column.get_child_count()-3))
    b.pressed.connect(action)
    column.add_child(b)
    return b

func draw_shortcut(b:Button,idx:int) -> void:
    var c:=Vector2(26,b.size.y*0.5)
    var ink:=Color.WHITE if idx==0 else UI.ACCENT
    match idx:
        0: b.draw_colored_polygon([c+Vector2(-6,-10),c+Vector2(10,0),c+Vector2(-6,10)],ink)
        1:
            b.draw_polyline([c+Vector2(-11,9),c+Vector2(-11,-4),c+Vector2(0,-11),c+Vector2(11,-4),c+Vector2(11,9)],ink,2,true)
            for y in [0,4,8]: b.draw_line(c+Vector2(-6,y),c+Vector2(6,y),ink,2,true)
        2:
            b.draw_arc(c+Vector2.UP*5,5,0,TAU,24,ink,2,true)
            b.draw_arc(c+Vector2.DOWN*11,9,PI,TAU,24,ink,2,true)
        3:
            for y in [-7,0,7]:
                b.draw_circle(c+Vector2(-9,y),1.7,ink)
                b.draw_line(c+Vector2(-4,y),c+Vector2(10,y),ink,2,true)
        _:
            b.draw_arc(c,10,0,TAU,32,ink,2,true)
            b.draw_line(c-Vector2.RIGHT*10,c+Vector2.RIGHT*10,ink,1.5,true)
            b.draw_line(c-Vector2.UP*10,c+Vector2.UP*10,ink,1.5,true)
    var end:=Vector2(b.size.x-22,c.y)
    b.draw_polyline([end+Vector2(-4,-6),end+Vector2(2,0),end+Vector2(-4,6)],ink,2,true)

func switch_language() -> void:
    language = "mn" if language=="en" else "en"
    Settings.set_value("language",language)
    translate_menu()

func select_car(index:int) -> void:
    model = index
    showroom.show_vehicle(index,lc_grade)
    if index==1 and page=="garage": page="lc80"
    translate_menu()

func preview_lc80(index:int) -> void:
    lc_grade=index
    showroom.show_vehicle(1,index)
    translate_menu()

func wear(key:String) -> void:
    Settings.set_value("wear_"+key,not Settings.values["wear_"+key])
    translate_menu()

func change_driver() -> void:
    female = not female
    translate_menu()

func choose_interior(choice:int) -> void:
    lc_cabin=choice
    showroom.preview_interior(choice)
    translate_menu()

func navigate(next:String) -> void:
    page = next
    showroom.set_driver(page=="driver")
    if page=="interior": showroom.preview_interior(lc_cabin)
    translate_menu()

func translate_menu() -> void:
    if waiting: return
    for child in column.get_children():
        if child!=progress and child!=help:
            column.remove_child(child)
            child.queue_free()
    var mn := language=="mn"
    showroom.scene.render_target_update_mode = SubViewport.UPDATE_ONCE
    showroom.driver.visible = page in ["home","driver","mode"]
    showroom.clothing.Hair.visible = female
    for key in ["Deel","Hat"]:
        showroom.clothing[key].visible = Settings.values["wear_"+key]
    for boot in showroom.builder.sleeves: boot.visible = Settings.values.wear_Boots
    var title := Label.new()
    title.text = "NOMAD LIFE"
    title.add_theme_color_override("font_color",Color("#f3faff"))
    title.add_theme_font_size_override("font_size",43)
    column.add_child(title)
    help.modulate = UI.ACCENT
    column.move_child(help,-1)
    help.text = Career.FLEET[model]+"    /    360°"
    match page:
        "home":
            option("Тоглох" if mn else "Play",navigate.bind("mode"),true)
            option("Гарааш" if mn else "Garage",navigate.bind("garage"))
            option("Жолооч" if mn else "Driver",navigate.bind("driver"))
            option("Даалгавар" if mn else "Missions",navigate.bind("jobs"))
            option("Монгол   /   English",switch_language)
        "mode":
            option("Ихтамир • LC80 туршилт" if mn else "Ikhtamir • LC80 demo",play.bind("ikhtamir","Town"))
            var saved := FileAccess.file_exists(SLOTS.career)
            option(("Малчин" if mn else "Career")+("   •   ₮10,000" if not saved else "   •   ↻"),select_slot.bind("career"),true)
            option("Чөлөөт аялал" if mn else "Free ride",navigate.bind("spawn"))
            var has_trip := FileAccess.file_exists(SLOTS.free)
            option(("Аяллаа үргэлжлүүлэх" if mn else "Resume free ride") if has_trip else ("Хадгалдаг аялал" if mn else "Persistent free ride"),select_slot.bind("free"))
            option("Онлайн   /   Өрөө" if mn else "Online   /   Rooms",play.bind("online",""))
            option("Сонгодог горим" if mn else "Classic",begin.bind(false))
            option("Автомат хадгалалт" if mn else "Load autosave",begin.bind(true)).disabled = not FileAccess.file_exists("user://steppe_auto.cfg")
        "garage":
            var price := 5000 if model==0 else int(Career.PRICE[model])
            var types := ["Бартаат зам","Бартаат зам","SUV","Хайбрид","Хайбрид","","Ачаа"] if mn else ["4×4","4×4","SUV","Hybrid","Hybrid","","Truck"]
            help.text = "%s   •   ₮%d   •   %s ×%.2f" % [types[model],price,"Хүч" if mn else "Power",Career.POWER[model]]
            for index in CARS:
                option(Career.FLEET[index],select_car.bind(index),index==model)
            option("Туршиж жолоодох" if mn else "Test drive",navigate.bind("spawn"))
        "lc80":
            help.text="LC80   /   360°"
            var names:=["A · VX Classic","B · Standard","C · VX Premium"]
            for i in names.size():
                option(names[i],preview_lc80.bind(i),i==lc_grade)
            option("Салон" if mn else "Interior",navigate.bind("interior"))
            option("Туршиж жолоодох" if mn else "Test drive",navigate.bind("spawn"))
        "interior":
            help.text="LC80   /   "+("Салон" if mn else "Interior")
            var styles=preload("res://scripts/vehicles/fleet_cabin.gd").STYLES
            for i in styles.size():
                option(styles[i],choose_interior.bind(i),i==lc_cabin)
            option("Туршиж жолоодох" if mn else "Test drive",navigate.bind("spawn"))
        "driver":
            help.text = "Шинэ малчны дүр" if mn else "New career character"
            option((("Эмэгтэй" if mn else "Female") if female else ("Эрэгтэй" if mn else "Male"))+"   ↔",change_driver)
            for key in ["Deel","Hat","Boots"]:
                var caption:String = {"Deel":"Дээл","Hat":"Малгай","Boots":"Гутал"}[key] if mn else key
                option(caption,wear.bind(key),Settings.values["wear_"+key])
        "spawn":
            help.text = "Туршилтын аялал   •   Хадгалахгүй" if mn else "Test drive   •   Unsaved"
            for i in PLACES.size():
                var place_button := option(NAMES[i] if mn else PLACES[i],play.bind("ride",PLACES[i]))
                thumbnail(place_button,i)
        "jobs":
            help.text = "Малчны замнал" if mn else "Career routes"
            option("Сүү хүргэх   •   ₮2,500" if mn else "Milk delivery   •   ₮2,500",play.bind("job","Plot"))
            option("Машин авах   •   Гарааш" if mn else "Buy a vehicle   •   Garage",play.bind("job","Garage"))
            option("Түлш нөөцлөх   •   ШТС" if mn else "Stock fuel   •   Station",play.bind("job","Fuel"))
            var routes := [1,0,4]
            for i in routes.size():
                thumbnail(column.get_child(-3+i),routes[i])
    if page!="home":
        option("←   Буцах" if mn else "←   Back",navigate.bind("lc80" if page=="interior" else "garage" if page=="lc80" else ("mode" if page=="spawn" else "home")))
    UI.reveal(column)

func play(kind:String, place:String) -> void:
    if waiting: return
    launch = {"kind":kind,"place":place,"model":model,"lc_grade":lc_grade,"lc_cabin":lc_cabin}
    select_slot("career" if kind=="job" else "")

func select_slot(key:String) -> void:
    if waiting: return
    slot=key
    begin(false)

func begin(saved: bool) -> void:
    if waiting: return
    resume = saved
    waiting = true
    for child in column.get_children():
        if child is Button: child.hide()
    help.text = "Ачаалж байна…" if language=="mn" else "Loading…"
    column.move_child(progress,-1)
    showroom.set_driver(false)
    progress.visible = waiting
    # Display the current stage, not a simulated byte percentage.
    progress.indeterminate = true
    progress.show_percentage = false
    await get_tree().process_frame
    await get_tree().process_frame
    var packed:=ResourceLoader.load(SCENE,"PackedScene") as PackedScene
    if packed:
        help.text = "Орчныг бэлдэж байна…" if language=="mn" else "Preparing the world…"
        await get_tree().process_frame
    open_world(packed)

func open_world(packed:PackedScene) -> void:
    var tree := get_tree()
    tree.set_meta("avatar_female",female)
    tree.set_meta("resume_auto",resume)
    if not launch.is_empty(): tree.set_meta("showroom_launch",launch)
    if slot!="": tree.set_meta("nomad_slot",slot)
    var result:=tree.change_scene_to_packed(packed) if packed else ERR_CANT_OPEN
    if result != OK:
        waiting = false
        progress.hide()
        for key in ["showroom_launch","nomad_slot","resume_auto","avatar_female"]:
            if tree.has_meta(key): tree.remove_meta(key)
        slot = ""
        launch = {}
        translate_menu()
        help.text = "Load failed"

func _draw() -> void:
    var sky := Gradient.new()
    sky.colors = PackedColorArray([Color("#071331"),Color("#4467b6"),Color("#ff9982"),Color("#131c3a")])
    sky.offsets = PackedFloat32Array([0,0.38,0.64,1])
    for i in 256:
        draw_rect(Rect2(0,size.y*i/256,size.x,size.y/256+1),sky.sample(i/255.0))
    var sun := size*Vector2(0.765,0.46)
    for ring in range(12,0,-1):
        draw_circle(sun,size.y*(0.105+ring*0.013),Color(1,0.63,0.49,0.029))
    draw_circle(sun,size.y*0.105,Color("#fff2ce"),true,-1,true)
    var colors := ["#52629a","#344e84","#203966","#132747","#0a152c"]
    for layer in colors.size():
        var ridge := PackedVector2Array([Vector2(0,size.y)])
        for i in 241:
            var x := i/240.0
            var elevation := 0.52+layer*0.085+0.047*sin(14*x+layer*2)
            elevation += (0.033*sin(37*x+layer)+0.008*sin(135*x))*(1.0-layer*0.21)
            ridge.append(Vector2(x,elevation)*size)
        ridge.append(size)
        draw_colored_polygon(ridge,Color(colors[layer]))
    var shade := Color("#070e1a")
    var clear := Color(shade,0.0)
    var left := Vector2(size.x*0.31,0)
    var right := Vector2(size.x*0.74,0)
    var down := Vector2(0,size.y)
    draw_rect(Rect2(Vector2.ZERO,left+down),shade)
    draw_polygon(PackedVector2Array([left,right,right+down,left+down]),
        PackedColorArray([shade,clear,clear,shade]))

func thumbnail(button:Button, index:int) -> void:
    for state in ["normal","pressed","hover","focus"]:
        button.get_theme_stylebox(state).content_margin_left = 100
    button.draw.connect(draw_place.bind(button,index))

func draw_place(button:Button, index:int) -> void:
    var skies := ["#ffbe84","#79cdd9","#97bbef","#e3899b","#ffc482","#9bbaff"]
    var hills := ["#493d60","#1a615b","#455886","#293d67","#c7763f","#236471"]
    var ink := Color(hills[index])
    button.draw_set_transform(Vector2(8,7))
    button.draw_rect(Rect2(0,0,80,34),Color(skies[index]))
    button.draw_circle(Vector2(58,10),6,Color("#fff2c8"))
    button.draw_colored_polygon(PackedVector2Array([Vector2(0,22),Vector2(21,8),Vector2(37,18),Vector2(59,13),Vector2(80,24),Vector2(80,34),Vector2(0,34)]),ink.lightened(0.22))
    button.draw_rect(Rect2(0,25,80,9),ink)
    if index in [0,3]:
        for i in 6:
            var h := 5+(i*7)% (17 if index==3 else 7)
            button.draw_rect(Rect2(4+12*i,26-h,10,h),ink)
            button.draw_rect(Rect2(7+12*i,28-h,3,2),Color("#ffe5ae"))
    elif index in [1,5]:
        for i in 7:
            var x := 6+i*11
            button.draw_colored_polygon(PackedVector2Array([Vector2(x-6,27),Vector2(x,6+i%3*5),Vector2(x+6,27)]),ink)
    else:
        button.draw_colored_polygon(PackedVector2Array([Vector2(25,34),Vector2(49,24),Vector2(52,24),Vector2(52,34)]),Color("#eee4d7"))
        if index==2:
            button.draw_colored_polygon(PackedVector2Array([Vector2(12,14),Vector2(21,8),Vector2(31,14)]),Color.WHITE)
    button.draw_set_transform(Vector2.ZERO)
