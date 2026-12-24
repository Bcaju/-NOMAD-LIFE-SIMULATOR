extends Control

var axis := Vector2.ZERO
var pointer := -99
var owner_rider
const RADIUS := 82.0

func _ready() -> void:
    mouse_filter = MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
    position = Vector2(34,get_viewport_rect().size.y-230)
    size = Vector2(194,194)
    visibility_changed.connect(reset)

func reset() -> void:
    pointer = -99
    axis = Vector2.ZERO
    queue_redraw()

func press(id: int, p: Vector2) -> void:
    if pointer != -99 or p.distance_to(size/2)>98: return
    pointer = id
    drag(id,p)

func drag(id: int, p: Vector2) -> void:
    if pointer!=id: return
    var offset := (p-size/2)/RADIUS
    axis = offset.normalized()*clampf((offset.length()-0.12)/0.88,0,1)
    queue_redraw()

func _input(event: InputEvent) -> void:
    if not is_visible_in_tree() or owner_rider.locked or event.device == -1: return
    var e := make_input_local(event)
    var id := -1
    if e is InputEventScreenTouch or e is InputEventScreenDrag: id = e.index
    if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT):
        if e.pressed: press(id,e.position)
        elif id==pointer: reset()
    elif e is InputEventScreenDrag or e is InputEventMouseMotion: drag(id,e.position)
    if pointer == id: get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
    if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]: reset()

func _draw() -> void:
    var c := size/2
    draw_circle(c,RADIUS,Color("#a0101f2b"))
    draw_arc(c,RADIUS,0,TAU,64,Color("#aaadcbd4"),2,true)
    for i in range(4):
        var a := PI*0.5*i
        draw_arc(c,71,a-0.08,a+0.08,8,Color("#cee1e7"),4,true)
    draw_circle(c+axis*58,32,Color("#d2274657"))
    draw_arc(c+axis*58,32,0,TAU,48,Color("#61e3c1"),3,true)
