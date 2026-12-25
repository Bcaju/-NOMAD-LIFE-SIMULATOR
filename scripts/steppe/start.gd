extends Control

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
    var backdrop := ColorRect.new()
    backdrop.color = Color("#102932")
    backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    add_child(backdrop)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    add_child(center)
    center.add_child(column)
    column.add_theme_constant_override("separation",8)
    var icon := TextureRect.new()
    icon.texture = preload("res://assets/nomad.svg")
    icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    icon.custom_minimum_size.y = 76
    column.add_child(icon)
    var title := Label.new()
    title.text = "NOMAD LIFE   /   0.55"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size",38)
    title.modulate = Color("#ffd082")
    column.add_child(title)
    var lang := Button.new()
    lang.text = "Монгол  /  English"
    column.add_child(avatar)
    avatar.add_item("Малчин   /   Эрэгтэй")
    avatar.add_item("Малчин   /   Эмэгтэй")
    avatar.visible=not FileAccess.file_exists(SLOTS.career)
    avatar.custom_minimum_size.y=40
    for button in [career,free_mode,start,load_game,lang]:
        column.add_child(button)
        button.custom_minimum_size.y = 44
        var skin:=StyleBoxFlat.new()
        skin.set_corner_radius_all(11)
        skin.bg_color=Color("#216955") if button==career else Color("#203e4d")
        button.add_theme_stylebox_override("normal",skin)
        var hover:=skin.duplicate()
        hover.bg_color=skin.bg_color.lightened(0.12)
        button.add_theme_stylebox_override("hover",hover)
    career.pressed.connect(select_slot.bind("career"))
    free_mode.pressed.connect(select_slot.bind("free"))
    start.pressed.connect(begin.bind(false))
    load_game.pressed.connect(begin.bind(true))
    load_game.disabled = not FileAccess.file_exists("user://steppe_auto.cfg")
    lang.pressed.connect(switch_language)
    column.add_child(help)
    help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
