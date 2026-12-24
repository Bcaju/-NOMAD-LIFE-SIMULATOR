extends Node3D

func _ready() -> void:
    var host := OS.get_cmdline_user_args().has("host")
    var net = preload("res://scripts/world/convoy.gd").new()
    net.name = "Convoy"
    add_child(net)
    $UAZ.position.x = 10 if host else 20
    net.start(host, "127.0.0.1")
    var deadline := Time.get_ticks_msec() + 9000
    while net.peers.is_empty() and Time.get_ticks_msec() < deadline:
        await get_tree().process_frame
    var ok: bool = net.peers.size() == 1 and net.peers.values()[0].position.x == (20 if host else 10)
    await get_tree().create_timer(0.5).timeout
    net.leave()
    print("Convoy ", host, " received remote car: ", ok)
    get_tree().quit(0 if ok and net.peers.is_empty() else 1)
