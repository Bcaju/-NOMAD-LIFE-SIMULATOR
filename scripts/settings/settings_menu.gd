extends CanvasLayer
const UI = preload("res://scripts/ui/interface.gd")
var tab_buttons := {}

var overlay: ColorRect
var content: VBoxContainer
var fps_label: Label
var active_tab := "Graphics"
var opened := false
var previous_pause := false

func _ready() -> void:
    layer = 100
    process_mode = Node.PROCESS_MODE_ALWAYS

    var settings_button := Button.new()
    settings_button.name = "SettingsButton"
    settings_button.text = "SETTINGS"
    add_child(settings_button)

    settings_button.set_anchors_and_offsets_preset(
        Control.PRESET_TOP_RIGHT
    )

    settings_button.offset_left = -120
    settings_button.offset_right = -10
    settings_button.offset_top = 10
    settings_button.offset_bottom = 42
    settings_button.pressed.connect(toggle_menu)

    fps_label = Label.new()
    add_child(fps_label)
    fps_label.position = Vector2(10, 210)
    fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

    overlay = ColorRect.new()
    overlay.color = Color("#0a101d")
    add_child(overlay)

    overlay.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var margin := MarginContainer.new()
    overlay.add_child(margin)
    margin.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    for side in ["left", "right", "top", "bottom"]:
        margin.add_theme_constant_override(
            "margin_" + side, 12
        )

    var root := VBoxContainer.new()
    margin.add_child(root)

    var header := Label.new()
    header.text = "NOMAD LIFE  /  SETTINGS"
    header.add_theme_font_size_override("font_size", 20)
    root.add_child(header)

    var body := HBoxContainer.new()
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(body)

    var tabs := VBoxContainer.new()
    tabs.custom_minimum_size.x = 105
    body.add_child(tabs)

    for tab in ["Graphics", "Controls", "Camera", "Audio", "General"]:
        var button := Button.new()
        button.text = tab
        button.custom_minimum_size.y = 38
        tab_buttons[tab] = button
        tabs.add_child(button)
        button.pressed.connect(show_tab.bind(tab))

    var scroll := ScrollContainer.new()
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body.add_child(scroll)

    content = VBoxContainer.new()
    content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    content.add_theme_constant_override("separation", 10)
    scroll.add_child(content)

    var footer := HBoxContainer.new()
    root.add_child(footer)

    var reset := Button.new()
    reset.text = "RESET DEFAULTS"
    reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    footer.add_child(reset)
    reset.pressed.connect(reset_settings)

    var resume := Button.new()
    resume.text = "RESUME GAME"
    resume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    UI.apply(reset)
    UI.apply(resume,true)
    resume.custom_minimum_size.y = 44
    footer.add_child(resume)
    resume.pressed.connect(toggle_menu)

    overlay.hide()
    show_tab("Graphics")

func _process(_delta: float) -> void:
    fps_label.visible = (
        Settings.values["fps_counter"] and not opened
    )
    if fps_label.visible:
        fps_label.text = "%d FPS  •  3D %d%%" % [Engine.get_frames_per_second(),roundi(get_window().scaling_3d_scale*100)]

func _input(event: InputEvent) -> void:
    if event is InputEventKey:
        if event.pressed and not event.echo:
            if event.physical_keycode == KEY_ESCAPE:
                get_viewport().set_input_as_handled()
                toggle_menu()

func toggle_menu() -> void:
    opened = not opened
    overlay.visible = opened

    if opened:
        previous_pause = get_tree().paused
        get_tree().paused = true
        show_tab(active_tab)
    else:
        get_tree().paused = previous_pause

func show_tab(tab: String) -> void:
    active_tab = tab
    for key in tab_buttons:
        UI.apply(tab_buttons[key],key==tab)

    for child in content.get_children():
        content.remove_child(child)
        child.queue_free()

    var heading := Label.new()
    heading.text = tr(tab) + " • " + tr("SETTINGS")
    heading.add_theme_font_size_override("font_size", 18)
    content.add_child(heading)

    match tab:
        "Graphics":
            add_options("Quality", "quality",
                ["Low", "Medium", "High", "Ultra"],
                [0, 1, 2, 3])

            add_options("Resolution", "resolution",
                ["640x360", "960x540", "1280x720", "1920x1080"],
                [0, 1, 2, 3])

            add_options("Terrain quality", "terrain_quality",
                ["Very Low", "Low", "Medium", "High", "Ultra"],
                [0, 1, 2, 3, 4])

            add_slider("Render scale (%)", "render_scale",
                25, 100, 5)

            add_toggle("Автомат нягтрал" if Settings.values.language=="mn" else "Adaptive 3D scale", "adaptive_scale")
            add_options("FPS limit", "fps_limit",
                ["15 FPS", "20 FPS", "30 FPS", "45 FPS",
                 "60 FPS", "90 FPS", "120 FPS", "Unlimited"],
                [15, 20, 30, 45, 60, 90, 120, 0])

            add_slider("Shadow distance", "shadow_distance",
                25, 200, 25)

            add_options("Texture filtering", "texture_filter",
                ["Low", "Medium", "High"],
                [0, 1, 2])

            add_toggle("VSync", "vsync")
            add_toggle("Potato • Chromebook / 30 FPS", "performance_mode")

            add_slider("Render distance", "render_distance",
                100, 1000, 50)

            add_toggle("Shadows", "shadows")
            add_toggle("Fog", "fog")

            add_options("Anti-aliasing", "msaa",
                ["OFF", "2x MSAA", "4x MSAA"],
                [0, 1, 2])

        "Controls":
            add_options("Steering", "steering_mode", ["Wheel", "Arrow", "Tilt"], [0,1,2])
            add_slider("Touch size","touch_size",75,110,5)
            add_slider("Wheel inset","wheel_inset",0,70,5)
            add_slider("Pedal lift","pedal_lift",0,36,3)
            add_options("Wipers","wipers",["Auto","Off","On"],[0,1,2])
            add_toggle("Жижиг HUD" if Settings.values.language=="mn" else "Compact HUD","small_hud")
            add_toggle("Арын толь" if Settings.values.language=="mn" else "Rear mirror","rear_view")
            add_toggle("Жолоочийн гар" if Settings.values.language=="mn" else "Driver hands","hands")
            add_slider("Steering sensitivity",
                "steering_sensitivity", 30, 150, 5)

            add_slider("Control opacity",
                "control_opacity", 20, 100, 5)

            add_slider("Clutch release speed",
                "clutch_speed", 20, 150, 5)

            add_toggle("Mobile controls", "mobile_controls")

        "Camera":
            add_options("View", "camera_mode",
                ["Orbit", "Cockpit", "Hood", "Bumper", "Top", "Cinematic"],
                [0, 1, 2, 3, 4, 5])
            add_slider("Field of view", "camera_fov", 50, 110, 5)
            add_slider("Look sensitivity", "camera_sensitivity", 25, 200, 5)
            add_slider("Distance (m)", "camera_distance", 3, 16, 1)
            add_slider("Height (m)", "camera_height", 2, 8, 1)
            add_slider("Smoothing", "camera_smoothing", 0, 15, 1)
            add_toggle("Auto recenter", "camera_recenter")
            add_toggle("Terrain collision", "camera_collision")
            add_toggle("Invert horizontal", "camera_invert_x")
            add_toggle("Invert vertical", "camera_invert_y")
            add_toggle("Touch orbit", "camera_touch")

        "Audio":
            add_slider("Master volume",
                "master_volume", 0, 100, 5)

            add_slider("Engine volume",
                "engine_volume", 0, 100, 5)

            add_toggle("Engine sound", "engine_sound")
            add_toggle("Mute all", "mute")

        "General":
            add_toggle("Fullscreen (PC)", "fullscreen")
            add_toggle("FPS counter", "fps_counter")

            var info := Label.new()
            info.text = "Settings are saved automatically."
            content.add_child(info)

func add_toggle(title: String, key: String) -> void:
    var button := CheckButton.new()
    button.text = title
    button.button_pressed = bool(Settings.values[key])
    content.add_child(button)

    button.toggled.connect(
        func(value: bool):
            Settings.set_value(key, value)
    )

func add_slider(
    title: String, key: String,
    minimum: float, maximum: float, step: float
) -> void:
    var label := Label.new()
    label.text = tr(title) + ": " + str(Settings.values[key])
    content.add_child(label)

    var slider := HSlider.new()
    slider.min_value = minimum
    slider.max_value = maximum
    slider.step = step
    slider.value = float(Settings.values[key])
    slider.custom_minimum_size.y = 26
    content.add_child(slider)

    slider.value_changed.connect(
        func(value: float):
            label.text = tr(title) + ": " + str(int(value))
            Settings.set_value(key, int(value))
    )

func add_options(
    title: String, key: String,
    labels: Array, options: Array
) -> void:
    var label := Label.new()
    label.text = title
    content.add_child(label)

    var dropdown := OptionButton.new()
    UI.apply(dropdown)
    content.add_child(dropdown)

    for item in labels:
        dropdown.add_item(str(item))

    dropdown.select(
        maxi(0, options.find(Settings.values[key]))
    )

    dropdown.item_selected.connect(
        func(index: int):
            if key == "quality":
                Settings.set_quality(index)
                show_tab.call_deferred(active_tab)
            else:
                Settings.set_value(key, options[index])
    )

func reset_settings() -> void:
    Settings.reset_defaults()
    show_tab(active_tab)
