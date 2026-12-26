extends CanvasLayer
const UI = preload("res://scripts/ui/interface.gd")
var tab_buttons := {}

var overlay: ColorRect
var content: VBoxContainer
var fps_label: Label
var active_tab := "Controls"
var scroll:=ScrollContainer.new()
var columns:=HBoxContainer.new()
var car
const BLUE:=Color("#148db7")

func caption(mn:String,en:String) -> String:
    return mn if Settings.values.language=="mn" else en

func style(b:Button,selected:bool) -> void:
    b.custom_minimum_size.y=52
    b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    b.add_theme_font_size_override("font_size",19)
    for state in ["normal","hover","pressed","focus"]:
        var box:=StyleBoxFlat.new()
        box.bg_color=BLUE if selected else Color("#f4f8fa")
        if state=="pressed": box.bg_color=Color("#95d6ed")
        if state=="focus": box.bg_color=Color.TRANSPARENT
        b.add_theme_stylebox_override(state,box)
        b.add_theme_color_override("font_"+state+"_color",Color.WHITE if selected else Color("#14212b"))
    b.add_theme_color_override("font_color",Color.WHITE if selected else Color("#14212b"))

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
    overlay.color = Color("#060a1075")
    add_child(overlay)

    overlay.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var root:=VBoxContainer.new()
    overlay.add_child(root)
    root.anchor_left=0.105
    root.anchor_right=0.895
    root.anchor_top=0.065
    root.anchor_bottom=0.935
    root.add_theme_constant_override("separation",0)
    var tabs:=HBoxContainer.new()
    tabs.add_theme_constant_override("separation",1)
    root.add_child(tabs)
    for key in ["Controls","Graphics","Car","Other"]:
        var b:=Button.new()
        tabs.add_child(b)
        tab_buttons[key]=b
        b.pressed.connect(show_tab.bind(key))
    var panel:=PanelContainer.new()
    var box:=StyleBoxFlat.new()
    box.bg_color=Color("#14181df5")
    box.set_content_margin_all(18)
    panel.add_theme_stylebox_override("panel",box)
    panel.size_flags_vertical=Control.SIZE_EXPAND_FILL
    root.add_child(panel)
    scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
    panel.add_child(scroll)
    columns.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    columns.add_theme_constant_override("separation",36)
    scroll.add_theme_constant_override("scrollbar_h_separation",12)
    scroll.add_child(columns)
    var footer:=HBoxContainer.new()
    root.add_child(footer)
    var reset:=Button.new()
    reset.text="RESET DEFAULTS"
    footer.add_child(reset)
    style(reset,false)
    reset.pressed.connect(reset_settings)
    var gap:=Control.new()
    gap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    footer.add_child(gap)
    var resume:=Button.new()
    resume.text="RESUME GAME"
    footer.add_child(resume)
    style(resume,false)
    resume.pressed.connect(toggle_menu)
    overlay.hide()
    show_tab("Controls")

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
        if not is_instance_valid(car) and get_tree().current_scene:
            car=get_tree().current_scene.get_node_or_null("UAZ")
        previous_pause = get_tree().paused
        get_tree().paused = true
        show_tab(active_tab)
    else:
        get_tree().paused = previous_pause

var marks:Dictionary={}

func mark(selected:bool,radio:bool) -> ImageTexture:
    var key:=int(selected)+2*int(radio)
    if marks.has(key): return marks[key]
    var img:=Image.create(26,26,false,Image.FORMAT_RGBA8)
    for x in 26:
        for y in 26:
            var p:=Vector2(x,y)
            var d:=p.distance_to(Vector2(12.5,12.5)) if radio else maxf(absf(x-12.5),absf(y-12.5))
            if d>11.5: continue
            var ink:=Color("#56c4ea") if d>=9 else Color("#102431")
            if selected and radio and d<=6: ink=Color.WHITE
            if selected and not radio:
                ink=BLUE
                var a:=Geometry2D.get_closest_point_to_segment(p,Vector2(5,13),Vector2(10,18))
                var b:=Geometry2D.get_closest_point_to_segment(p,Vector2(10,18),Vector2(21,6))
                if minf(a.distance_to(p),b.distance_to(p))<=1.7: ink=Color.WHITE
            img.set_pixel(x,y,ink)
    marks[key]=ImageTexture.create_from_image(img)
    return marks[key]

func checkbox() -> CheckBox:
    var box:=CheckBox.new()
    box.add_theme_constant_override("h_separation",10)
    for radio in [false,true]:
        var prefix: String="radio_" if radio else ""
        box.add_theme_icon_override(prefix+"checked",mark(true,radio))
        box.add_theme_icon_override(prefix+"unchecked",mark(false,radio))
    return box

func column(title:String) -> void:
    content=VBoxContainer.new()
    content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    content.add_theme_constant_override("separation",7)
    columns.add_child(content)
    var heading:=Label.new()
    heading.text=title
    heading.add_theme_color_override("font_color",Color("#62d3fa"))
    heading.add_theme_font_size_override("font_size",18)
    content.add_child(heading)

func show_tab(tab:String) -> void:
    active_tab=tab
    var names:Dictionary={"Controls":caption("УДИРДЛАГА","INTERFACE"),"Graphics":caption("ДҮРС","GRAPHICS"),"Car":caption("МАШИН","CAR"),"Other":caption("БУСАД","OTHER")}
    for key in tab_buttons:
        tab_buttons[key].text=names[key]
        style(tab_buttons[key],key==tab)
    for child in columns.get_children():
        columns.remove_child(child)
        child.queue_free()
    scroll.scroll_vertical=0
    match tab:
        "Graphics":
            column(caption("Дэлгэц","Display"))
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

            column(caption("Орчин","Environment"))
            add_slider("Shadow distance", "shadow_distance",
                25, 200, 25)

            add_options("Texture filtering", "texture_filter",
                ["Low", "Medium", "High"],
                [0, 1, 2])

            add_toggle("VSync", "vsync")
            add_toggle(caption("Хөнгөн горим • 30 FPS","Performance • 30 FPS"), "performance_mode")

            add_slider("Render distance", "render_distance",
                100, 1000, 50)

            add_toggle("Shadows", "shadows")
            add_toggle("Fog", "fog")

            add_options("Anti-aliasing", "msaa",
                ["OFF", "2x MSAA", "4x MSAA"],
                [0, 1, 2])

        "Controls":
            column(caption("Жолоодлого","Steering"))
            var group:=ButtonGroup.new()
            for index in [1,0,2]:
                var choice:=checkbox()
                choice.text=tr(["Wheel","Arrow","Tilt"][index])
                choice.button_group=group
                choice.button_pressed=Settings.values.steering_mode==index
                choice.custom_minimum_size.y=42
                choice.pressed.connect(Settings.set_value.bind("steering_mode",index))
                content.add_child(choice)
            add_slider("Steering sensitivity","steering_sensitivity",30,150,5)
            add_slider("Control opacity","control_opacity",20,100,5)
            add_slider("Touch size","touch_size",75,110,5)
            add_slider("Wheel inset","wheel_inset",0,70,5)
            add_slider("Pedal lift","pedal_lift",0,36,3)
            column(caption("Дэлгэцийн товч","HUD"))
            add_toggle("FPS counter","fps_counter")
            add_toggle(caption("Бараан товч","Dark buttons"),"dark_buttons")
            add_toggle(caption("Хурдны нэгж • mph","HUD speed • mph"),"mph")
            add_toggle(caption("Хийн дөрөө • аналог","Analog accelerator"),"analog_gas")
            add_toggle(caption("Тоормос • аналог","Analog brake"),"analog_brake")
            add_toggle(caption("Авцуулах холбоо • аналог","Analog clutch"),"analog_clutch")
            add_toggle("Жижиг HUD" if Settings.values.language=="mn" else "Compact HUD","small_hud")
            add_toggle("Арын толь" if Settings.values.language=="mn" else "Rear mirror","rear_view")
            add_toggle("Жолоочийн гар" if Settings.values.language=="mn" else "Driver hands","hands")
            add_toggle("Mobile controls", "mobile_controls")
        "Car":
            column(caption("Жолоодлогын туслах","Driving assists"))
            add_toggle("ABS","abs_enabled")
            add_toggle("TCS","tcs")
            add_toggle("ESP","esp")
            add_toggle(caption("Хазайлт тогтворжуулах","Roll stabilization"),"anti_roll")
            add_toggle(caption("Хурдаас хамаарах жолоо","Speed-adaptive steering"),"speed_steer")
            add_options("Wipers","wipers",[caption("Автомат","Automatic"),"Off","On"],[0,1,2])
            add_slider("Clutch release speed","clutch_speed",20,150,5)
            if is_instance_valid(car):
                var auto:=checkbox()
                auto.text=caption("Автомат хурдны хайрцаг","Automatic transmission")
                auto.custom_minimum_size.y=44
                auto.button_pressed=car.transmission.automatic
                auto.disabled=car.linear_velocity.length()>0.45
                auto.toggled.connect(func(on):
                    if not car.transmission.switch(car,on): auto.set_pressed_no_signal(car.transmission.automatic))
                content.add_child(auto)
                var drive:=OptionButton.new()
                for label in ["2H  •  RWD","4H  •  AWD","4L  •  LOW"]: drive.add_item(label)
                drive.select(car.drive_mode)
                drive.disabled=car.linear_velocity.length()>0.5 or car.motor.gear!=0
                drive.custom_minimum_size.y=42
                drive.item_selected.connect(func(index):
                    car.set_drive_mode(index)
                    drive.select(car.drive_mode))
                content.add_child(drive)
                if drive.disabled:
                    var note:=Label.new()
                    note.text=caption("Зогсоод N араанд шилжүүлнэ үү","Stop and select neutral to change drive")
                    content.add_child(note)
            column(caption("Камер","Camera"))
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

        "Other":
            column(caption("Дуу","Sound"))
            add_slider(caption("Дугуйн чимээ","Tyre volume"),"tyre_volume",0,100,5)
            add_slider("Master volume",
                "master_volume", 0, 100, 5)

            add_slider("Engine volume",
                "engine_volume", 0, 100, 5)

            add_toggle("Engine sound", "engine_sound")
            add_toggle("Mute all", "mute")

            column(caption("Хөдөлгөөн","Population"))
            add_slider(caption("Явган зорчигч","Pedestrians"),"pedestrian_count",0,4,1)
            add_slider(caption("Замын хөдөлгөөн","Traffic"),"traffic_count",0,5,1)
            add_toggle("Fullscreen (PC)", "fullscreen")
            add_toggle("FPS counter", "fps_counter")

            var info := Label.new()
            info.text = "Settings are saved automatically."
            content.add_child(info)

func add_toggle(title: String, key: String) -> void:
    var button := checkbox()
    button.custom_minimum_size.y=42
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
    slider.custom_minimum_size.y = 38
    for state in ["slider","grabber_area","grabber_area_highlight"]:
        var track:=StyleBoxFlat.new()
        track.bg_color=Color("#35424b") if state=="slider" else BLUE
        track.content_margin_top=3
        track.content_margin_bottom=3
        slider.add_theme_stylebox_override(state,track)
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
