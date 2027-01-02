extends Control
# Opt-in preview: only a verified server response sets identity; no offline save upload.
const SERVER: String="wss://nomad-life-server.onrender.com"
const WEB_LOGIN: String="https://nomad-life-server.onrender.com/auth/game?device="
var world: Node3D
var identity: String=""
var provider: String=""
var mode: String=""
var status: Label
var heading: Label
var phone: LineEdit
var code: LineEdit
var primary: Button
var secondary: Button
var proof: String=""
var socket: WebSocketPeer
var first_message: Dictionary={}
var waiting_initial:=false
var deadline:=0
var enabled:=false

func setup(owner: Node3D) -> void:
    world=owner
    enabled=bool(ProjectSettings.get_setting("reborn/identity_enabled",false))
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter=Control.MOUSE_FILTER_STOP
    var shade:=ColorRect.new()
    shade.color=Color(0.012,0.025,0.033,0.22)
    add_child(shade)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var center:=CenterContainer.new()
    add_child(center)
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var panel:=PanelContainer.new()
    panel.custom_minimum_size=Vector2(270,350)
    var bg:=StyleBoxFlat.new()
    bg.bg_color=Color("#172532")
    bg.border_color=Color("#577585")
    bg.set_border_width_all(1)
    bg.set_corner_radius_all(16)
    bg.content_margin_left=14
    bg.content_margin_right=14
    bg.content_margin_top=18
    bg.content_margin_bottom=18
    panel.add_theme_stylebox_override("panel",bg)
    center.add_child(panel)
    var col:=VBoxContainer.new()
    col.add_theme_constant_override("separation",8)
    panel.add_child(col)
    heading=Label.new()
    heading.add_theme_font_size_override("font_size",18)
    col.add_child(heading)
    var description:=Label.new()
    description.text="Online identity is separate from local game money."
    description.modulate=Color("#b9cecb")
    description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    description.custom_minimum_size.x=238
    description.add_theme_font_size_override("font_size",13)
    col.add_child(description)
    phone=LineEdit.new()
    phone.placeholder_text="+97612345678"
    phone.max_length=12
    phone.custom_minimum_size.y=40
    col.add_child(phone)
    code=LineEdit.new()
    code.placeholder_text="SMS verification code"
    code.max_length=10
    code.secret=true
    code.custom_minimum_size.y=40
    col.add_child(code)
    status=Label.new()
    status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    status.custom_minimum_size=Vector2(238,66)
    status.add_theme_font_size_override("font_size",13)
    col.add_child(status)
    primary=Button.new()
    primary.custom_minimum_size.y=40
    primary.add_theme_font_size_override("font_size",13)
    primary.pressed.connect(primary_action)
    col.add_child(primary)
    secondary=Button.new()
    secondary.custom_minimum_size.y=38
    secondary.add_theme_font_size_override("font_size",13)
    secondary.pressed.connect(check_google)
    col.add_child(secondary)
    var cancel:=Button.new()
    cancel.text="BACK TO LOCAL PROFILE"
    cancel.custom_minimum_size.y=38
    cancel.add_theme_font_size_override("font_size",13)
    cancel.pressed.connect(close_dialog)
    col.add_child(cancel)
    hide()

func summary() -> String:
    if identity!="": return "VERIFIED: "+provider.to_upper()+"  /  "+identity.substr(0,12)
    return "Local progress only  /  Online preview "+("enabled" if enabled else "not deployed")

func open_mode(which: String) -> void:
    close_socket()
    world.touch_ui.release_all()
    world.touch_ui.menu="phone"
    mode=which
    proof=""
    heading.text="GOOGLE ACCOUNT" if which=="google" else "PHONE ACCOUNT"
    phone.visible=which=="phone"
    code.visible=false
    phone.text=""
    code.text=""
    primary.text="OPEN SECURE GOOGLE LOGIN" if which=="google" else "SEND SMS CODE"
    secondary.text="CHECK BROWSER APPROVAL"
    secondary.visible=which=="google"
    secondary.disabled=true
    primary.disabled=not enabled
    status.text="Online server preview is not deployed. Local profile remains available." if not enabled else ("Your browser will display a matching device code." if which=="google" else "Mongolian phone number. SMS service must be configured.")
    show()

func sign_out() -> void:
    identity=""
    provider=""
    close_dialog()

func close_socket() -> void:
    if socket!=null: socket.close()
    socket=null
    waiting_initial=false
    first_message={}
    deadline=0

func close_dialog() -> void:
    close_socket()
    proof=""
    phone.text=""
    code.text=""
    hide()

func primary_action() -> void:
    if not enabled: return
    if mode=="google":
        proof=Crypto.new().generate_random_bytes(32).hex_encode()
        var key:=proof.sha256_text()
        if OS.shell_open(WEB_LOGIN+key)==OK:
            status.text="Match code "+key.substr(0,6).to_upper()+". After browser approval, return and press CHECK."
            secondary.disabled=false
        else:
            status.text="Could not open browser."
            proof=""
    elif code.visible:
        var regex:=RegEx.new()
        regex.compile("^[0-9]{4,10}$")
        if regex.search(code.text)==null:
            status.text="Enter the code from your SMS."
            return
        if socket!=null and socket.get_ready_state()==WebSocketPeer.STATE_OPEN:
            socket.send_text(JSON.stringify({"code":code.text}))
            code.text=""
            primary.disabled=true
            status.text="Verifying with provider..."
        else: status.text="Connection expired; reopen phone sign-in."
    else:
        var regex:=RegEx.new()
        regex.compile("^\\+976[0-9]{8}$")
        if regex.search(phone.text)==null:
            status.text="Use +976 followed by 8 digits."
            return
        start({"reborn_auth":"phone","number":phone.text})
        phone.text=""
        primary.disabled=true

func check_google() -> void:
    if enabled and proof!="":
        secondary.disabled=true
        start({"reborn_auth":"google","proof":proof})

func start(message: Dictionary) -> void:
    close_socket()
    socket=WebSocketPeer.new()
    first_message=message
    waiting_initial=true
    deadline=Time.get_ticks_msec()+20000
    if socket.connect_to_url(SERVER)!=OK:
        close_socket()
        status.text="Connection unavailable."
        primary.disabled=false
        secondary.disabled=proof==""
        return
    status.text="Connecting to identity server..."

func apply_response(msg: Dictionary) -> void:
    match String(msg.get("status","")):
        "verified":
            var id_value: Variant=msg.get("account_id")
            var provider_value: Variant=msg.get("provider")
            var regex:=RegEx.new()
            regex.compile("^[a-f0-9]{24}$")
            if id_value is String and regex.search(id_value)!=null and provider_value==mode:
                identity=id_value
                provider=provider_value
                status.text="Identity verified. Local game save unchanged."
                primary.disabled=true
                secondary.disabled=true
                proof=""
                close_socket()
            else:
                status.text="Invalid server response."
                close_socket()
        "needs_code":
            code.visible=true
            phone.visible=false
            primary.text="VERIFY SMS CODE"
            primary.disabled=false
            deadline=Time.get_ticks_msec()+180000
            status.text="Enter the code sent by the verification service."
        "retry":
            primary.disabled=false
            status.text="Code not approved; try again."
        "waiting":
            status.text="Browser approval not ready. Check again after completing Google login."
            secondary.disabled=false
            close_socket()
        _:
            status.text=String(msg.get("message","Online identity unavailable."))
            close_socket()
            primary.disabled=true

func _process(_dt: float) -> void:
    if socket==null: return
    socket.poll()
    if socket.get_ready_state()==WebSocketPeer.STATE_OPEN:
        if waiting_initial:
            socket.send_text(JSON.stringify(first_message))
            first_message={}
            waiting_initial=false
        while socket!=null and socket.get_available_packet_count()>0:
            var raw:=socket.get_packet().get_string_from_utf8()
            var data: Variant=JSON.parse_string(raw)
            if data is Dictionary: apply_response(data)
            else:
                status.text="Invalid identity response."
                close_socket()
    elif socket.get_ready_state()==WebSocketPeer.STATE_CLOSED:
        status.text="Online identity connection closed. Try again."
        close_socket()
        primary.disabled=code.visible
        secondary.disabled=proof==""
    if socket!=null and deadline>0 and Time.get_ticks_msec()>deadline:
        status.text="Online identity connection timed out."
        close_socket()
        primary.disabled=code.visible
        secondary.disabled=proof==""
