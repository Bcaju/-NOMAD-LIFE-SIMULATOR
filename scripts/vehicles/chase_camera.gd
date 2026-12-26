extends Camera3D

const MODES := ["Orbit", "Cockpit", "Hood", "Bumper", "Top", "Cinematic"]
var vehicle: VehicleBody3D
var mode := 0
var yaw := 0.0
var pitch := 0.0
var zoom := 0.0
var idle := 0.0
var dragging := false
var touches: Dictionary = {}
var camera_button: Button
var snap := true

func _ready() -> void:
    vehicle = get_parent() as VehicleBody3D
    top_level = true
    var layer := CanvasLayer.new()
    layer.layer = 11
    add_child(layer)
    camera_button = Button.new()
    camera_button.text = "CAM"
    layer.add_child(camera_button)
    camera_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    camera_button.offset_left = -120
    camera_button.offset_right = -10
    camera_button.offset_top = 90
    camera_button.offset_bottom = 124
    camera_button.pressed.connect(next_mode)
    mode = -1
    sync_mode()

func sync_mode() -> void:
    var selected := clampi(int(Settings.values["camera_mode"]), 0, 5)
    if selected == mode:
        var body:=vehicle.get_node_or_null("Visual")
        if body and body.has_method("set_cockpit") and body.cockpit!=(current and mode==1):
            body.set_cockpit(current and mode==1)
        return
    mode = selected
    reset_view()
    var visual := vehicle.get_node_or_null("Visual")
    if visual != null and visual.has_method("set_cockpit"):
        visual.call("set_cockpit", mode == 1)
    camera_button.text = "CAM: " + MODES[mode]
    make_current()

func next_mode() -> void:
    Settings.set_value("camera_mode", (mode + 1) % MODES.size())
    sync_mode()

func reset_view() -> void:
    touches.clear()
    dragging = false
    yaw = 0.0
    pitch = 0.0
    zoom = 0.0
    idle = 0.0
    snap = true

func orbit(relative: Vector2) -> void:
    var sensitivity := float(Settings.values["camera_sensitivity"]) * 0.00004
    yaw = wrapf(yaw - relative.x * sensitivity * (-1.0 if Settings.values["camera_invert_x"] else 1.0), -PI, PI)
    pitch = clampf(pitch - relative.y * sensitivity * (-1.0 if Settings.values["camera_invert_y"] else 1.0), -0.65, 1.0)
    idle = 0.0

func free_touch(pos: Vector2) -> bool:
    var size := get_viewport().get_visible_rect().size
    if pos.y < 130.0 and pos.x > size.x - 125.0:
        return false
    var mobile := vehicle.get_node_or_null("MobileControls")
    if mobile != null and Settings.values["mobile_controls"]:
        for key in ["hand_area", "wheel_area", "clutch_area", "brake_area", "gas_area", "gear_area"]:
            var area: Rect2 = mobile.get(key)
            if area.has_point(pos):
                return false
    return true

func _unhandled_input(event: InputEvent) -> void:
    if vehicle.mobile_controls.blocked: return
    if event is InputEventKey and event.pressed and not event.echo:
        if event.physical_keycode == KEY_C:
            next_mode()
        elif event.physical_keycode == KEY_V:
            reset_view()
        elif event.physical_keycode == KEY_EQUAL:
            zoom = clampf(zoom - 1.0, -5.0, 10.0)
        elif event.physical_keycode == KEY_MINUS:
            zoom = clampf(zoom + 1.0, -5.0, 10.0)
    elif event is InputEventMouseButton and event.device != -1:
        if event.button_index == MOUSE_BUTTON_RIGHT:
            dragging = event.pressed
        elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
            zoom = clampf(zoom - 1.0, -5.0, 10.0)
        elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            zoom = clampf(zoom + 1.0, -5.0, 10.0)
    elif event is InputEventMouseMotion and dragging and event.device != -1:
        orbit(event.relative)
    elif event is InputEventScreenTouch and Settings.values["camera_touch"]:
        if event.pressed and free_touch(event.position):
            touches[event.index] = event.position
        elif not event.pressed:
            touches.erase(event.index)
    elif event is InputEventScreenDrag and touches.has(event.index):
        if touches.size() == 2:
            var other := Vector2.ZERO
            for id in touches:
                if id != event.index:
                    other = touches[id]
            var previous: Vector2 = touches[event.index]
            zoom = clampf(zoom - (event.position.distance_to(other) - previous.distance_to(other)) * 0.025, -5.0, 10.0)
        elif touches.size() == 1:
            orbit(event.relative)
        touches[event.index] = event.position

func _notification(what: int) -> void:
    if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        dragging = false
        touches.clear()

func _physics_process(delta: float) -> void:
    place_camera(delta)

func resume_driving() -> void:
    mode = -1
    sync_mode()
    place_camera(0.0, false)
    reset_physics_interpolation()

func place_camera(delta:float, collide:=true) -> void:
    sync_mode()
    idle += delta
    fov = clampf(float(Settings.values["camera_fov"]), 50.0, 110.0)
    if Settings.values["camera_recenter"] and idle > 3.0 and not dragging and touches.is_empty() and mode == 0:
        yaw = lerp_angle(yaw, 0.0, minf(delta * 2.0, 1.0))
        pitch = lerpf(pitch, 0.0, minf(delta * 2.0, 1.0))
    near=0.025 if mode==1 else 0.05
    if mode >= 1 and mode <= 3:
        var offsets := [Vector3.ZERO, Vector3(0.43, 1.46, 0.53), Vector3(0, 1.85, 1.7), Vector3(0, 0.45, 2.35)]
        if mode==1 and vehicle.transmission.hybrid:
            offsets[1] = Vector3(0.20,1.46,0.53)
        global_position = vehicle.to_global(offsets[mode])
        global_basis = vehicle.global_basis.orthonormalized() * Basis.from_euler(Vector3(pitch - (0.12 if mode==1 else 0.0), PI + yaw, 0))
        return
    var forward := vehicle.global_basis.z
    forward.y = 0.0
    if forward.length_squared() < 0.01:
        forward = Vector3.BACK
    forward = forward.normalized().rotated(Vector3.UP, yaw)
    var focus := vehicle.global_position + Vector3.UP * 0.8
    var distance := clampf(float(Settings.values["camera_distance"]) + zoom, 2.5, 26.0)
    var height := float(Settings.values["camera_height"])
    var target := focus - forward * distance * cos(pitch) + Vector3.UP * (height + distance * sin(pitch))
    if mode == 4:
        target = focus - forward * 0.2 + Vector3.UP * (distance + 6.0)
    elif mode == 5:
        target = focus - forward.rotated(Vector3.UP, 0.7) * (distance + 5.0) + Vector3.UP * (height + 2.0)
    var speed := float(Settings.values["camera_smoothing"])
    if snap or speed <= 0.0 or global_position.distance_to(target) > 25.0:
        global_position = target
        snap = false
    else:
        global_position = global_position.lerp(target, 1.0 - exp(-speed * delta))
    if collide and Settings.values["camera_collision"]:
        var query := PhysicsRayQueryParameters3D.create(focus, global_position)
        query.exclude = [vehicle.get_rid()]
        var hit := get_world_3d().direct_space_state.intersect_ray(query)
        if not hit.is_empty():
            var point: Vector3 = hit["position"]
            global_position = point + (focus - point).normalized() * 0.25
    if global_position.distance_to(focus) > 0.05:
        look_at(focus, Vector3.UP)
