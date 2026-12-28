extends VBoxContainer
const DEFAULT_SERVER := "wss://nomad-life-server.onrender.com"

var world
var voice = preload("res://scripts/frontier/voice.gd").new()
var google_mode := false
var transfer := LineEdit.new()
var talk := Button.new()
var members := []
var socket := WebSocketPeer.new()
const ROLES := ["Driver","Herder","Mechanic","Medic","Police"]
var roles := OptionButton.new()
var endpoint := LineEdit.new()
var room := LineEdit.new()
var message := LineEdit.new()
var status := Label.new()
var log_line := Label.new()
var players := OptionButton.new()
var remote := {}
var account := ""
var revision := 0
var pay_ticket:=""
var pay_to:=""
var coins:=0
var pay_dialog:=ConfirmationDialog.new()
var amount:=SpinBox.new()

func confirm_payment() -> void:
    amount.apply()
    if pay_ticket.is_empty() or pay_to not in members or pay_to==account or coins<amount.value:
        log_line.text="Хүлээн авагч, үлдэгдлээ шалгана уу"
        return
    if socket.get_ready_state()!=WebSocketPeer.STATE_OPEN: return
    var order:={"op":"pay","ticket":pay_ticket,"to":pay_to,"amount":int(amount.value)}
    if socket.send_text(JSON.stringify(order))==OK:
        pay_ticket=""
        log_line.text="Шилжүүлж байна…"

var connected := false
var authenticating := false
var timer := 0.0
var identity := ConfigFile.new()
var friends := []
var server := ""
var syncing := false

var login_proof := ""
var login_grant := ""
var login_socket: WebSocketPeer
var login_deadline := 0
var login_next := 0
var login_sent := false
var login_timeout := 0

func cancel_login() -> void:
    login_proof = ""
    login_grant = ""
    if login_socket:
        login_socket.close()
        login_socket = null
    transfer.editable = true

func begin_google() -> String:
    cancel_login()
    login_proof = Crypto.new().generate_random_bytes(32).hex_encode()
    login_deadline = Time.get_ticks_msec() + 300000
    login_next = Time.get_ticks_msec() + 2500
    transfer.editable = false
    var device := login_proof.sha256_text()
    log_line.text = "Google · %s · Буцаж ирэхэд холбоно" % device.left(6).to_upper()
    return "https://nomad-life-server.onrender.com/auth/game?device=" + device

func poll_google() -> void:
    var now := Time.get_ticks_msec()
    if now >= login_deadline or endpoint.text.strip_edges() != DEFAULT_SERVER:
        cancel_login()
        log_line.text = "Google нэвтрэлтийг дахин эхлүүлнэ үү"
        return
    if login_socket == null:
        if now < login_next: return
        login_socket = WebSocketPeer.new()
        login_sent = false
        login_timeout = now + 20000
        if login_socket.connect_to_url(DEFAULT_SERVER) != OK:
            login_socket = null
            login_next = now + 3000
        return
    login_socket.poll()
    var state := login_socket.get_ready_state()
    if state == WebSocketPeer.STATE_OPEN and not login_sent:
        login_sent = true
        login_socket.send_text(JSON.stringify({"google_proof":login_proof}))
    if login_socket.get_available_packet_count() > 0:
        var response = JSON.parse_string(login_socket.get_packet().get_string_from_utf8())
        if response is Dictionary and response.get("google_ticket") is String:
            cancel_login()
            login_grant = response.google_ticket
            action("Connect")
            if not connected: login_grant = ""
            return
        login_socket.close()
        login_socket = null
        login_next = now + 3000
    elif state == WebSocketPeer.STATE_CLOSED or now >= login_timeout:
        login_socket.close()
        login_socket = null
        login_next = now + 3000

func setup(parent) -> void:
    world = parent
    identity.load("user://online.cfg")
    endpoint.text = identity.get_value("connection","last",DEFAULT_SERVER)
    add_child(voice)
    add_child(pay_dialog)
    pay_dialog.title="Зоос шилжүүлэх"
    pay_dialog.ok_button_text="Шилжүүлэх"
    pay_dialog.cancel_button_text="Буцах"
    pay_dialog.confirmed.connect(confirm_payment)
    amount.min_value=1
    amount.max_value=1000
    amount.prefix="₵"
    amount.custom_minimum_size=Vector2(205,46)
    pay_dialog.add_child(amount)
    transfer.placeholder_text = "Шилжүүлэх код • 120 сек"
    transfer.max_length = 20
    transfer.secret = true
    transfer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    talk.text = "Дарж ярих"
    talk.button_down.connect(start_voice)
    talk.button_up.connect(voice.stop)
    visibility_changed.connect(voice.stop)
    endpoint.placeholder_text = "Trusted wss:// server or ws://127.0.0.1:8765"
    room.placeholder_text = "Room code • blank creates room"
    room.max_length = 12
    message.placeholder_text = "Chat"
    message.max_length = 120
    status.text = "Offline • private rooms"
    for line in [status, log_line]:
        line.clip_text = true
        line.custom_minimum_size.x = 560
    for role in ROLES: roles.add_item(role)
    roles.item_selected.connect(select_role)
    for item in [endpoint, room, status, log_line, message, roles]:
        add_child(item)
    setup_teams()
    var tools := HBoxContainer.new()
    add_child(tools)
    tools.add_child(transfer)
    tools.add_child(talk)
    for title in ["Mute","MONGOLIA","Transfer","Google","Guest"]:
        var button := Button.new()
        button.text = title
        tools.add_child(button)
        button.pressed.connect(action.bind(title))
    for titles in [["Connect","Leave","Send","Add friend"],["Offer wool","Buy ₵10","Cloud save","Cloud load"],["List car","Buy ₵50","Co-op wool","Rank"],["Feed ₵5","Sheep ₵25","Produce","Copy code","₵ Илгээх"]]:
        var row := HBoxContainer.new()
        add_child(row)
        for title in titles:
            var button := Button.new()
            button.text = title
            row.add_child(button)
            button.pressed.connect(action.bind(title))

func start_voice() -> void:
    if account.is_empty(): return
    if not voice.start(): log_line.text="Микрофоны зөвшөөрөл өгөөд дахин дарна уу"

func _notification(what:int) -> void:
    if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_APPLICATION_PAUSED:
        voice.stop()

func select_role(index:int) -> void:
    if not account.is_empty(): send({"op":"role","role":ROLES[index]})

func send(data: Dictionary) -> void:
    if socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
        socket.send_text(JSON.stringify(data))

func action(title: String) -> void:
    if title in ["Cloud save","Cloud load"] and "journey" in world and world.journey!=null and world.journey.mode!="":
        log_line.text="Local profile • separate save"
        return
    if title=="Mute":
        voice.muted = not voice.muted
        if voice.muted: voice.prune([])
        log_line.text = "Voice muted" if voice.muted else "Voice enabled"
        return
    if title in ["Google", "Guest"]:
        if connected:
            log_line.text = "Эхлээд Leave дарна уу"
            return
        cancel_login()
        google_mode = title == "Google"
        transfer.clear()
        transfer.placeholder_text = "Google код" if google_mode else "Шилжүүлэх код • 120 сек"
        if google_mode:
            endpoint.text = DEFAULT_SERVER
            var link := begin_google()
            login_next = login_deadline
            var dialog := ConfirmationDialog.new()
            dialog.title = "Google · NOMAD LIFE"
            dialog.dialog_text = "Хөтөч дээр энэ тэмдэглэгээг шалгаарай\n\n" + login_proof.sha256_text().left(6).to_upper()
            dialog.ok_button_text = "Хөтөч нээх"
            dialog.cancel_button_text = "Цуцлах"
            add_child(dialog)
            dialog.confirmed.connect(func():
                login_next = Time.get_ticks_msec() + 2500
                if login_proof.is_empty() or OS.shell_open(link) != OK:
                    cancel_login()
                    log_line.text = "Хөтөч нээгдсэнгүй"
                dialog.queue_free()
            )
            dialog.canceled.connect(func():
                cancel_login()
                log_line.text = "Нэвтрэлтийг цуцаллаа"
                dialog.queue_free()
            )
            dialog.popup_centered()
        else:
            log_line.text = "Зочин"
        return
    if title=="Transfer":
        if google_mode:
            log_line.text = "Шинэ төхөөрөмж дээр Google-ээр нэвтэрнэ үү"
            return
        if not account.is_empty(): send({"op":"transfer"})
        return
    if not login_proof.is_empty():
        if title == "Leave":
            cancel_login()
            log_line.text = "Нэвтрэлтийг цуцаллаа"
        elif title == "MONGOLIA":
            room.text = "MONGOLIA"
        return
    if title=="MONGOLIA" and not connected:
        room.text="MONGOLIA"
        title="Connect"
    if title == "Connect":
        if connected: return
        server = endpoint.text.strip_edges()
        if not (server.begins_with("wss://") or server.begins_with("ws://127.0.0.1:")):
            status.text = "Use WSS"
            return
        if google_mode and (server != DEFAULT_SERVER or (login_grant.is_empty() and transfer.text.length() != 20 and
                not (transfer.text.is_empty() and identity.has_section_key(server.sha256_text(),"google_token")))):
            log_line.text = "Google код болон серверээ шалгана уу"
            return
        if not google_mode and transfer.text!="" and identity.has_section_key(server.sha256_text(),"token"):
            log_line.text="Энэ төхөөрөмжид бүртгэл байна"
            return
        socket = WebSocketPeer.new()
        if socket.connect_to_url(server) == OK:
            connected = true
            authenticating = true
            status.text = "Connecting…"
        return
    if title == "Leave":
        socket.close()
        disconnect_room()
        return
    if account.is_empty(): return
    match title:
        "₵ Илгээх":
            if pay_ticket.is_empty() or players.selected<0 or coins<1:
                log_line.text="Тоглогч, сервер болон үлдэгдлээ шалгана уу"
                return
            pay_to=players.get_item_text(players.selected)
            pay_dialog.title="%s  •  Үлдэгдэл ₵%d"%[pay_to,coins]
            amount.max_value=mini(1000,coins)
            amount.value=mini(10,coins)
            pay_dialog.popup_centered(Vector2i(370,155))
        "Feed ₵5": send({"op":"feed"})
        "Sheep ₵25": send({"op":"expand"})
        "Produce": send({"op":"produce"})
        "Copy code": DisplayServer.clipboard_set(room.text)
        "Rank": send({"op":"rank"})
        "Co-op wool": send({"op":"coop"})
        "Send":
            send({"op":"chat","text":message.text})
            message.clear()
        "Cloud save":
            var config := ConfigFile.new()
            world.life.save(config)
            world.career.save(config)
            if world.has_method("build_screen"): world.drive_hud.save_profile(config)
            var snapshot := {"career":config.get_value("frontier","career")}
            for key in config.get_section_keys("steppe"):
                snapshot[key] = config.get_value("steppe", key)
            send({"op":"save","revision":revision,"data":JSON.stringify(snapshot)})
        "Cloud load":
            syncing = true
            send({"op":"load"})
        _:
            if players.selected < 0: return
            var op = {"List car":"list_car","Buy ₵50":"buy_car","Add friend":"friend","Offer wool":"offer","Buy ₵10":"buy"}[title]
            send({"op":op,"to":players.get_item_text(players.selected)})

func disconnect_room() -> void:
    end_team()
    hidden_riders.clear()
    invitation.hide()
    offer={}
    pay_ticket=""
    pay_to=""
    coins=0
    pay_dialog.hide()
    login_grant = ""
    connected = false
    syncing = false
    account = ""
    members.clear()
    voice.stop()
    voice.prune([])
    players.clear()
    for car in remote.values(): car.queue_free()
    remote.clear()
    status.text = "Offline"

func _process(delta: float) -> void:
    if not login_proof.is_empty():
        poll_google()
        return
    if not connected: return
    socket.poll()
    if socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
        disconnect_room()
        return
    if socket.get_ready_state() != WebSocketPeer.STATE_OPEN: return
    if authenticating:
        authenticating = false
        var slot := "google_token" if google_mode else "token"
        var hello := {"room":room.text, "token":identity.get_value(server.sha256_text(), slot, "")}
        if google_mode and not login_grant.is_empty():
            hello["google"] = login_grant
            login_grant = ""
        elif not transfer.text.is_empty():
            hello["google" if google_mode else "transfer"] = transfer.text.strip_edges()
        send(hello)
        transfer.clear()
    if voice.mic.playing:
        if not talk.button_pressed or not is_visible_in_tree(): voice.stop()
        var packet:String = voice.packet()
        if packet!="": send({"op":"call_voice" if team.get("kind")=="call" else "voice","pcm":packet})
    while socket.get_available_packet_count() > 0:
        var msg = JSON.parse_string(socket.get_packet().get_string_from_utf8())
        if msg is Dictionary: receive(msg)
    timer -= delta
    if timer <= 0 and not account.is_empty():
        timer = 0.15
        var actor: Node3D = world.actor()
        var p := actor.position
        send({"op":"pose","foot":world.rider.walking,"p":[p.x,p.y,p.z,actor.rotation.y]})

func receive(msg: Dictionary) -> void:
    if msg.has("invite") and msg.get("kind") in TEAM_MODES and not invitation.visible:
        offer={"op":"accept","from":msg.invite,"kind":msg.kind}
        invitation.dialog_text="%s • %s"%[msg.invite,TEAM_NAMES[TEAM_MODES.find(msg.kind)]]
        invitation.popup_centered()
    if msg.has("team"): team_event(msg.team)
    if msg.has("speaker") and msg.speaker in members and msg.get("pcm") is String:
        voice.listen(msg.speaker,msg.pcm)
    if msg.has("transfer"):
        DisplayServer.clipboard_set(msg.transfer)
        log_line.text="Код хуулагдлаа • Leave → шинэ төхөөрөмжид 120 сек дотор оруул"
    if msg.has("me"):
        identity.set_value("connection","last",server)
        account = msg.me
        select_role(roles.selected)
        friends = msg.friends
        room.text = msg.room
        identity.set_value(server.sha256_text(), "google_token" if google_mode else "token", msg.token)
        if identity.save("user://online.cfg") != OK: log_line.text = "Account storage failed"
    if msg.has("revision"): revision = int(msg.revision)
    if msg.has("pay_ticket"): pay_ticket=msg.pay_ticket
    if msg.has("paid"): log_line.text="%s рүү ₵%d шилжүүллээ"%[msg.to,msg.paid]
    if msg.has("received"): log_line.text="%s-ээс ₵%d ирлээ"%[msg.sender,msg.received]
    if msg.has("coins"): coins=int(msg.coins)
    if msg.has("coins"): status.text = "%s • ₵%d • Wool %d • Trucks %d • Friends %s" % [account,msg.coins,msg.wool,msg.get("trucks",0),str(friends)]
    if msg.has("ranch"):
        log_line.text = "Team • Sheep %d • Feed %d • Sales ₵%d" % [msg.ranch.herd,msg.ranch.feed,msg.ranch.revenue]
    if msg.has("role"): log_line.text = "RP • "+str(msg.role)
    if msg.has("rank"): log_line.text = str(msg.rank)
    if msg.has("listing"): log_line.text = "Truck offered by " + str(msg.listing)
    if msg.has("members"):
        members=msg.members
        voice.prune(members)
        players.clear()
        for id in msg.members:
            if id != account: players.add_item(id)
        for id in remote.keys():
            if id not in msg.members:
                remote[id].queue_free()
                remote.erase(id)
    if msg.has("chat"): log_line.text = msg.chat
    if msg.has("error"): log_line.text = msg.error
    if msg.has("saved"): log_line.text = "Career saved"
    if msg.has("offer"): log_line.text = "Wool offered by " + msg.offer
    if msg.has("friend"):
        if msg.friend not in friends: friends.append(msg.friend)
        log_line.text = "Added " + msg.friend
    if syncing and msg.has("data"):
        syncing = false
        var config := ConfigFile.new()
        var snapshot = JSON.parse_string(msg.data) if msg.data is String and msg.data.length() <= 8000 else null
        if snapshot is Dictionary and snapshot.get("career") is Dictionary and snapshot.has("stage"):
            for key in ["stage","cash","clock","deliveries","herd","energy"]:
                if snapshot.get(key) is float: config.set_value("steppe",key,snapshot[key])
            var saved: Dictionary = snapshot.career
            for key in world.career.data:
                if world.career.data[key] is int and saved.get(key) is float:
                    saved[key] = int(clampf(saved[key], -1, 10000000))
            if saved.get("animals") is Array:
                saved.animals = saved.animals.map(func(n): return int(n) if n is float else -1)
            config.set_value("frontier","career",saved)
            world.life.restore(config)
            world.career.restore(config)
            log_line.text = "Career restored"
        else: log_line.text = "No career"
    if msg.has("player") and msg.player != account:
        var id = msg.player
        if not msg.p is Array or msg.p.size() != 4 or not msg.p.all(func(v): return v is float and is_finite(v)) or absf(msg.p[0])>10100 or absf(msg.p[1])>10100 or msg.p[2]< -10100 or msg.p[2]>16100 or absf(msg.p[3])>10100: return
        if not remote.has(id):
            if remote.size() >= 31: return
            var proxy := Node3D.new()
            world.add_child(proxy)
            var figure:=Node3D.new()
            figure.name="Walker"
            proxy.add_child(figure)
            world.block(figure,Vector3.UP*1.61,Vector3.ONE*0.31,Color.TAN)
            world.block(figure,Vector3.UP*1.08,Vector3(0.48,0.74,0.32),Color.ROYAL_BLUE)
            for side in [-1,1]:
                world.block(figure,Vector3(side*0.13,0.37,0),Vector3(0.19,0.74,0.22),Color.DARK_SLATE_GRAY)
                world.block(figure,Vector3(side*0.31,1,0),Vector3(0.14,0.69,0.19),Color.ROYAL_BLUE)
            var shell:=Node3D.new()
            shell.name="Vehicle"
            proxy.add_child(shell)
            world.block(shell, Vector3.UP * 0.6, Vector3(1.9, 1, 4), Color.ROYAL_BLUE)
            world.block(shell, Vector3.UP * 1.4, Vector3(1.7, 0.7, 2.8), Color.SLATE_GRAY)
            var tag := Label3D.new()
            tag.name = "Role"
            tag.position.y = 2.45
            tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
            tag.visibility_range_end = 45
            proxy.add_child(tag)
            remote[id] = proxy
        var job:String = msg.get("job","Driver") if msg.get("job") in ROLES else "Driver"
        remote[id].get_node("Role").text = job+" • "+str(id)
        remote[id].visible=not hidden_riders.has(id)
        remote[id].get_node("Walker").visible=msg.get("foot",false)
        remote[id].get_node("Vehicle").visible=not msg.get("foot",false)
        remote[id].position = Vector3(msg.p[0],msg.p[1],msg.p[2])
        remote[id].rotation.y = msg.p[3]

const TEAM_MODES:=["ride","tow","herd","call"]
const TEAM_NAMES:=["Зорчигч суулгах","Машин чирэх","Мал туух","Хувийн дуудлага"]
var previous_view:=false
var team:Dictionary={}
var offer:Dictionary={}
var invitation:=ConfirmationDialog.new()
var props:Node3D
var passenger:=false
var hidden_riders:={}

func setup_teams() -> void:
    var menu:=MenuButton.new()
    menu.text="Хамтрах"
    var row:=HBoxContainer.new()
    add_child(row)
    row.add_child(players)
    players.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    row.add_child(menu)
    for label in TEAM_NAMES: menu.get_popup().add_item(label)
    menu.get_popup().add_item("Хамтралыг цуцлах")
    menu.get_popup().index_pressed.connect(team_action)
    add_child(invitation)
    invitation.title="Хамтрах урилга"
    invitation.ok_button_text="Зөвшөөрөх"
    invitation.cancel_button_text="Татгалзах"
    invitation.confirmed.connect(func():
        if not offer.is_empty(): send(offer)
        offer={})
    invitation.canceled.connect(func(): offer={})
    props=Node3D.new()
    world.add_child(props)

func leave_team() -> void:
    send({"op":"unpair"})

func team_action(i:int) -> void:
    if i==TEAM_MODES.size():
        leave_team()
        return
    if players.selected<0 or account.is_empty(): return
    var peer:=players.get_item_text(players.selected)
    send({"op":"invite","to":peer,"kind":TEAM_MODES[i]})
    log_line.text="Урилга → "+peer

func end_team() -> void:
    if team.get("kind")=="call":
        voice.stop()
        voice.prune([])
        talk.text="Дарж ярих"
    if passenger:
        var rider=world.rider
        rider.seated=false
        rider.set_view(previous_view)
        rider.body.visible=not rider.first_person
        rider.get_node("CollisionShape3D").set_deferred("disabled",false)
        var side:Vector3=rider.position+rider.basis.x*2.4
        rider.position=world.ground(Vector2(side.x,side.z))+Vector3.UP*0.2
        rider.velocity=Vector3.ZERO
    passenger=false
    team={}
    if is_instance_valid(props):
        for item in props.get_children(): item.free()

func team_event(event:Dictionary) -> void:
    var kind:String=event.get("kind","")
    var partner:String=event.get("partner","")
    var leader:String=event.get("leader","")
    if kind=="ride": hidden_riders[partner]=true
    else: hidden_riders.erase(partner)
    if remote.has(partner): remote[partner].visible=kind!="ride"
    if account not in [leader,partner]: return
    if kind=="":
        end_team()
        log_line.text=event.get("reason","")
        world.notice=log_line.text
        world.notice_time=3
        return
    if kind not in TEAM_MODES: return
    var starting:=team.is_empty()
    team=event
    if starting:
        world.notice=TEAM_NAMES[TEAM_MODES.find(kind)]
        world.notice_time=3
        if kind=="call":
            voice.stop()
            voice.prune([])
            talk.text="Дуудлага • Дарж ярих"
        if kind=="ride" and account==partner:
            var rider=world.rider
            if not rider.walking or rider.mounted:
                send({"op":"unpair"})
                return
            passenger=true
            previous_view=rider.first_person
            rider.set_view(false)
            rider.seated=true
            rider.body.hide()
            rider.joystick.reset()
            rider.velocity=Vector3.ZERO
            rider.get_node("CollisionShape3D").set_deferred("disabled",true)
        elif kind=="tow":
            world.block(props,Vector3.ZERO,Vector3.ONE,Color.ORANGE)
        elif kind=="herd":
            var goal:=Label3D.new()
            goal.text="Бэлчээр"
            goal.billboard=BaseMaterial3D.BILLBOARD_ENABLED
            goal.position=world.ground(Vector2(event.goal[0],event.goal[1]))+Vector3.UP*2
            props.add_child(goal)
            for i in 3:
                var sheep:=Node3D.new()
                props.add_child(sheep)
                world.block(sheep,Vector3.UP*0.59,Vector3(0.49,0.48,0.89),Color.FLORAL_WHITE)
                world.block(sheep,Vector3(0,0.75,0.48),Vector3.ONE*0.32,Color("#473632"))
                for side in [-1,1]:
                    for z in [-0.28,0.28]:
                        world.block(sheep,Vector3(side*0.16,0.21,z),Vector3(0.08,0.42,0.09),Color("#473632"))
    if kind=="herd":
        for i in 3:
            props.get_child(1+i).position=world.ground(Vector2(event.flock[0]+(i-1)*1.25,event.flock[1]+i%2))

func _physics_process(_dt:float) -> void:
    if team.is_empty(): return
    var peer:String=team.partner if account==team.leader else team.leader
    if not remote.has(peer): return
    var proxy:Node3D=remote[peer]
    if passenger:
        var rider=world.rider
        rider.body.hide()
        rider.position=proxy.position
        rider.heading=proxy.rotation.y+PI
        rider.rotation.y=rider.heading
    elif team.kind=="tow":
        var car=world.vehicle
        var span:Vector3=proxy.position-car.position
        var cable:Node3D=props.get_child(0)
        cable.visible=span.length()>0.5 and span.length()<16 and span.cross(Vector3.UP).length()>0.01
        if not cable.visible: return
        cable.position=(proxy.position+car.position)*0.5+Vector3.UP*0.19
        cable.look_at(proxy.position+Vector3.UP*0.19,Vector3.UP)
        cable.scale=Vector3(0.033,0.033,span.length())
        if account==team.partner and not car.parking_brake and not car.parked and span.length()>5:
            var direction:=span.normalized()
            var force:=clampf((span.length()-5)*2-car.linear_velocity.dot(direction),0,6)
            car.apply_central_force(direction*car.mass*force)
            if force>1 and car.linear_velocity.dot(direction)>0.5 and "household" in world: world.household.s.stuck=false
