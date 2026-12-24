extends Node3D

@onready var terrain = $World/Terrain
@onready var vehicle: VehicleBody3D = $UAZ

func _ready() -> void:
    reset_vehicle()
    $UAZ/Camera.make_current()

func reset_vehicle() -> void:
    var z := -40.0
    var x: float = terrain.road_center(z)
    var height: float = terrain.terrain_height(x, z)

    vehicle.global_position = Vector3(
        x, height + 1.5, z
    )

    vehicle.rotation = Vector3.ZERO
    vehicle.linear_velocity = Vector3.ZERO
    vehicle.angular_velocity = Vector3.ZERO

func _unhandled_key_input(event: InputEvent) -> void:
    if event is InputEventKey:
        if event.pressed and not event.echo:
            if event.physical_keycode == KEY_T:
                reset_vehicle()
