extends "res://scripts/world/steppe.gd"

func _ready() -> void:
    if OS.get_environment("NOMAD_TEST") != "1":
        get_tree().quit(1)
        return
    super()
    call_deferred("verify_world")

func verify_world() -> void:
    vehicle.freeze = true
    $UAZ.motor.stop_engine()
    var ok: bool = terrain.chunks.size() == 25
    var faces := 0
    for body in terrain.chunks.values():
        faces += body.get_node("Ground").shape.get_faces().size()
    print("Initial ground triangles: ", faces / 3)
    ok = ok and faces == 12050 * 3
    for i in range(4):
        vehicle.position = ground(life.target()) + Vector3.UP
        terrain.update_chunks(vehicle.position)
        var tile = terrain.chunks[terrain.get_chunk_position(vehicle.position)]
        ok = ok and tile.get_node("Ground").shape.get_faces().size() == 3750
        act("Job")
    $UAZ.save_vehicle()
    reset_vehicle()
    life.cash = 0
    $UAZ.load_vehicle()
    ok = ok and life.cash == 8000 and vehicle.position.z == 330
    life.clock = 2160
    climate()
    ok = ok and $UAZ.weather_grip == 0.58 and precipitation.emitting
    Settings.values.performance_mode = true
    climate()
    ok = ok and not precipitation.emitting
    print("V4 integration: ", ok)
    await get_tree().process_frame
    await get_tree().process_frame
    get_tree().quit(0 if ok else 1)
