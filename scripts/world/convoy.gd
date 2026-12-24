extends Node3D

const PORT := 24714
var status := "Offline"
var peers := {}
var targets := {}
var timer := 0.0
var timeout := 0.0
var active := false

func _ready() -> void:
    multiplayer.connected_to_server.connect(connected)
    multiplayer.connection_failed.connect(leave)
    multiplayer.server_disconnected.connect(leave)
    multiplayer.peer_disconnected.connect(remove_car)

func start(host: bool, address: String) -> void:
    if active:
        return
    if not host and not address.is_valid_ip_address():
        status = "Enter host IP"
        return
    var peer := ENetMultiplayerPeer.new()
    var error := peer.create_server(PORT, 3) if host else peer.create_client(address, PORT)
    if error != OK:
        status = error_string(error)
        return
    multiplayer.multiplayer_peer = peer
    active = true
    status = "Hosting" if host else "Connecting"
    timeout = 0.0 if host else 8.0

func connected() -> void:
    timeout = 0
    status = "Joined"

func remove_car(id: int) -> void:
    if peers.has(id):
        peers[id].queue_free()
        peers.erase(id)
        targets.erase(id)

func leave() -> void:
    if active:
        active = false
        multiplayer.multiplayer_peer.close()
        multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
    for id in peers.keys():
        remove_car(id)
    status = "Offline"

func _process(delta: float) -> void:
    if not active:
        return
    if timeout > 0:
        timeout -= delta
        if timeout <= 0:
            leave()
        return
    for id in peers:
        var car: Node3D = peers[id]
        car.global_transform = car.global_transform.interpolate_with(targets[id], minf(1, delta * 12))
    timer -= delta
    if timer <= 0 and not multiplayer.get_peers().is_empty():
        timer = 0.1
        var car: Node3D = get_parent().get_node("UAZ")
        pose.rpc(car.global_position, car.global_basis.get_rotation_quaternion())

@rpc("any_peer", "call_remote", "unreliable_ordered")
func pose(pos: Vector3, rot: Quaternion) -> void:
    var id := multiplayer.get_remote_sender_id()
    if not active or not multiplayer.get_peers().has(id):
        return
    if not pos.is_finite() or pos.length() > 14200 or not rot.is_finite() or not rot.is_normalized():
        return
    targets[id] = Transform3D(Basis(rot), pos)
    if peers.has(id):
        return
    var car := Node3D.new()
    add_child(car)
    car.global_transform = targets[id]
    peers[id] = car
    for i in range(2):
        var part := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = Vector3(1.9, 0.8, 4.4) if i == 0 else Vector3(1.8, 0.85, 3.1)
        part.mesh = mesh
        part.position = Vector3(0, 0.45 + i * 0.8, -0.45 * i)
        var mat := StandardMaterial3D.new()
        mat.albedo_color = Color.CORNFLOWER_BLUE if i == 0 else Color.DARK_SLATE_GRAY
        part.material_override = mat
        car.add_child(part)
    var label := Label3D.new()
    label.text = "UAZ %d" % id
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    label.position.y = 2.4
    car.add_child(label)
