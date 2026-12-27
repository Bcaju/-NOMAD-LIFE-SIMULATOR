extends "res://scripts/world/offroad_test.gd"

var life = preload("res://scripts/world/herder.gd").new()
var convoy
var info: Label
var address: LineEdit
var notice := ""
var notice_time := 0.0
var refresh := 0.0
var sheep: Array[Node3D] = []
var markers: Array[Label3D] = []
var precipitation: CPUParticles3D
var last_weather := -1

func _ready() -> void:
    super()
    precipitation = CPUParticles3D.new()
    address = LineEdit.new()
    info = Label.new()
    convoy = preload("res://scripts/world/convoy.gd").new()
    convoy.name = "Convoy"
    add_child(convoy)
    $UAZ.saving.connect(life.save)
    $UAZ.loaded.connect(life.restore)
    $UAZ.saving.connect(save_location)
    $UAZ.loaded.connect(load_location)
    build_places()
    build_menu()
    add_child(precipitation)
    precipitation.emitting = false
    precipitation.amount = 180
    precipitation.lifetime = 1.5
    precipitation.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    precipitation.emission_box_extents = Vector3(12, 1, 12)

func ground(point: Vector2) -> Vector3:
    return Vector3(point.x, terrain.terrain_height(point.x, point.y), point.y)

func block(parent: Node3D, pos: Vector3, dimensions: Vector3, color: Color) -> void:
    var item := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    mesh.material = material
    item.mesh = mesh
    item.position = pos
    item.visibility_range_end = 145
    item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(item)

func build_places() -> void:
    for i in range(3):
        var label := Label3D.new()
        label.text = life.NAMES[i]
        label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        label.position = ground(life.PLACES[i]) + Vector3.UP * 6
        label.pixel_size = 0.025
        add_child(label)
        markers.append(label)
    var market := ground(life.PLACES[2])
    for x in [-3, 3]:
        for z in [-2, 2]:
            block(self, market + Vector3(x, 1.5, z), Vector3(0.2, 3, 0.2), Color.SADDLE_BROWN)
    block(self, market + Vector3.UP * 3, Vector3(7, 0.4, 5), Color.FIREBRICK)
    block(self, market + Vector3.UP * 0.6, Vector3(5, 1.2, 1), Color.BURLYWOOD)
    for i in range(10):
        var animal := Node3D.new()
        animal.position = ground(Vector2(144 + i % 5 * 2, 55 + floori(i / 5.0) * 1.6))
        add_child(animal)
        sheep.append(animal)
        block(animal, Vector3.UP * 0.65, Vector3(0.58, 0.55, 1), Color.IVORY)
        block(animal, Vector3(0, 0.8, 0.56), Vector3.ONE * 0.38, Color.DIM_GRAY)
        for z in [-0.32, 0.32]:
            block(animal, Vector3(0, 0.2, z), Vector3(0.4, 0.45, 0.12), Color.DIM_GRAY)

func build_menu() -> void:
    var layer := CanvasLayer.new()
    layer.name = "ContractHUD"
    layer.layer = 13
    add_child(layer)
    var panel := PanelContainer.new()
    layer.add_child(panel)
    panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    panel.offset_top = 38
    var box := VBoxContainer.new()
    panel.add_child(box)
    info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(info)
    var row := HBoxContainer.new()
    box.add_child(row)
    var lan := HBoxContainer.new()
    box.add_child(lan)
    lan.hide()
    address.placeholder_text = "Host IP"
    address.custom_minimum_size.x = 165
    lan.add_child(address)
    for title in ["Job", "Rest", "Buy sheep", "LAN", "Host", "Join", "Leave"]:
        var button := Button.new()
        button.text = title
        button.focus_mode = Control.FOCUS_NONE
        if title in ["Host", "Join", "Leave"]:
            lan.add_child(button)
        else:
            row.add_child(button)
        if title == "LAN":
            button.pressed.connect(func(): lan.visible = not lan.visible)
        else:
            button.pressed.connect(act.bind(title))

func act(action: String) -> void:
    address.release_focus()
    match action:
        "Host", "Join": convoy.start(action == "Host", address.text.strip_edges())
        "Leave": convoy.leave()
        _:
            var p := actor().global_position
            notice = life.interact(Vector2(p.x, p.z), actor_speed(), action)
            notice_time = 2.5
    refresh = 0

func climate() -> void:
    var kind: int = life.weather()
    $UAZ.weather_grip = life.GRIP[kind]
    var env: Environment = $World/WorldEnvironment.environment
    env.fog_density = 0.012 if kind == 2 else 0.0015
    var hour: float = fmod(life.clock / life.DAY + 0.35, 1.0)
    var daylight := maxf(0, -cos(hour * TAU))
    $World/Sun.rotation_degrees.x=-18.0-daylight*72.0
    var dusk:=smoothstep(-0.15,0.12,-cos(hour*TAU))
    var high:=smoothstep(0.1,0.7,daylight)
    var horizon:=Color("#24375b").lerp(Color("#ffc298"),dusk).lerp(Color("#c0dcf1"),high)
    if kind!=0: horizon=horizon.lerp(Color("#9aaabb"),0.42)
    env.fog_light_color=horizon
    env.ambient_light_color=horizon.lerp(Color.WHITE,0.32)
    $World/Sun.light_color=Color("#97baff").lerp(Color("#ffb981"),dusk).lerp(Color.WHITE,high)
    env.fog_enabled=(Settings.values.fog or kind==2) and not Settings.values.performance_mode
    $World/Sun.light_energy = (0.25 + daylight) * (1.0 if kind == 0 else 0.6)
    env.background_energy_multiplier = 0.25 + daylight * 0.75
    env.ambient_light_energy = 0.3 + daylight * 0.35
    if last_weather != kind:
        last_weather = kind
        var flake := BoxMesh.new()
        flake.size = Vector3.ONE * 0.08 if kind == 3 else Vector3(0.02, 0.32, 0.02)
        precipitation.mesh = flake
        precipitation.gravity = Vector3(1, -8 if kind == 3 else -20, 0)
    precipitation.emitting = kind in [1, 3] and not Settings.values.performance_mode

func _process(delta: float) -> void:
    life.tick(delta)
    notice_time -= delta
    refresh -= delta
    if refresh > 0:
        return
    refresh = 0.2
    var p := actor().global_position
    precipitation.position = p + Vector3.UP * 7
    climate()
    for i in sheep.size():
        sheep[i].visible = i < life.herd and p.distance_squared_to(sheep[i].position) < 145 * 145
    for i in markers.size():
        markers[i].modulate = Color.GOLD if i == life.ROUTE[life.stage] else Color.WHITE
    var offset: Vector2 = life.target() - Vector2(p.x, p.z)
    var local := actor_basis().inverse() * Vector3(offset.x, 0, offset.y)
    var angle := rad_to_deg(atan2(-local.x, local.z))
    var direction := "Ahead" if absf(angle) < 12 else ("Right" if angle > 0 else "Left")
    var route := "%s • %s %dm %s %.0f°" % [life.TASK[life.stage], life.NAMES[life.ROUTE[life.stage]], offset.length(), direction, absf(angle)]
    if Settings.values.language == "mn":
        var names := ["Гэр","Нуур","Зах"]
        var tasks := ["Ажил авах","Ус авах","Мал усалж сүү ачих","Сүү зарах"]
        direction = "Чигээрээ" if absf(angle)<12 else ("Баруун" if angle>0 else "Зүүн")
        route = "%s • %s %dм %s %.0f°" % [tasks[life.stage],names[life.ROUTE[life.stage]],offset.length(),direction,absf(angle)]
        info.text = "%s • %s • %s (%d)\n₮%d • Хонь %d • Эрч хүч %d • Түвшин %d\n%s" % [
            ["Хавар","Зун","Намар","Өвөл"][life.season()],["Цэлмэг","Бороо","Манан","Цас"][life.weather()],
            tr(convoy.status),convoy.peers.size(),life.cash,life.herd,life.energy,1+mini(life.deliveries,10),tr(notice) if notice_time>0 else route]
        return
    info.text = "%s • %s • %s (%d)\n₮%d • Sheep %d • Energy %d • Lv %d\n%s" % [
        life.SEASONS[life.season()], life.WEATHER[life.weather()], convoy.status, convoy.peers.size(),
        life.cash, life.herd, life.energy, 1 + mini(life.deliveries, 10), notice if notice_time > 0 else route]

func save_location(config: ConfigFile) -> void:
    var p := vehicle.global_position
    config.set_value("steppe", "position", Vector2(p.x, p.z))
    config.set_value("steppe", "yaw", vehicle.rotation.y)

func load_location(config: ConfigFile) -> void:
    var point = config.get_value("steppe", "position", null)
    var yaw = config.get_value("steppe", "yaw", 0.0)
    if not point is Vector2 or not point.is_finite():
        return
    if absf(point.x) > 9994 or point.y < -9994 or point.y > 15994 or not yaw is float or not is_finite(yaw):
        return
    var spawn := ground(point) + Vector3.UP * 1.5
    terrain.update_chunks(spawn)
    vehicle.global_position = spawn
    vehicle.rotation = Vector3(0, yaw, 0)
    vehicle.linear_velocity = Vector3.ZERO
    vehicle.angular_velocity = Vector3.ZERO
    vehicle.sleeping = false
    refresh = 0

func actor() -> Node3D:
    return vehicle

func actor_speed() -> float:
    return vehicle.linear_velocity.length()

func actor_basis() -> Basis:
    return vehicle.global_basis
