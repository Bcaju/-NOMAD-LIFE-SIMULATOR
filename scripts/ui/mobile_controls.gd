extends CanvasLayer

var clutch: float = 0.0
var gas: float = 0.0
var braking: float = 0.0
var steering_input: float = 0.0

var fingers: Dictionary = {}
var surface: Control

var hand_area:Rect2
var wheel_area: Rect2
var clutch_area: Rect2
var brake_area: Rect2
var gas_area: Rect2
var gear_area: Rect2

var gear_positions: Dictionary = {}
var gear_cursor := Vector2.ZERO
var previous := Vector2.ZERO
var blocked := false
var tilt_unavailable := false
var last_auto := false
var vertical_gate := false
var mode := 0
var plates := {}
const ACCENT := Color("#70baff")
var BASE:Color:
    get: return Color("#0b1222d9") if Settings.values.dark_buttons else Color("#101a2358")
const EDGE := Color("#bdd7ff55")
const ROTATION := 2.35

@onready var vehicle = get_parent()

func _ready() -> void:
    layer = 5

    surface = Control.new()
    add_child(surface)
    surface.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )
    surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
    surface.draw.connect(draw_controls)

    get_viewport().size_changed.connect(layout_controls)
    Settings.changed.connect(layout_controls)
    layout_controls()

func resize_area(area:Rect2,factor:float,offset:Vector2) -> Rect2:
    return Rect2(area.get_center()+offset-area.size*factor*0.5,area.size*factor)

func hand_held() -> bool:
    return fingers.values().has("hand")

func use_vertical_gate() -> bool:
    return vehicle.transmission.hybrid or vehicle.get_node("Camera").mode==1

func layout_controls() -> void:
    var size := get_viewport().get_visible_rect().size
    var w := size.x
    var h := size.y
    var unit := minf(w / 960.0, h / 540.0)

    wheel_area = Rect2(
        Vector2(38, h - 200 * unit - 48),
        Vector2(180, 180) * unit
    )

    clutch_area = Rect2(
        Vector2(w - 310 * unit, h - 125 * unit),
        Vector2(85, 105) * unit
    )

    brake_area = Rect2(
        Vector2(w - 210 * unit, h - 125 * unit),
        Vector2(85, 105) * unit
    )

    gas_area = Rect2(
        Vector2(w - 110 * unit, h - 125 * unit),
        Vector2(85, 105) * unit
    )

    gear_area = Rect2(
        Vector2(w - 210 * unit, h - 320 * unit),
        Vector2(185, 170) * unit
    )

    last_auto = vehicle.transmission.automatic
    vertical_gate = use_vertical_gate()
    if last_auto:
        clutch_area = Rect2()
        gear_area = Rect2(Vector2(w-338*unit,h-197*unit),Vector2(316,57)*unit)
        if vertical_gate:
            gear_area = Rect2(Vector2(w-88*unit,h-417*unit),Vector2(65,278)*unit)
    else:
        clutch_area.position.x -= 9*unit
    var scale_ := clampf(float(Settings.values.touch_size)*0.01,0.75,1.1)
    var lift := clampf(Settings.values.pedal_lift,0,36)*unit
    wheel_area=resize_area(wheel_area,scale_,Vector2(clampf(Settings.values.wheel_inset,0,70)*unit,0))
    gas_area=resize_area(gas_area,scale_,Vector2.UP*lift)
    brake_area=resize_area(brake_area,scale_,Vector2.UP*lift)
    if not last_auto: clutch_area=resize_area(clutch_area,scale_,Vector2.UP*lift)
    gear_area.position.y-=lift
    var height := 211 if not last_auto else (202 if vertical_gate else 273)
    hand_area=Rect2(Vector2(w-302*unit,h-height*unit-lift),Vector2(72,66)*unit)
    if last_auto and vertical_gate: hand_area.position.x=w-193*unit
    var p := gear_area.position
    var s := gear_area.size

    gear_positions = {
        1: p + s * Vector2(0.20, 0.20),
        2: p + s * Vector2(0.20, 0.80),
        3: p + s * Vector2(0.50, 0.20),
        4: p + s * Vector2(0.50, 0.80),
        0: p + s * Vector2(0.50, 0.50),
        -1: p + s * Vector2(0.80, 0.80)
    }

func _process(delta: float) -> void:
    if vertical_gate!=use_vertical_gate() or last_auto!=vehicle.transmission.automatic or mode!=Settings.values.steering_mode:
        clear_controls()
        mode = Settings.values.steering_mode
        layout_controls()
    surface.visible = Settings.values["mobile_controls"] and not blocked
    surface.modulate.a = float(
        Settings.values["control_opacity"]
    ) / 100.0

    if not surface.visible:
        clear_controls()
        return

    if not fingers.values().has("clutch"):
        clutch = move_toward(clutch, 0.0, delta * float(Settings.values["clutch_speed"]) / 100.0)

    if not fingers.values().has("gas"):
        gas = move_toward(gas, 0.0, delta * 8.0)

    if not fingers.values().has("brake"):
        braking = move_toward(braking, 0.0, delta * 8.0)

    if mode==2 and not fingers.values().has("wheel"):
        var g := Input.get_gravity()
        if g.length()<1: g = Input.get_accelerometer()
        tilt_unavailable = g.length()<1
        steering_input = lerpf(steering_input,tilt_axis(g.x),1-exp(-delta*8))
    elif not fingers.values().has("wheel"):
        steering_input = move_toward(
            steering_input, 0.0, delta * 3.0
        )

    surface.queue_redraw()

func _input(event: InputEvent) -> void:
    if blocked or not visible or event.device == -1 or not Settings.values["mobile_controls"]:
        return

    if event is InputEventScreenTouch:
        if event.pressed:
            begin_touch(event.index, event.position)
        else:
            end_touch(event.index, event.position)

    elif event is InputEventScreenDrag:
        move_touch(event.index, event.position)

    elif event is InputEventMouseButton:
        if event.device == -1:
            return
        if event.button_index == MOUSE_BUTTON_LEFT:
            if event.pressed:
                begin_touch(-1, event.position)
            else:
                end_touch(-1, event.position)

    elif event is InputEventMouseMotion:
        if event.device != -1 and fingers.has(-1):
            move_touch(-1, event.position)

func begin_touch(id: int, pos: Vector2) -> void:
    var target := ""

    if hand_area.has_point(pos):
        target="hand"
    elif wheel_area.has_point(pos):
        target = "wheel"
    elif clutch_area.has_point(pos):
        target = "clutch"
    elif brake_area.has_point(pos):
        target = "brake"
    elif gas_area.has_point(pos):
        target = "gas"
    elif gear_area.has_point(pos):
        target = "gear"

    if target == "" or fingers.values().has(target):
        return

    if target=="wheel":
        if mode==2 and not tilt_unavailable: return
        if mode!=0 and pos.y < wheel_area.get_center().y: return
        previous = pos-wheel_area.get_center()
    fingers[id] = target
    move_touch(id, pos)

func move_touch(id: int, pos: Vector2) -> void:
    if not fingers.has(id):
        return

    match fingers[id]:
        "wheel":
            var now := pos-wheel_area.get_center()
            if mode!=0:
                steering_input = 1.0 if now.x<0 else -1.0
            else:
                var dead := wheel_area.size.x * 0.16
                if previous.length()>dead and now.length()>dead:
                    steering_input = clampf(steering_input-previous.angle_to(now)/ROTATION,-1,1)
                previous = now
        "clutch":
            clutch = pedal_value(clutch_area, pos) if Settings.values.analog_clutch else 1.0
        "brake":
            braking = pedal_value(brake_area, pos) if Settings.values.analog_brake else 1.0
        "gas":
            gas = pedal_value(gas_area, pos) if Settings.values.analog_gas else 1.0
        "gear":
            gear_cursor = pos

func pedal_value(area: Rect2, pos: Vector2) -> float:
    return clampf(
        1.0 - (pos.y - area.position.y) / area.size.y,
        0.0, 1.0
    )

func end_touch(id: int, pos: Vector2) -> void:
    if not fingers.has(id):
        return

    if fingers[id]=="gear" and vehicle.transmission.automatic:
        if gear_area.has_point(pos):
            var options: Array = vehicle.transmission.ranges()
            var axis := 1 if vertical_gate else 0
            var index := clampi(floori((pos[axis]-gear_area.position[axis])*options.size()/gear_area.size[axis]),0,options.size()-1)
            vehicle.transmission.select_range(vehicle,options[index])
    elif fingers[id] == "gear":
        var nearest: int = 0
        var distance: float = INF

        for gear in gear_positions:
            var d: float = pos.distance_to(
                gear_positions[gear]
            )
            if d < distance:
                distance = d
                nearest = gear

        if gear_area.has_point(pos):
            if distance < gear_area.size.x * 0.18:
                vehicle.motor.clutch = maxf(
                    clutch, vehicle.clutch_input
                )
                vehicle.motor.shift_gear(nearest)

    fingers.erase(id)

func tilt_axis(x: float) -> float:
    return -signf(x)*clampf((absf(x)-0.42)/4.2,0,1)

func plate(area: Rect2, tint: Color, edge: Color, radius := 14) -> void:
    if not Settings.values.dark_buttons and edge==EDGE: edge=Color("#ffffff99")
    var key := str(tint)+str(edge)+str(radius)
    if not plates.has(key):
        var box := StyleBoxFlat.new()
        box.bg_color = tint
        box.border_color = edge
        box.set_border_width_all(1)
        box.set_corner_radius_all(radius)
        plates[key] = box
    surface.draw_style_box(plates[key],area)

func label(area: Rect2, title: String, color: Color, px := 18) -> void:
    surface.draw_string(ThemeDB.fallback_font,area.position+Vector2(0,area.size.y*0.5+px*0.35),title,HORIZONTAL_ALIGNMENT_CENTER,area.size.x,px,color)

func draw_controls() -> void:
    var c := wheel_area.get_center()
    var r := wheel_area.size.x*0.43
    if mode==0:
        var a := -steering_input*ROTATION
        var active:=fingers.values().has("wheel")
        var glass:=Color("#ffffff77") if active else Color("#ffffff42")
        surface.draw_circle(c,r,Color("#08101b77" if Settings.values.dark_buttons else "#080c1119"))
        surface.draw_arc(c,r,0,TAU,80,Color("#00000037"),15,true)
        surface.draw_arc(c,r,0,TAU,80,glass,12,true)
        for offset in [0.0,PI,PI/2]:
            var dir:=Vector2.from_angle(a+offset)
            surface.draw_line(c+dir*r*0.33,c+dir*(r-6),glass,10,true)
        surface.draw_arc(c,r,a-PI/2-0.064,a-PI/2+0.064,8,Color("#ffffffca"),12,true)
        surface.draw_arc(c,r*0.32,0,TAU,48,Color("#ffffffa0"),6,true)
    elif mode==1 or tilt_unavailable:
        for side in [-1,1]:
            var area := Rect2(c+Vector2(side*r*0.61-48,0),Vector2(96,86))
            var tip:=area.get_center()+Vector2(14*side,0)
            var arrow:=PackedVector2Array([tip+Vector2(-28*side,-24),tip,tip+Vector2(-28*side,24)])
            surface.draw_polyline(arrow,Color("#00000077"),9,true)
            surface.draw_polyline(arrow,ACCENT if side*steering_input<0 else Color.WHITE,5,true)
        if mode==2: label(Rect2(c-Vector2(100,50),Vector2(200,36)),"Tilt unavailable",Color.WHITE)
    else:
        label(wheel_area,"TILT",Color.WHITE)
        surface.draw_line(c+Vector2(-r,35),c+Vector2(r,35),EDGE,4)
        surface.draw_circle(c+Vector2(-steering_input*r,35),10,ACCENT)
    var park:=Color("#ff705b") if hand_held() or vehicle.parking_brake else Color("#ffffffd9")
    surface.draw_arc(hand_area.get_center(),24,0,TAU,42,Color("#00000066"),5,true)
    surface.draw_arc(hand_area.get_center(),24,0,TAU,42,park,2.6,true)
    label(hand_area,"P",park,23)
    draw_pedal(brake_area,"STOP",braking,Color("#ff907a"))
    draw_pedal(gas_area,"GAS",gas,ACCENT)
    plate(gear_area,BASE if Settings.values.dark_buttons else Color("#080b1029"),Color("#ffffff55"),22)
    if vehicle.transmission.automatic:
        var options: Array = vehicle.transmission.ranges()
        var axis := 1 if vertical_gate else 0
        for i in options.size():
            var cell := gear_area
            cell.size[axis] /= options.size()
            cell.position[axis] += i*cell.size[axis]
            var name_: String = options[i]
            var selected: bool = name_==vehicle.transmission.selector
            if selected: plate(cell.grow(-5),Color("#ffffffde"),Color.WHITE,18)
            label(cell,name_,Color("#101a23") if selected else Color.WHITE,21)
        return
    draw_pedal(clutch_area,"CLUTCH",clutch,Color.SKY_BLUE)
    for pair in [[1,2],[3,4],[0,-1]]:
        var tip: Vector2 = gear_positions[pair[1]]
        surface.draw_line(Vector2(tip.x,gear_positions[pair[0]].y),tip,EDGE,5,true)
    surface.draw_line(Vector2(gear_positions[1].x,gear_positions[0].y),Vector2(gear_positions[-1].x,gear_positions[0].y),EDGE,5)
    for gear in gear_positions:
        var p: Vector2 = gear_positions[gear]
        var selected: bool = vehicle.motor.gear==gear
        surface.draw_circle(p,21,Color.WHITE if selected else Color("#131a205e"))
        label(Rect2(p-Vector2.ONE*21,Vector2.ONE*42),"N" if gear==0 else ("R" if gear==-1 else str(gear)),Color("#101a23") if selected else Color.WHITE)
    if fingers.values().has("gear"): surface.draw_circle(gear_cursor,14,Color("#70baffaa"))

func draw_pedal(area: Rect2,title: String,value: float,tint: Color) -> void:
    if not Settings.values.dark_buttons:
        var inset:=area.grow(-7)
        if title=="GAS":
            inset=inset.grow_individual(-10,0,-6,0)
        else:
            inset.position.y+=inset.size.y*0.4
            inset.size.y*=0.6
        # Only the drawing shrinks. Keep the full pedal touch zones.
        var edge:=Color.WHITE if value>0.02 else Color("#ffffffaf")
        plate(inset,Color("#080f162e"),Color("#00000055"),16)
        var shape:StyleBoxFlat=plates.get("pedal")
        if shape==null:
            shape=StyleBoxFlat.new()
            shape.draw_center=false
            shape.set_border_width_all(4)
            shape.set_corner_radius_all(16)
            plates["pedal"]=shape
        shape.border_color=edge
        surface.draw_style_box(shape,inset)
        if value>0.02:
            var bar:=inset.grow(-8)
            bar.position.y+=bar.size.y*(1.0-value)
            bar.size.y*=value
            surface.draw_rect(bar,Color(tint,0.42))
        if title=="CLUTCH": label(inset,"C",edge,18)
        return
    plate(area,BASE,tint if value>0.03 else EDGE)
    surface.draw_line(area.position+Vector2(15,10),area.position+Vector2(area.size.x-15,10),tint,3,true)
    for i in 6:
        var offset := Vector2(17,area.size.y*(0.68-i*0.1))
        surface.draw_line(area.position+offset,area.position+offset+Vector2(area.size.x-34,0),tint if value*6>i else EDGE,5,true)
    label(Rect2(area.position+Vector2(0,area.size.y-37),Vector2(area.size.x,32)),title,Color.WHITE,15)

func clear_controls() -> void:
    fingers.clear()
    clutch = 0.0
    gas = 0.0
    braking = 0.0
    steering_input = 0.0

func _notification(what: int) -> void:
    if what == NOTIFICATION_PAUSED:
        clear_controls()

    if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        fingers.clear()
        clutch = 0.0
        gas = 0.0
        braking = 0.0
        steering_input = 0.0
