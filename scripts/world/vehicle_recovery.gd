extends Node

var vehicle: VehicleBody3D
var terrain: Node3D
var rollover_time: float = 0.0

const RECOVERY_DELAY := 3.0
const MAP_LIMIT := 9995.0

func _ready() -> void:
    vehicle = get_parent().get_node("UAZ")
    terrain = get_parent().get_node("World/Terrain")

    var layer := CanvasLayer.new()
    layer.name = "RecoveryHUD"
    layer.layer = 10
    add_child(layer)

    var button := Button.new()
    button.text = "RECOVER"
    layer.add_child(button)

    button.set_anchors_and_offsets_preset(
        Control.PRESET_TOP_RIGHT
    )

    button.offset_left = -120
    button.offset_right = -10
    button.offset_top = 50
    button.offset_bottom = 84

    button.pressed.connect(recover_vehicle)

    print("VEHICLE RECOVERY READY")

func _physics_process(delta: float) -> void:
    var up := vehicle.global_transform.basis.y.normalized()
    var upright := up.dot(Vector3.UP)

    var speed := vehicle.linear_velocity.length()

    if upright < 0.35 and speed < 1.0:
        rollover_time += delta
    else:
        rollover_time = 0.0

    if rollover_time >= RECOVERY_DELAY:
        recover_vehicle()

    var pos := vehicle.global_position

    if pos.y < -100.0:
        respawn_vehicle()
    elif absf(pos.x) > MAP_LIMIT:
        respawn_vehicle()
    elif pos.z < -MAP_LIMIT or pos.z > 15995:
        respawn_vehicle()

func _unhandled_key_input(event: InputEvent) -> void:
    if event is InputEventKey:
        if event.pressed and not event.echo:
            if event.physical_keycode == KEY_U:
                recover_vehicle()

func recover_vehicle() -> void:
    if vehicle.linear_velocity.length() > 2.0:
        return

    var pos := vehicle.global_position
    if vehicle.condition.water_stall and vehicle.water_depth>0.05:
        if not vehicle.dry_bank.is_finite() or pos.distance_to(vehicle.dry_bank)>100:
            respawn_vehicle()
            return
        pos=vehicle.dry_bank

    var forward := vehicle.global_transform.basis.z
    var yaw := atan2(forward.x, forward.z)

    var height: float = terrain.terrain_height(
        pos.x, pos.z
    )

    vehicle.global_rotation = Vector3(0.0, yaw, 0.0)

    vehicle.global_position = Vector3(
        pos.x, height + 2.0, pos.z
    )

    vehicle.linear_velocity = Vector3.ZERO
    vehicle.angular_velocity = Vector3.ZERO
    vehicle.engine_force = 0.0
    vehicle.steering = 0.0
    vehicle.brake = 100.0
    vehicle.sleeping = false

    rollover_time = 0.0

    print("VEHICLE RECOVERED")

func respawn_vehicle() -> void:
    get_parent().reset_vehicle()
    rollover_time = 0.0
    print("VEHICLE RESPAWNED")
