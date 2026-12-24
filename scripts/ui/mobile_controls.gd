extends CanvasLayer

var clutch: float = 0.0
var gas: float = 0.0
var braking: float = 0.0
var steering_input: float = 0.0

@onready var vehicle = get_parent()

func _ready() -> void:
    layer = 5

    var root := Control.new()
    add_child(root)
    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var panel := VBoxContainer.new()
    root.add_child(panel)
    panel.set_anchors_and_offsets_preset(
        Control.PRESET_BOTTOM_WIDE
    )
    panel.offset_top = -165
    panel.offset_left = 15
    panel.offset_right = -15
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var gears := HBoxContainer.new()
    panel.add_child(gears)

    for gear in [1, 2, 3, 4, 0, -1]:
        var button := Button.new()
        button.text = str(gear)

        if gear == 0:
            button.text = "N"
        elif gear == -1:
            button.text = "R"

        button.custom_minimum_size = Vector2(50, 42)
        button.focus_mode = Control.FOCUS_NONE
        button.pressed.connect(
            select_gear.bind(gear)
        )
        gears.add_child(button)

    var ignition := Button.new()
    ignition.text = "START / STOP"
    ignition.focus_mode = Control.FOCUS_NONE
    ignition.pressed.connect(toggle_engine)
    gears.add_child(ignition)

    var camera := Button.new()
    camera.text = "CAM"
    camera.focus_mode = Control.FOCUS_NONE
    camera.pressed.connect(toggle_camera)
    gears.add_child(camera)

    add_slider(panel, "CLUTCH", 0, 100, set_clutch)
    add_slider(panel, "BRAKE", 0, 100, set_brake)
    add_slider(panel, "GAS", 0, 100, set_gas)
    add_slider(panel, "STEERING", -100, 100, set_steering)

func add_slider(
    parent: Control,
    title: String,
    minimum: float,
    maximum: float,
    callback: Callable
) -> void:
    var row := HBoxContainer.new()
    parent.add_child(row)

    var label := Label.new()
    label.text = title
    label.custom_minimum_size.x = 100
    row.add_child(label)

    var slider := HSlider.new()
    slider.min_value = minimum
    slider.max_value = maximum
    slider.step = 1
    slider.value = 0
    slider.custom_minimum_size.y = 24
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    slider.focus_mode = Control.FOCUS_NONE
    slider.value_changed.connect(callback)
    row.add_child(slider)

func set_clutch(value: float) -> void:
    clutch = value / 100.0

func set_brake(value: float) -> void:
    braking = value / 100.0

func set_gas(value: float) -> void:
    gas = value / 100.0

func set_steering(value: float) -> void:
    steering_input = -value / 100.0

func select_gear(gear: int) -> void:
    vehicle.motor.clutch = maxf(
        clutch, vehicle.clutch_input
    )
    vehicle.motor.shift_gear(gear)

func toggle_engine() -> void:
    if vehicle.motor.running:
        vehicle.motor.stop_engine()
    else:
        vehicle.motor.start_engine()

func toggle_camera() -> void:
    var event := InputEventKey.new()
    event.physical_keycode = KEY_C
    event.pressed = true
    vehicle.get_node("Visual")._unhandled_key_input(event)
