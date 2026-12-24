extends CanvasLayer

var clutch: float = 0.0
var gas: float = 0.0
var braking: float = 0.0
var steering_input: float = 0.0

var fingers: Dictionary = {}
var surface: Control

var wheel_area: Rect2
var clutch_area: Rect2
var brake_area: Rect2
var gas_area: Rect2
var gear_area: Rect2

var gear_positions: Dictionary = {}
var gear_cursor := Vector2.ZERO

@onready var vehicle = get_parent()

func _ready() -> void:
    layer = 5

    surface = Control.new()
    add_child(surface)
    surface.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )
    surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
    surface.draw.connect(draw_controls)

    get_viewport().size_changed.connect(layout_controls)
    layout_controls()

func layout_controls() -> void:
    var size := get_viewport().get_visible_rect().size
    var w := size.x
    var h := size.y
    var unit := minf(w / 960.0, h / 540.0)

    wheel_area = Rect2(
        Vector2(20, h - 200 * unit),
        Vector2(180, 180) * unit
    )

    clutch_area = Rect2(
        Vector2(w - 310 * unit, h - 125 * unit),
        Vector2(85, 105) * unit
    )

    brake_area = Rect2(
        Vector2(w - 210 * unit, h - 125 * unit),
        Vector2(85, 105) * unit
    )

    gas_area = Rect2(
        Vector2(w - 110 * unit, h - 125 * unit),
        Vector2(85, 105) * unit
    )

    gear_area = Rect2(
        Vector2(w - 210 * unit, h - 320 * unit),
        Vector2(185, 170) * unit
    )

    var p := gear_area.position
    var s := gear_area.size

    gear_positions = {
        1: p + s * Vector2(0.20, 0.20),
        2: p + s * Vector2(0.20, 0.80),
        3: p + s * Vector2(0.50, 0.20),
        4: p + s * Vector2(0.50, 0.80),
        0: p + s * Vector2(0.50, 0.50),
        -1: p + s * Vector2(0.80, 0.80)
    }

func _process(delta: float) -> void:
    surface.visible = Settings.values["mobile_controls"]
    surface.modulate.a = float(
        Settings.values["control_opacity"]
    ) / 100.0

    if not surface.visible:
        clear_controls()
        return

    if not fingers.values().has("clutch"):
        clutch = move_toward(clutch, 0.0, delta * float(Settings.values["clutch_speed"]) / 100.0)

    if not fingers.values().has("gas"):
        gas = move_toward(gas, 0.0, delta * 8.0)

    if not fingers.values().has("brake"):
        braking = move_toward(braking, 0.0, delta * 8.0)

    if not fingers.values().has("wheel"):
        steering_input = move_toward(
            steering_input, 0.0, delta * 3.0
        )

    surface.queue_redraw()

func _input(event: InputEvent) -> void:
    if not Settings.values["mobile_controls"]:
        return

    if event is InputEventScreenTouch:
        if event.pressed:
            begin_touch(event.index, event.position)
        else:
            end_touch(event.index, event.position)

    elif event is InputEventScreenDrag:
        move_touch(event.index, event.position)

    elif event is InputEventMouseButton:
        if event.device == -1:
            return
        if event.button_index == MOUSE_BUTTON_LEFT:
            if event.pressed:
                begin_touch(-1, event.position)
            else:
                end_touch(-1, event.position)

    elif event is InputEventMouseMotion:
        if event.device != -1 and fingers.has(-1):
            move_touch(-1, event.position)

func begin_touch(id: int, pos: Vector2) -> void:
    var target := ""

    if wheel_area.has_point(pos):
        target = "wheel"
    elif clutch_area.has_point(pos):
        target = "clutch"
    elif brake_area.has_point(pos):
        target = "brake"
    elif gas_area.has_point(pos):
        target = "gas"
    elif gear_area.has_point(pos):
        target = "gear"

    if target == "" or fingers.values().has(target):
        return

    fingers[id] = target
    move_touch(id, pos)

func move_touch(id: int, pos: Vector2) -> void:
    if not fingers.has(id):
        return

    match fingers[id]:
        "wheel":
            steering_input = clampf(
                -(pos.x - wheel_area.get_center().x)
                / (wheel_area.size.x * 0.5),
                -1.0, 1.0
            )
        "clutch":
            clutch = pedal_value(clutch_area, pos)
        "brake":
            braking = pedal_value(brake_area, pos)
        "gas":
            gas = pedal_value(gas_area, pos)
        "gear":
            gear_cursor = pos

func pedal_value(area: Rect2, pos: Vector2) -> float:
    return clampf(
        1.0 - (pos.y - area.position.y) / area.size.y,
        0.0, 1.0
    )

func end_touch(id: int, pos: Vector2) -> void:
    if not fingers.has(id):
        return

    if fingers[id] == "gear":
        var nearest: int = 0
        var distance: float = INF

        for gear in gear_positions:
            var d: float = pos.distance_to(
                gear_positions[gear]
            )
            if d < distance:
                distance = d
                nearest = gear

        if gear_area.has_point(pos):
            if distance < gear_area.size.x * 0.18:
                vehicle.motor.clutch = maxf(
                    clutch, vehicle.clutch_input
                )
                vehicle.motor.shift_gear(nearest)

    fingers.erase(id)

func draw_controls() -> void:
    var center := wheel_area.get_center()
    var radius := wheel_area.size.x * 0.44
    var angle := -steering_input * 1.6

    surface.draw_arc(
        center, radius, 0, TAU, 48,
        Color("#202622"), radius * 0.19, true
    )

    for i in range(3):
        var a := angle + float(i) * TAU / 3.0
        var tip := center + Vector2.from_angle(a) * radius
        surface.draw_line(
            center, tip, Color("#252b26"),
            radius * 0.12, true
        )

    surface.draw_circle(
        center, radius * 0.27, Color("#343c35")
    )

    draw_pedal(clutch_area, "CLUTCH", clutch)
    draw_pedal(brake_area, "BRAKE", braking)
    draw_pedal(gas_area, "GAS", gas)

    surface.draw_rect(
        gear_area, Color(0.08, 0.11, 0.09, 0.8)
    )

    var line_color := Color("#899187")

    surface.draw_line(
        gear_positions[1], gear_positions[2],
        line_color, 5.0, true
    )

    surface.draw_line(
        gear_positions[3], gear_positions[4],
        line_color, 5.0, true
    )

    var left: Vector2 = (
        gear_positions[1] + gear_positions[2]
    ) * 0.5

    var right := Vector2(
        gear_positions[-1].x, gear_positions[0].y
    )

    surface.draw_line(left, right, line_color, 5.0, true)
    surface.draw_line(
        right, gear_positions[-1], line_color, 5.0, true
    )

    for gear in gear_positions:
        var label := str(gear)
        if gear == -1:
            label = "R"
        elif gear == 0:
            label = "N"

        surface.draw_string(
            ThemeDB.fallback_font,
            gear_positions[gear] + Vector2(9, -7),
            label, HORIZONTAL_ALIGNMENT_LEFT,
            -1, 14, Color.WHITE
        )

    var knob: Vector2 = gear_positions.get(
        vehicle.motor.gear, gear_positions[0]
    )

    if fingers.values().has("gear"):
        knob = gear_cursor

    surface.draw_circle(knob, 12, Color("#c0c7bc"))
    surface.draw_circle(knob, 7, Color("#303630"))

func draw_pedal(
    area: Rect2,
    title: String,
    value: float
) -> void:
    surface.draw_rect(area, Color(0.08, 0.10, 0.09, 0.8))

    var fill_area := Rect2(
        area.position + Vector2(0, area.size.y * (1.0 - value)),
        Vector2(area.size.x, area.size.y * value)
    )

    surface.draw_rect(fill_area, Color(0.3, 0.6, 0.35, 0.7))

    for i in range(5):
        var y := area.position.y + area.size.y * (i + 1) / 7.0
        surface.draw_line(
            Vector2(area.position.x + 10, y),
            Vector2(area.end.x - 10, y),
            Color("#7c847a"), 3.0
        )

    surface.draw_string(
        ThemeDB.fallback_font,
        area.position + Vector2(5, area.size.y - 7),
        title, HORIZONTAL_ALIGNMENT_LEFT,
        -1, 12, Color.WHITE
    )

func clear_controls() -> void:
    fingers.clear()
    clutch = 0.0
    gas = 0.0
    braking = 0.0
    steering_input = 0.0

func _notification(what: int) -> void:
    if what == NOTIFICATION_PAUSED:
        clear_controls()

    if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        fingers.clear()
        clutch = 0.0
        gas = 0.0
        braking = 0.0
        steering_input = 0.0
