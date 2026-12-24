extends Camera3D

@export var follow_distance := 8.0
@export var follow_height := 4.0
@export var follow_speed := 6.0

var vehicle: Node3D
var heading := Vector3.FORWARD

func _ready() -> void:
    vehicle = get_parent() as Node3D
    top_level = true

    var forward := vehicle.global_transform.basis.z
    forward.y = 0.0

    if forward.length_squared() > 0.01:
        heading = forward.normalized()

    global_position = (
        vehicle.global_position
        - heading * follow_distance
        + Vector3.UP * follow_height
    )

func _process(delta: float) -> void:
    var forward := vehicle.global_transform.basis.z
    forward.y = 0.0

    if forward.length_squared() > 0.01:
        heading = forward.normalized()

    var target := (
        vehicle.global_position
        - heading * follow_distance
        + Vector3.UP * follow_height
    )

    var weight := 1.0 - exp(-follow_speed * delta)

    if global_position.distance_to(target) > 20.0:
        global_position = target
    else:
        global_position = global_position.lerp(
            target, weight
        )

    look_at(
        vehicle.global_position + Vector3.UP * 0.8,
        Vector3.UP
    )
