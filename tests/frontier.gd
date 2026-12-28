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
    check(w.rider.walking and v.parked and v.sleeping and w.rider.camera.current, "safe exit")
    c.perform("Horse",c.SITES.Market,0,true)
    w.choose("Horse")
    check(w.rider.mounted, "mount")
    w.choose("Horse")
    var before: Vector3 = w.rider.position
    w.rider.buttons[1].toggle_mode = true
    w.rider.buttons[1].button_pressed = true
    for i in range(12): await get_tree().physics_frame
    check(w.rider.position.distance_to(before) > 0.4, "walk")
    w.rider.buttons[1].button_pressed = false
    w.rider.position = w.sheep[0].position + Vector3.RIGHT * 8
    w.choose("Herd")
    var old_sheep: Vector3 = w.sheep[0].position
    await get_tree().process_frame
    await get_tree().process_frame
    check(w.following and old_sheep != w.sheep[0].position,"sheep follow")
    w.rider.position = v.position + Vector3.RIGHT * 2
    w.choose("Exit / Enter")
    check(not w.rider.walking and not v.parked and not v.freeze and v.parking_brake, "enter vehicle")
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
    c.perform("Buy plot",c.SITES.Plot,0,true)
    c.perform("Build ger",c.SITES.Plot,0,true)
    c.perform("Fish",c.SITES.Lake,0,true)
    c.perform("Hunt",c.SITES.Forest,0,true)
    c.perform("Cook",c.SITES.Plot,0,true)
    check(c.data.land and c.data.camp and c.data.food == 1,"plot, camp, food and cooking")
    w.life.cash = 17000
    c.perform("Business",c.SITES.Town,0,false)
    w.life.clock += 240
    for i in range(2): c.perform("Collect",c.SITES.Town,0,false)
    check(w.life.cash == 3500, "business pays once")
    w.life.cash = 17000
    w.terrain.update_chunks(Vector3(9900,0,9900))
    check(w.terrain.chunks.has(Vector2i(199,199)), "20 km edge streams")
    w.life.clock = 2580
    w.climate()
    check(w.storm and v.weather_grip < 0.58, "winter storm")
    check(w.online.endpoint.text == "wss://nomad-life-server.onrender.com" and not w.online.connected, "Render preset stays offline until requested")
    var team_client=w.online
    team_client.account="guest"
    team_client.receive({"player":"host","p":[1.0,2.0,3.0,0.0],"foot":true})
    check(team_client.remote.host.get_node("Walker").visible and not team_client.remote.host.get_node("Vehicle").visible,"remote pedestrian")
    team_client.receive({"player":"host","p":[1.0,2.0,3.0,0.0]})
    w.rider.set_walking(true)
    team_client.team_event({"kind":"ride","leader":"host","partner":"guest"})
    team_client._physics_process(0.02)
    check(w.rider.seated and w.rider.position.distance_to(Vector3(1,2,3))<0.01,"passenger follows host")
    team_client.team_event({"kind":"","leader":"host","partner":"guest"})
    check(not w.rider.seated and w.rider.walking,"passenger exits on foot")
    w.rider.set_walking(false)
    team_client.remote.host.position=v.position+Vector3.RIGHT*7
    team_client.team_event({"kind":"tow","leader":"host","partner":"guest"})
    team_client._physics_process(0.02)
    check(team_client.props.get_child_count()==1 and team_client.props.get_child(0).visible,"tow line")
    team_client.end_team()
    team_client.team_event({"kind":"herd","leader":"host","partner":"guest","flock":[1,3],"goal":[1,33]})
    check(team_client.props.get_child_count()==4,"shared flock and pasture")
    team_client.disconnect_room()
    check(team_client.props.get_child_count()==0 and team_client.team.is_empty(),"team disconnect cleanup")
    if OS.get_environment("PORT") == "18765":
        var net = w.online
        net.endpoint.text = "ws://127.0.0.1:18765"
        net.action("Connect")
        for i in range(90):
            await get_tree().process_frame
            if net.account != "": break
        check(net.account != "", "Godot room connection")
        check(net.pay_ticket.length()==32 and net.coins>=0,"room payment capability")
        var peer:=WebSocketPeer.new()
        peer.connect_to_url(net.endpoint.text)
        var joined:=false
        var credited:=false
        var sent:=false
        var balance:int=net.coins
        var deadline:=Time.get_ticks_msec()+8000
        while Time.get_ticks_msec()<deadline:
            await get_tree().process_frame
            peer.poll()
            if not joined and peer.get_ready_state()==WebSocketPeer.STATE_OPEN:
                peer.send_text(JSON.stringify({"room":net.room.text,"token":""}))
                joined=true
            while peer.get_available_packet_count()>0:
                var reply=JSON.parse_string(peer.get_packet().get_string_from_utf8())
                if reply.has("received"):
                    credited=reply.received==7 and reply.coins==107 and reply.sender==net.account
            if not sent and net.players.item_count>0:
                net.players.select(0)
                net.action("₵ Илгээх")
                check(net.pay_dialog.visible,"payment confirmation opens")
                net.amount.value=7
                net.pay_dialog.get_ok_button().pressed.emit()
                net.confirm_payment()
                sent=true
            if credited and net.coins==balance-7: break
        check(credited and net.coins==balance-7,"Godot wallet sends seven coins once")
        # Pump the second socket until the close handshake is complete.
        peer.close()
        deadline=Time.get_ticks_msec()+5000
        while peer.get_ready_state()!=WebSocketPeer.STATE_CLOSED and Time.get_ticks_msec()<deadline:
            peer.poll()
            await get_tree().process_frame
        check(peer.get_ready_state()==WebSocketPeer.STATE_CLOSED,"payment recipient disconnects cleanly")
        var samples := PackedVector2Array()
        for i in 3840: samples.append(Vector2(0.5,0.5))
        var decoded:PackedVector2Array = net.voice.decode(net.voice.encode(samples))
        check(decoded.size()==640 and absf(decoded[0].x-0.5)<0.001 and net.voice.decode("bad").is_empty(),"voice resample and reject invalid frames")
        net.action("Cloud save")
        deadline=Time.get_ticks_msec()+5000
        while Time.get_ticks_msec()<deadline:
            await get_tree().process_frame
            if net.revision > 0: break
        w.life.cash = 1
        c.data.model = 0
        net.action("Cloud load")
        deadline=Time.get_ticks_msec()+5000
        while Time.get_ticks_msec()<deadline:
            await get_tree().process_frame
            if not net.syncing: break
        check(w.life.cash == 17000 and c.data.model == 3, "Godot cloud round trip")
        net.action("Leave")
    get_tree().quit(failures)
