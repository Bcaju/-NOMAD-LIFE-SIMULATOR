extends Control
const UI = preload("res://scripts/ui/interface.gd")

const SCENE := "res://scenes/world/open_world_v7.tscn"
var language := "mn"
var resume := false
var waiting := false
var slot:=""
var career:=Button.new()
var avatar:=OptionButton.new()
var free_mode:=Button.new()
const SLOTS=preload("res://scripts/steppe/journey.gd").SLOTS
var start := Button.new()
var load_game := Button.new()
var help := Label.new()
var column := VBoxContainer.new()
var progress := ProgressBar.new()

func _ready() -> void:
    language = Settings.values.language
    resized.connect(queue_redraw)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    center.anchor_right = 0.46
    add_child(center)
    center.add_child(column)
    column.custom_minimum_size.x = 370
    column.add_theme_constant_override("separation",10)
    UI.reveal(column)
    var title := Label.new()
    title.text = "NOMAD LIFE"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    title.add_theme_font_size_override("font_size",48)
    title.modulate = Color("#f5f8ff")
    column.add_child(title)
    var lang := Button.new()
    lang.text = "Монгол  /  English"
    UI.apply(avatar)
    column.add_child(avatar)
    avatar.add_item("Малчин   /   Эрэгтэй")
    avatar.add_item("Малчин   /   Эмэгтэй")
    avatar.visible=not FileAccess.file_exists(SLOTS.career)
    avatar.custom_minimum_size.y=40
    for button in [career,free_mode,start,load_game,lang]:
        column.add_child(button)
        button.custom_minimum_size.y = 44
        UI.apply(button,button==career)
        button.alignment = HORIZONTAL_ALIGNMENT_LEFT
        button.custom_minimum_size.y = 50
    career.pressed.connect(select_slot.bind("career"))
    free_mode.pressed.connect(select_slot.bind("free"))
    start.pressed.connect(begin.bind(false))
    load_game.pressed.connect(begin.bind(true))
    load_game.disabled = not FileAccess.file_exists("user://steppe_auto.cfg")
    lang.pressed.connect(switch_language)
    help.modulate = Color("#b3c6de")
    column.add_child(help)
    help.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    column.add_child(progress)
    progress.hide()
    translate_menu()
    if "--smoke" in OS.get_cmdline_user_args(): begin(false)

func switch_language() -> void:
    language = "mn" if language=="en" else "en"
    Settings.set_value("language",language)
    translate_menu()

func translate_menu() -> void:
    var mn := language=="mn"
    avatar.set_item_text(0,"Малчин   /   Эрэгтэй" if mn else "Herder   /   Male")
    avatar.set_item_text(1,"Малчин   /   Эмэгтэй" if mn else "Herder   /   Female")
    career.text=("Малчны амьдрал" if mn else "Career") + (("   •   Үргэлжлүүлэх" if mn else "   •   Continue") if FileAccess.file_exists(SLOTS.career) else "   •   ₮10,000")
    free_mode.text="Чөлөөт горим   •   Бүх машин" if mn else "Free mode   •   All vehicles"
    start.text="Хуучин горим   •   Шинээр" if mn else "Classic   •   New"
    load_game.text = "Автомат хадгалалтаас үргэлжлүүлэх" if mn else "Continue autosave"
    help.text = "Малчин • Цэс → Ажил → Сүү авах\nСумын төв • Цэс → Гарааш   |   O • Утас" if mn else "Career • Menu → Jobs → Milk run\nTown • Menu → Garage   |   O • Phone"

func select_slot(key:String) -> void:
    if waiting: return
    slot=key
    begin(false)

func begin(saved: bool) -> void:
    if waiting: return
    resume = saved
    waiting = true
    progress.visible = waiting
    progress.indeterminate = true
    await get_tree().process_frame
    await get_tree().process_frame
    open_world()

func open_world() -> void:
    var tree := get_tree()
    tree.set_meta("avatar_female",avatar.selected==1)
    tree.set_meta("resume_auto",resume)
    if slot!="": tree.set_meta("nomad_slot",slot)
    if tree.change_scene_to_file(SCENE) != OK:
        waiting = false
        progress.hide()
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
