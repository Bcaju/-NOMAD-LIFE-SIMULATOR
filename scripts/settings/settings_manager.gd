extends Node

const SAVE_PATH = "user://settings.cfg"

const DEFAULTS = {
    "language": "mn",
    "quality": 0,
    "terrain_quality": 1,
    "render_scale": 50,
    "adaptive_scale": false,
    "shadow_distance": 50,
    "texture_filter": 0,
    "vsync": false,
    "performance_mode": false,
    "resolution": 0,
    "fps_limit": 30,
    "render_distance": 150,
    "shadows": false,
    "fog": false,
    "msaa": 0,
    "fullscreen": false,
    "fps_counter": false,
    "master_volume": 80,
    "engine_volume": 100,
    "engine_sound": true,
    "mute": false,
    "steering_mode": 0,
    "steering_sensitivity": 100,
    "control_opacity": 100,
    "dark_buttons":false, "mph":false,
    "analog_gas":true, "analog_brake":true, "analog_clutch":true,
    "speed_steer":true, "anti_roll":true, "abs_enabled":false,
    "tcs":false, "esp":false, "tyre_volume":100,
    "pedestrian_count":4, "traffic_count":5,
    "wear_Deel":true,"wear_Hat":true,"wear_Boots":true,
    "touch_size":100,
    "wheel_inset":0,
    "pedal_lift":0,
    "wipers":0,
    "small_hud":false, "rear_view":true, "hands":true,
    "mobile_controls": true,
    "clutch_speed": 80,
    "camera_mode": 0,
    "camera_fov": 75,
    "camera_sensitivity": 100,
    "camera_distance": 8,
    "camera_height": 4,
    "camera_smoothing": 6,
    "camera_recenter": true,
    "camera_collision": true,
    "camera_invert_x": false,
    "camera_invert_y": false,
    "camera_touch": true
}

var values: Dictionary = DEFAULTS.duplicate()

signal changed

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    load_settings()
    preload("res://scripts/realism/language.gd").install()
    TranslationServer.set_locale(values.language)
    get_tree().node_added.connect(on_node_added)
    apply_settings.call_deferred()

func on_node_added(_node: Node) -> void:
    if _node == get_tree().current_scene:
        apply_settings.call_deferred()

func set_value(key: String, value: Variant) -> void:
    if not DEFAULTS.has(key):
        return

    values[key] = value
    if key == "language": TranslationServer.set_locale(value)
    apply_settings()
    save_settings()
    changed.emit()

func set_quality(index: int) -> void:
    var presets = [
        [0, 30, 150, false, false, 0],
        [1, 30, 300, false, true, 0],
        [2, 60, 600, true, true, 1],
        [3, 120, 1000, true, true, 2]
    ]

    index = clampi(index, 0, 3)
    var preset: Array = presets[index]

    values["quality"] = index
    values["terrain_quality"] = index + 1
    values["render_scale"] = [50, 75, 100, 100][index]
    values["shadow_distance"] = [50, 75, 150, 200][index]
    values["texture_filter"] = mini(index, 2)
    values["performance_mode"] = false
    values["resolution"] = preset[0]
    values["fps_limit"] = preset[1]
    values["render_distance"] = preset[2]
    values["shadows"] = preset[3]
    values["fog"] = preset[4]
    values["msaa"] = preset[5]

    apply_settings()
    save_settings()
    changed.emit()

var sample_start:=0
var frame_count:=0
var stable_windows:=0

func adjust_scale(current:float, ceiling:float, fps:float, target:float) -> float:
    var floor_scale:=minf(ceiling,0.5)
    if fps<target*0.84:
        stable_windows=0
        return maxf(floor_scale,current-0.1)
    if fps>=target*0.97:
        stable_windows+=1
        if stable_windows>=4:
            stable_windows=0
            return minf(ceiling,current+0.05)
    else:
        stable_windows=0
    return current

func _process(_delta:float) -> void:
    if not values.adaptive_scale or values.performance_mode: return
    var now:=Time.get_ticks_msec()
    if get_tree().paused or not get_window().has_focus() or sample_start==0 or now-sample_start>3000:
        sample_start=now
        frame_count=0
        stable_windows=0
        return
    frame_count+=1
    var elapsed:=now-sample_start
    if elapsed<2000: return
    var window:=get_window()
    var target:=float(Engine.max_fps) if Engine.max_fps>0 else 60.0
    var scale_:=adjust_scale(window.scaling_3d_scale,values.render_scale/100.0,frame_count*1000.0/elapsed,target)
    if not is_equal_approx(scale_,window.scaling_3d_scale):
        window.scaling_3d_scale=scale_
    sample_start=now
    frame_count=0

func apply_settings() -> void:
    sample_start=0
    Engine.max_fps = int(values["fps_limit"])

    var sizes = [
        Vector2i(640, 360),
        Vector2i(960, 540),
        Vector2i(1280, 720),
        Vector2i(1920, 1080)
    ]

    var window := get_window()
    var size: Vector2i = sizes[
        clampi(int(values["resolution"]), 0, 3)
    ]

    if DisplayServer.get_name() != "headless":
        if not OS.has_feature("mobile"):
            window.mode = (
                Window.MODE_FULLSCREEN
                if values["fullscreen"]
                else Window.MODE_WINDOWED
            )

            if not values["fullscreen"]:
                window.size = size

    window.msaa_3d = int(values["msaa"])

    window.scaling_3d_scale = (
        float(values["render_scale"]) / 100.0
    )

    if DisplayServer.get_name() != "headless":
        DisplayServer.window_set_vsync_mode(
            DisplayServer.VSYNC_ENABLED
            if values["vsync"]
            else DisplayServer.VSYNC_DISABLED
        )

    if values["performance_mode"]:
        Engine.max_fps = 30
        window.scaling_3d_scale = 0.5
        window.msaa_3d = Viewport.MSAA_DISABLED

    var bus := AudioServer.get_bus_index("Master")
    var volume := float(values["master_volume"]) / 100.0

    AudioServer.set_bus_volume_db(
        bus, linear_to_db(maxf(volume, 0.0001))
    )

    AudioServer.set_bus_mute(
        bus, values["mute"] or volume <= 0.0
    )

    var scene := get_tree().current_scene

    if scene != null:
        apply_to_node(scene)

func apply_to_node(node: Node) -> void:
    if node is Camera3D:
        node.far = (
            150.0 if values["performance_mode"]
            else float(values["render_distance"])
        )

    if node is DirectionalLight3D:
        node.shadow_enabled = (
            values["shadows"]
            and not values["performance_mode"]
        )

        node.directional_shadow_max_distance = float(
            values["shadow_distance"]
        )

    if node is WorldEnvironment:
        if node.environment != null:
            node.environment.fog_enabled = (
                values["fog"]
                and not values["performance_mode"]
            )

    for child in node.get_children():
        apply_to_node(child)

func save_settings() -> void:
    var config := ConfigFile.new()

    for key in values:
        config.set_value("settings", key, values[key])

    var error := config.save(SAVE_PATH)

    if error != OK:
        push_warning("Settings save failed")

func load_settings() -> void:
    var config := ConfigFile.new()

    if config.load(SAVE_PATH) != OK:
        return

    for key in DEFAULTS:
        values[key] = config.get_value(
            "settings", key, DEFAULTS[key]
        )

func reset_defaults() -> void:
    values = DEFAULTS.duplicate()
    apply_settings()
    save_settings()
    changed.emit()
