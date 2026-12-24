extends Control

const SCENE := "res://scenes/world/open_world_v6.tscn"
var language := "mn"
var resume := false
var waiting := false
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
    column.add_theme_constant_override("separation",12)
    var icon := TextureRect.new()
    icon.texture = preload("res://assets/nomad.svg")
    icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    icon.custom_minimum_size.y = 132
    column.add_child(icon)
    var title := Label.new()
    title.text = "NOMAD LIFE SIMULATOR"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size",38)
    title.modulate = Color("#ffd082")
    column.add_child(title)
    var lang := Button.new()
    lang.text = "Монгол  /  English"
    for button in [start,load_game,lang]:
        column.add_child(button)
        button.custom_minimum_size.y = 42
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
    start.text = "Шинээр эхлэх" if mn else "New journey"
    load_game.text = "Автомат хадгалалтаас үргэлжлүүлэх" if mn else "Continue autosave"
    help.text = "E • Машинаас буух   M • Цэс   G • Морь\nАлтан тэмдэг рүү очоод зогсож Job товчийг дарна." if mn else "E • Exit car   M • Menu   G • Ride\nStop at the gold marker and press Job."

func begin(saved: bool) -> void:
    if waiting: return
    resume = saved
    waiting = ResourceLoader.load_threaded_request(SCENE) == OK
    progress.visible = waiting
    if not waiting: help.text = "Load failed"

func _process(_delta: float) -> void:
    if not waiting: return
    var values := []
    var status := ResourceLoader.load_threaded_get_status(SCENE,values)
    if not values.is_empty(): progress.value = values[0]*100
    if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
    waiting = false
    if status != ResourceLoader.THREAD_LOAD_LOADED:
        help.text = "Load failed"
        return
    var tree := get_tree()
    tree.set_meta("resume_auto",resume)
    tree.change_scene_to_packed(ResourceLoader.load_threaded_get(SCENE))
