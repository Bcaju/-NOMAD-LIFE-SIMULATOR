extends Node

var failures := 0

func check(value: bool, label: String) -> void:
    if not value:
        printerr("FAIL: ", label)
        failures += 1
    else:
        print("PASS: ", label)

func _ready() -> void:
    var w = preload("res://scenes/world/open_world_v5.tscn").instantiate()
    add_child(w)
    w.terrain.vehicle = w.vehicle
    for i in range(5): await get_tree().physics_frame
    var c = w.career
    var v = w.vehicle
    v.linear_velocity = Vector3.RIGHT * 3
    w.choose("Exit / Enter")
    check(not w.rider.walking, "moving exit rejected")
    v.linear_velocity = Vector3.ZERO
    w.choose("Exit / Enter")
    check(w.rider.walking and v.freeze and w.rider.camera.current, "safe exit")
    c.perform("Horse",c.SITES.Market,0,true)
    w.choose("Horse")
    check(w.rider.mounted, "mount")
    w.choose("Horse")
    var before: Vector3 = w.rider.position
    w.rider.buttons[1].toggle_mode = true
    w.rider.buttons[1].button_pressed = true
    for i in range(12): await get_tree().physics_frame
    check(w.rider.position.distance_to(before) > 0.4, "walk")
    w.rider.position = v.position + Vector3.RIGHT * 2
    w.choose("Exit / Enter")
    check(not w.rider.walking and not v.freeze and v.parking_brake, "enter vehicle")
    c.perform("Loan",c.SITES.Town,0,false)
    c.perform("Loan",c.SITES.Town,0,false)
    check(w.life.cash == 20000 and c.data.debt == 22000,"single loan")
    c.perform("Freight",c.SITES.Town,0,false)
    for i in range(2): c.perform("Deliver",c.SITES.South,0,false)
    check(w.life.cash == 35000, "single freight payout")
    c.perform("Prius 20",c.SITES.Garage,0,false)
    check(c.data.model == 3 and w.life.cash == 17000, "garage purchase")
    c.perform("Graze",c.SITES.Ger,0,true)
    for i in range(2): c.perform("Breed",c.SITES.Ger,0,true)
    check(w.life.herd == 4,"one birth per day")
    w.terrain.update_chunks(Vector3(2400,0,2400))
    check(w.terrain.chunks.has(Vector2i(49,49)), "5 km edge streams")
    w.life.clock = 2580
    w.climate()
    check(w.storm and v.weather_grip < 0.58, "winter storm")
    if OS.get_environment("PORT") == "18765":
        var net = w.online
        net.endpoint.text = "ws://127.0.0.1:18765"
        net.action("Connect")
        for i in range(90):
            await get_tree().process_frame
            if net.account != "": break
        check(net.account != "", "Godot room connection")
        net.action("Cloud save")
        for i in range(90):
            await get_tree().process_frame
            if net.revision > 0: break
        w.life.cash = 1
        c.data.model = 0
        net.action("Cloud load")
        for i in range(90):
            await get_tree().process_frame
            if not net.syncing: break
        check(w.life.cash == 17000 and c.data.model == 3, "Godot cloud round trip")
        net.action("Leave")
    get_tree().quit(failures)
