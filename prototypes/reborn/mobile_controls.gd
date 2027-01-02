extends Control
var world: Node3D
var owners: Dictionary={}
var joy:=Vector2.ZERO
var gas:=false
var reverse:=false
var brake:=false
const RADIUS:=57.0
const ACTIONS: Array[String]=["E","C","G","F","H","Q","R"]
const LABELS: Array[String]=["EXIT","VIEW","START","DOOR","LIGHT","4L","RESET"]

func setup(owner_world: Node3D) -> void:
    world=owner_world
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    resized.connect(queue_redraw)

func joystick_center() -> Vector2:
    return Vector2(91,size.y-89)

func pedal_rect(key: String) -> Rect2:
    var p:=Vector2(size.x-88,size.y-100)
    if key=="REV":
        p=Vector2(size.x-174,size.y-72)
    if key=="BRAKE":
        p=Vector2(size.x-265,size.y-62)
    return Rect2(p,Vector2(74,64))

func action_rect(i: int) -> Rect2:
    return Rect2(Vector2(size.x-7*64-12+i*64,14),Vector2(58,42))

func release_all() -> void:
    owners.clear()
    joy=Vector2.ZERO
    gas=false
    reverse=false
    brake=false
    queue_redraw()

func route_touch(index: int,pressed: bool,p: Vector2) -> bool:
    if not visible:
        return false
    if not pressed:
        if not owners.has(index):
            return false
        var key: String=owners[index]
        owners.erase(index)
        if key=="joy": joy=Vector2.ZERO
        if key=="GAS": gas=owners.values().has("GAS")
        if key=="REV": reverse=owners.values().has("REV")
        if key=="BRAKE": brake=owners.values().has("BRAKE")
        queue_redraw()
        return true
    if owners.has(index):
        return true
    if p.distance_to(joystick_center())<=RADIUS+23 and not owners.values().has("joy"):
        owners[index]="joy"
        joy=((p-joystick_center())/RADIUS).limit_length()
    else:
        for i in range(ACTIONS.size()):
            if action_rect(i).has_point(p):
                owners[index]="action"
                world.touch_action(ACTIONS[i])
                queue_redraw()
                return true
        if world.seated:
            for k in ["GAS","REV","BRAKE"]:
                if pedal_rect(k).has_point(p):
                    owners[index]=k
                    if k=="GAS": gas=true
                    if k=="REV": reverse=true
                    if k=="BRAKE": brake=true
                    queue_redraw()
                    return true
        owners[index]="look"
    queue_redraw()
    return true

func route_drag(index: int,p: Vector2,relative: Vector2) -> bool:
    if not owners.has(index):
        return false
    if owners[index]=="joy":
        joy=((p-joystick_center())/RADIUS).limit_length()
    elif owners[index]=="look":
        world.touch_look(relative)
    queue_redraw()
    return true

func _input(event: InputEvent) -> void:
    if not visible or not is_instance_valid(world):
        return
    if event is InputEventScreenTouch:
        if route_touch(event.index,event.pressed,get_global_transform_with_canvas().affine_inverse()*event.position):
            get_viewport().set_input_as_handled()
    elif event is InputEventScreenDrag:
        if route_drag(event.index,get_global_transform_with_canvas().affine_inverse()*event.position,event.relative):
            get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
    if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
        release_all()

func drive_vector() -> Vector3:
    return Vector3(float(gas)-float(reverse),-joy.x,float(brake))

func walk_vector() -> Vector2:
    return Vector2(joy.x,-joy.y)

func button(rect: Rect2,label: String,held: bool=false,large: bool=false) -> void:
    var bg:=Color(0.055,0.105,0.13,0.70) if not held else Color(0.18,0.55,0.40,0.92)
    draw_style_box(make_style(bg),rect)
    var font:=ThemeDB.fallback_font
    var font_size:=16 if large else 12
    var width: float=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
    draw_string(font,rect.get_center()+Vector2(-width/2.0,font_size*0.34),label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color(0.94,0.97,0.95))

func make_style(bg: Color) -> StyleBoxFlat:
    var s:=StyleBoxFlat.new()
    s.bg_color=bg
    s.set_corner_radius_all(12)
    s.set_border_width_all(1)
    s.border_color=Color(0.8,0.92,0.90,0.45)
    return s

func _draw() -> void:
    if not is_instance_valid(world):
        return
    var center:=joystick_center()
    draw_circle(center,RADIUS,Color(0.055,0.105,0.13,0.53))
    draw_arc(center,RADIUS,0,TAU,60,Color(0.85,0.92,0.90,0.65),2,true)
    draw_line(center-Vector2(41,0),center+Vector2(41,0),Color(0.8,0.92,0.9,0.40),1,true)
    draw_line(center-Vector2(0,41),center+Vector2(0,41),Color(0.8,0.92,0.9,0.40),1,true)
    draw_circle(center+joy*39,23,Color(0.68,0.82,0.79,0.85))
    for i in range(ACTIONS.size()):
        var label:=LABELS[i]
        if ACTIONS[i]=="E": label="EXIT" if world.seated else "ENTER"
        if ACTIONS[i]=="G": label="STOP" if world.vehicle.engine_running else "START"
        button(action_rect(i),label,ACTIONS[i]=="Q" and world.vehicle.low_range)
    if world.seated:
        button(pedal_rect("GAS"),"GAS",gas,true)
        button(pedal_rect("REV"),"REV",reverse,true)
        button(pedal_rect("BRAKE"),"BRAKE",brake,true)
