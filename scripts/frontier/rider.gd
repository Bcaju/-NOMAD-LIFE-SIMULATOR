extends CharacterBody3D

var car
var camera := Camera3D.new()
var walking := false
var seated:=false
var first_person := false
var mounted := false
var horse := Node3D.new()
var controls := HBoxContainer.new()
var buttons: Array[Button] = []
var heading := 0.0
var stride := 0.0
var legs: Array[Node3D] = []
var body := Node3D.new()
var joystick = preload("res://scripts/ui/joystick.gd").new()
var look_id := -1
var locked := false:
    set(value):
        locked = value
        if value:
            joystick.reset()
            look_id = -1
var sprint := false
var jump := false
var stamina := 1.0

func setup(world, layer: CanvasLayer) -> void:
    car = world.vehicle
    var collision := CollisionShape3D.new()
    collision.name = "CollisionShape3D"
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.35
    capsule.height = 1.8
    collision.shape = capsule
    collision.position.y = 0.9
    add_child(collision)
    add_child(body)
    world.block(body, Vector3.UP * 1.05, Vector3(0.55, 0.85, 0.34), Color.STEEL_BLUE)
    world.block(body, Vector3.UP * 1.55, Vector3.ONE * 0.36, Color.TAN)
    world.block(body, Vector3.UP * 1.77, Vector3(0.46, 0.16, 0.46), Color.FIREBRICK)
    for side in [-1, 1]:
        var leg := Node3D.new()
        body.add_child(leg)
        leg.position = Vector3(side * 0.14, 0.7, 0)
        world.block(leg, Vector3.DOWN * 0.35, Vector3(0.2, 0.7, 0.24), Color.DARK_SLATE_GRAY)
        legs.append(leg)
    add_child(horse)
    world.block(horse, Vector3.UP, Vector3(0.7, 0.72, 1.8), Color.SADDLE_BROWN)
    world.block(horse, Vector3(0, 1.5, -0.88), Vector3(0.43, 0.85, 0.55), Color.SADDLE_BROWN)
    for x in [-0.24, 0.24]:
        for z in [-0.65, 0.65]:
            world.block(horse, Vector3(x, 0.4, z), Vector3(0.16, 0.8, 0.16), Color.BLACK)
    horse.hide()
    add_child(camera)
    camera.position = Vector3(0, 3, 5)
    camera.rotation.x = -0.31
    joystick.owner_rider = self
    layer.add_child(joystick)
    layer.add_child(controls)
    controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    controls.grow_horizontal = Control.GROW_DIRECTION_BOTH
    controls.offset_top = -95
    for text in ["◀", "Forward", "Back", "▶"]:
        var button := Button.new()
        button.text = text
        button.custom_minimum_size = Vector2(85, 66)
        button.focus_mode = Control.FOCUS_NONE
        controls.add_child(button)
        buttons.append(button)
    set_walking(false)

func set_view(first:bool) -> void:
    if seated: return
    first_person=first
    body.visible=not first
    camera.position=Vector3(0,1.61+(0.68 if mounted else 0.0),-0.18) if first else Vector3(0,4 if mounted else 3,5)
    camera.rotation.x=-0.075 if first else -0.31
    camera.reset_physics_interpolation()

func set_walking(value: bool) -> void:
    walking = value
    visible = value
    controls.visible = value
    controls.modulate.a = 0
    for b in buttons: b.mouse_filter = Control.MOUSE_FILTER_IGNORE
    joystick.visible = value
    joystick.reset()
    look_id = -1
    $CollisionShape3D.disabled = not value
    car.set_physics_process(not value)
    car.set_process_unhandled_key_input(not value)
    car.get_node("MobileControls").clear_controls()
    car.get_node("MobileControls").process_mode = PROCESS_MODE_DISABLED if value else PROCESS_MODE_INHERIT
    car.get_node("MobileControls").visible = not value
    car.get_node("HUD").visible = not value and not get_parent().has_method("build_screen")
    car.get_node("Camera").process_mode = PROCESS_MODE_DISABLED if value else PROCESS_MODE_INHERIT
    car.get_node("Camera").camera_button.visible = not value and not get_parent().has_method("build_screen")
    car.actions.visible = not value and not get_parent().has_method("build_screen")
    if value:
        if car.transmission.automatic: car.transmission.switch(car,true)
        car.park_for_walk(true)
        car.engine_force = 0
        car.parking_brake = true
        car.motor.stop_engine()
        car.get_node("Visual").set_cockpit(false)
        camera.make_current()
    else:
        car.park_for_walk(false)
        car.get_node("Camera").resume_driving()

func toggle() -> String:
    if seated: return "Хамтралыг цуцална уу"
    if walking:
        if global_position.distance_to(car.global_position) > 4 or mounted:
            return "Dismount and stand beside vehicle"
        set_walking(false)
        return "Park brake on • start engine"
    if car.linear_velocity.length() >= 0.5:
        return "Stop before exiting"
    for side in [1, -1]:
        var p: Vector3 = car.global_position + car.global_basis.x * side * 2.2
        var query := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3, p + Vector3.DOWN * 6)
        query.exclude = [car.get_rid()]
        var hit := get_world_3d().direct_space_state.intersect_ray(query)
        if hit.is_empty() or hit.normal.y < 0.7:
            continue
        var test := PhysicsShapeQueryParameters3D.new()
        test.shape = $CollisionShape3D.shape
        test.transform.origin = hit.position + Vector3.UP * 1.05
        if not get_world_3d().direct_space_state.intersect_shape(test).is_empty():
            continue
        global_position = hit.position + Vector3.UP * 0.15
        heading = car.rotation.y + PI
        velocity = Vector3.ZERO
        set_walking(true)
        return "Walk • WASD / joystick"
    return "No safe exit"

func mount() -> void:
    mounted = not mounted
    horse.visible = mounted
    body.position.y = 0.68 if mounted else 0.0
    set_view(first_person)

func held(index: int, key: Key) -> float:
    return 1.0 if buttons[index].button_pressed or Input.is_physical_key_pressed(key) else 0.0

func travel_speed(running: bool) -> float:
    if mounted:
        return 11.0 if running else 7.0
    return 7.5 if running else 4.5

func _physics_process(delta: float) -> void:
    if seated or not walking or locked or get_viewport().gui_get_focus_owner() is LineEdit:
        return
    heading += (held(0, KEY_A) - held(3, KEY_D)) * delta * 2.3
    rotation.y = heading
    var pace := travel_speed(sprint or Input.is_physical_key_pressed(KEY_SHIFT)) * stamina
    var speed := (held(1, KEY_W) - held(2, KEY_S)) * pace
    var stick: Vector2 = joystick.axis
    var movement := Vector3(stick.x,0,stick.y) * pace
    if stick.length()<0.01: movement = Vector3(0,0,-speed)
    var direction := basis * movement
    velocity.x = direction.x
    velocity.z = direction.z
    var angle := atan2(-stick.x,-stick.y) if stick.length()>0.01 else 0.0
    body.rotation.y = lerp_angle(body.rotation.y,angle,minf(1,delta*14))
    horse.rotation.y = body.rotation.y
    speed = movement.length()
    if is_on_floor() and (jump or Input.is_action_just_pressed("ui_accept")):
        velocity.y = 6.5
    jump = false
    velocity.y -= 20 * delta
    move_and_slide()
    stride += delta * absf(speed) * 2
    var airborne := not is_on_floor() and not mounted
    legs[0].rotation.x = 0.63 if airborne else sin(stride)*(0.65 if speed>5 else 0.42) if speed else 0.0
    body.rotation.x=lerpf(body.rotation.x,-0.16 if airborne or speed>5 else 0.0,minf(delta*9,1.0))
    if first_person: camera.position.y=1.61+(0.68 if mounted else 0.0)+(0.025*sin(stride*2) if speed and not airborne else 0.0)
    legs[1].rotation.x = -legs[0].rotation.x
    if position.y < -80 or absf(position.x)>9990 or position.z< -9990 or position.z>15990:
        position = car.position + Vector3.UP * 3
        velocity = Vector3.ZERO

func _unhandled_input(event: InputEvent) -> void:
    if seated or not walking or locked: return
    if event is InputEventScreenTouch:
        if event.pressed and event.position.x>get_viewport().get_visible_rect().size.x*0.34 and look_id==-1:
            look_id = event.index
        elif not event.pressed and event.index==look_id: look_id = -1
    if event is InputEventScreenDrag and event.index==look_id:
        heading -= event.relative.x*0.006
        camera.rotation.x = clampf(camera.rotation.x-event.relative.y*0.003,-0.8,0.1)
