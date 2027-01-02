extends Control
# Original NOMAD translucent HUD; all hit tests use the same scaled geometry as drawing.
var world: Node3D
var owners: Dictionary={}
var joy:=Vector2.ZERO
var gas:=false
var reverse:=false
var brake:=false
var steering_mode:=0 # 0 joystick, 1 arrows, 2 wheel
var hud_opacity:=0.78
var show_map:=true
var menu:=""
var wheel_last_angle:=0.0
var style_cache: Dictionary={}
const RADIUS:=62.0
const ACTIONS: Array[String]=["C","H","G","S","E","F","Q","R"]
const MODES: Array[String]=["JOY","ARROWS","WHEEL"]
const SIGNALS: Array[String]=["LEFT","HAZARD","RIGHT","HORN"]
const PANELS: Array[String]=["driver","passenger","rear_left","rear_right","hood","cargo"]
const PANEL_LABELS: Array[String]=["DRIVER","PASSENGER","REAR LEFT","REAR RIGHT","HOOD","CARGO"]
const WHITE:=Color("#f2f6f0")
const TEAL:=Color("#70e2c2")
const AMBER:=Color("#ffd08a")
const SOFT:=Color("#b9cecb")
const DARK:=Color("#102126")

func setup(owner_world: Node3D) -> void:
    world=owner_world
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    resized.connect(queue_redraw)

func scale_factor() -> float:
    return maxf(0.1,minf(size.x/960.0,size.y/540.0))

func logical_size() -> Vector2:
    return size/scale_factor()

func scaled_rect(r: Rect2) -> Rect2:
    return Rect2(r.position*scale_factor(),r.size*scale_factor())

func _joy_center() -> Vector2:
    return Vector2(113,logical_size().y-101)

func joystick_center() -> Vector2:
    return _joy_center()*scale_factor()

func _arrow_rect(side: int) -> Rect2:
    return Rect2(_joy_center()+Vector2(-76 if side<0 else 5,-34),Vector2(71,68))

func arrow_rect(side: int) -> Rect2:
    return scaled_rect(_arrow_rect(side))

func _pedal_rect(key: String) -> Rect2:
    var v:=logical_size()
    match key:
        "GAS": return Rect2(v-Vector2(88,151),Vector2(66,131))
        "BRAKE": return Rect2(v-Vector2(177,106),Vector2(76,86))
        _: return Rect2(v-Vector2(251,78),Vector2(59,58))

func pedal_rect(key: String) -> Rect2:
    return scaled_rect(_pedal_rect(key))

func _action_rect(i: int) -> Rect2:
    var v:=logical_size()
    return Rect2(Vector2(v.x-224+(i%4)*52,15+floori(float(i)/4.0)*53),Vector2(46,46))

func action_rect(i: int) -> Rect2:
    return scaled_rect(_action_rect(i))

func _signal_rect(i: int) -> Rect2:
    var v:=logical_size()
    return Rect2(Vector2(v.x*0.5+43+i*42,v.y-63),Vector2(38,43))

func signal_rect(i: int) -> Rect2:
    return scaled_rect(_signal_rect(i))

func _modal_rect() -> Rect2:
    var v:=logical_size()
    return Rect2(v*0.5-Vector2(204,167),Vector2(408,334))

func _option_rect(row: int,i: int,count: int=3) -> Rect2:
    var r:=_modal_rect()
    var w: float=(r.size.x-44.0-float(count-1)*7.0)/float(count)
    return Rect2(r.position+Vector2(22+float(i)*(w+7),67+row*62),Vector2(w,32))

func option_rect(row: int,i: int,count: int=3) -> Rect2:
    return scaled_rect(_option_rect(row,i,count))

func _panel_rect(i: int) -> Rect2:
    var r:=_modal_rect()
    return Rect2(r.position+Vector2(22+(i%2)*187,76+floori(float(i)/2.0)*73),Vector2(177,61))

func panel_rect(i: int) -> Rect2:
    return scaled_rect(_panel_rect(i))

func _close_rect() -> Rect2:
    var r:=_modal_rect()
    return Rect2(Vector2(r.end.x-52,r.position.y+10),Vector2(40,40))

func close_rect() -> Rect2:
    return scaled_rect(_close_rect())

func release_all() -> void:
    owners.clear()
    joy=Vector2.ZERO
    gas=false
    reverse=false
    brake=false
    wheel_last_angle=0.0
    queue_redraw()

func set_steering_mode(mode: int) -> void:
    steering_mode=clampi(mode,0,2)
    release_all()

func show_menu(which: String) -> void:
    release_all()
    menu=which
    queue_redraw()

func close_menu() -> void:
    show_menu("")

func _handle_action(key: String) -> void:
    match key:
        "S": show_menu("settings")
        "F": show_menu("vehicle")
        "R": show_menu("reset")
        _: world.touch_action(key)

func _handle_modal(p: Vector2) -> void:
    if _close_rect().has_point(p):
        close_menu()
        return
    if menu=="settings":
        for i in range(3):
            if _option_rect(0,i).has_point(p):
                set_steering_mode(i)
                return
            if _option_rect(1,i).has_point(p):
                hud_opacity=[0.48,0.78,1.0][i]
                style_cache.clear()
                return
            if _option_rect(2,i).has_point(p):
                world.set_graphics_profile(i)
                return
        for i in range(2):
            if _option_rect(3,i,2).has_point(p):
                show_map=i==1
                return
    elif menu=="vehicle":
        for i in range(PANELS.size()):
            if _panel_rect(i).has_point(p):
                world.toggle_panel(PANELS[i])
                return
    elif menu=="reset":
        if _option_rect(1,0,2).has_point(p):
            close_menu()
        elif _option_rect(1,1,2).has_point(p):
            close_menu()
            world.touch_action("R")

func route_touch(index: int,pressed: bool,p: Vector2) -> bool:
    if not visible:
        return false
    p/=scale_factor()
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
    if owners.has(index): return true
    if menu!="":
        _handle_modal(p)
        queue_redraw()
        return true
    if world.seated and steering_mode==1:
        for side in [-1,1]:
            if _arrow_rect(side).has_point(p):
                owners[index]="left" if side<0 else "right"
                queue_redraw()
                return true
    elif p.distance_to(_joy_center())<=RADIUS+15 and not owners.values().has("joy"):
        owners[index]="joy"
        if world.seated and steering_mode==2:
            wheel_last_angle=(p-_joy_center()).angle()
            joy=Vector2.ZERO
        else:
            joy=((p-_joy_center())/RADIUS).limit_length()
        queue_redraw()
        return true
    for i in range(ACTIONS.size()):
        if _action_rect(i).has_point(p):
            if world.seated or ACTIONS[i] in ["C","S","E","F","R"]:
                owners[index]="action"
                _handle_action(ACTIONS[i])
            queue_redraw()
            return true
    if world.seated:
        for i in range(SIGNALS.size()):
            if _signal_rect(i).has_point(p):
                owners[index]="action"
                world.touch_action(SIGNALS[i])
                queue_redraw()
                return true
        for k in ["GAS","REV","BRAKE"]:
            if _pedal_rect(k).has_point(p):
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
    if not owners.has(index): return false
    p/=scale_factor()
    if owners[index]=="joy":
        if world.seated and steering_mode==2:
            var d:=p-_joy_center()
            if d.length()>15:
                var angle:=d.angle()
                joy.x=clampf(joy.x+angle_difference(wheel_last_angle,angle)/1.25,-1.0,1.0)
                wheel_last_angle=angle
        else:
            joy=((p-_joy_center())/RADIUS).limit_length()
    elif owners[index]=="look":
        world.touch_look(relative/scale_factor())
    queue_redraw()
    return true

func _input(event: InputEvent) -> void:
    if not visible or not is_instance_valid(world): return
    var inverse:=get_global_transform_with_canvas().affine_inverse()
    if event is InputEventScreenTouch:
        if route_touch(event.index,event.pressed,inverse*event.position): get_viewport().set_input_as_handled()
    elif event is InputEventScreenDrag:
        if route_drag(event.index,inverse*event.position,event.relative): get_viewport().set_input_as_handled()
    elif not OS.has_feature("mobile") and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
        if route_touch(-2,event.pressed,inverse*event.position): get_viewport().set_input_as_handled()
    elif not OS.has_feature("mobile") and event is InputEventMouseMotion and owners.has(-2):
        if route_drag(-2,inverse*event.position,event.relative): get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
    if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
        release_all()

func drive_vector() -> Vector3:
    if menu!="": return Vector3(0,0,1)
    var steer: float=joy.x
    if steering_mode==1:
        steer=float(owners.values().has("right"))-float(owners.values().has("left"))
    return Vector3(float(gas)-float(reverse),-steer,float(brake))

func walk_vector() -> Vector2:
    return Vector2.ZERO if menu!="" else Vector2(joy.x,-joy.y)

func tint(c: Color,a: float=1.0) -> Color:
    return Color(c.r,c.g,c.b,c.a*a*hud_opacity)

func plate(r: Rect2,radius: int=11,active: bool=false,heavy: bool=false) -> void:
    var key:=str(radius)+":"+str(active)+":"+str(heavy)
    if not style_cache.has(key):
        var s:=StyleBoxFlat.new()
        s.bg_color=tint(TEAL,0.24) if active else tint(DARK,0.63 if heavy else 0.39)
        s.set_corner_radius_all(radius)
        s.set_border_width_all(2 if active else 1)
        s.border_color=tint(TEAL,0.95) if active else tint(WHITE,0.52)
        style_cache[key]=s
    draw_style_box(style_cache[key],r)

func txt(value: String,p: Vector2,fs: int=13,col: Color=WHITE,centered: bool=true) -> void:
    var font:=ThemeDB.fallback_font
    var w: float=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
    var pos:=p-Vector2(w*0.5,0) if centered else p
    draw_string(font,pos+Vector2(1,1),value,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,tint(Color.BLACK,0.8))
    draw_string(font,pos,value,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,tint(col))

func path(points: Array,c: Vector2,s: float,col: Color,closed: bool=false,width: float=2.0) -> void:
    var pp:=PackedVector2Array()
    for p in points: pp.append(c+Vector2(p[0],p[1])*s)
    if closed: pp.append(pp[0])
    draw_polyline(pp,col,width,true)

func ico(kind: String,c: Vector2,s: float,col: Color) -> void:
    match kind:
        "C":
            path([[-10,-6],[-6,-6],[-4,-10],[5,-10],[7,-6],[11,-6],[11,8],[-11,8],[-11,-6]],c,s,col,true)
            draw_arc(c,5*s,0,TAU,20,col,2,true)
        "H":
            path([[-10,-9],[-3,-9],[3,-6],[6,0],[3,6],[-3,9],[-10,9]],c,s,col,true)
            for y in [-7,0,7]: draw_line(c+Vector2(9,y)*s,c+Vector2(14,y-2)*s,col,2,true)
        "G":
            draw_arc(c,7*s,deg_to_rad(45),deg_to_rad(315),24,col,2.5,true)
            draw_line(c+Vector2(0,-12)*s,c+Vector2(0,-1)*s,col,2.5,true)
        "S":
            for i in range(8):
                var a:=TAU*i/8.0
                draw_line(c+Vector2.from_angle(a)*9*s,c+Vector2.from_angle(a)*13*s,col,3,true)
            draw_arc(c,9*s,0,TAU,32,col,2,true)
            draw_arc(c,4*s,0,TAU,18,col,2,true)
        "E":
            path([[-4,-11],[-11,-11],[-11,11],[-4,11]],c,s,col)
            path([[-5,0],[12,0],[5,-6],[12,0],[5,6]],c,s,col)
        "F":
            path([[-11,8],[-11,-3],[-6,-10],[7,-10],[11,-3],[11,8]],c,s,col,true)
            path([[-11,-2],[11,-2]],c,s,col)
            draw_arc(c+Vector2(-6,4)*s,1.6*s,0,TAU,12,col,2,true)
            draw_arc(c+Vector2(6,4)*s,1.6*s,0,TAU,12,col,2,true)
        "Q":
            for x in [-7,7]:
                draw_line(c+Vector2(x,-9)*s,c+Vector2(x,9)*s,col,2.4,true)
            draw_line(c+Vector2(-7,0)*s,c+Vector2(7,0)*s,col,2.4,true)
            for p in [Vector2(-7,-9),Vector2(-7,9),Vector2(7,-9),Vector2(7,9)]:
                draw_circle(c+p*s,3*s,col)
        "R":
            draw_arc(c,10*s,-0.2,TAU-0.95,28,col,2.2,true)
            path([[9,-10],[10,-1],[2,-4]],c,s,col)
        "LEFT","RIGHT":
            var d:=1.0 if kind=="RIGHT" else -1.0
            path([[-9*d,0],[3*d,0],[3*d,-6],[11*d,0],[3*d,6],[3*d,0]],c,s,col)
        "HAZARD":
            path([[0,-12],[12,10],[-12,10]],c,s,col,true)
            draw_line(c+Vector2(0,-5)*s,c+Vector2(0,3)*s,col,2,true)
            draw_circle(c+Vector2(0,6)*s,1.25*s,col)
        "HORN":
            path([[-11,-4],[-4,-4],[4,-10],[4,10],[-4,4],[-11,4]],c,s,col,true)
            draw_arc(c,10*s,-0.72,0.72,14,col,2,true)
        "CLOSE":
            path([[-7,-7],[7,7]],c,s,col)
            path([[-7,7],[7,-7]],c,s,col)

func icon_button(r: Rect2,key: String,label: String,active: bool=false) -> void:
    plate(r,11,active)
    var c:=r.get_center()-Vector2(0,5)
    ico(key,c,0.86,tint(TEAL if active else WHITE))
    txt(label,Vector2(r.get_center().x,r.end.y-5),9,TEAL if active else WHITE)

func draw_minimap() -> void:
    var r:=Rect2(15,15,144,105)
    plate(r,13,false,true)
    var p: Vector3=world.vehicle.global_position if world.seated else world.player.global_position
    var c:=r.get_center()+Vector2(0,3)
    var limit:=r.grow(-10)
    # North-up nearby road/river from actual procedural terrain functions.
    for kind in ["river","road"]:
        var last:=Vector2.ZERO
        var have:=false
        for i in range(31):
            var z: float=p.z-75+float(i)*5
            var x: float=world.river_x(z) if kind=="river" else world.road_x(z)
            var q:=c+Vector2(x-p.x,z-p.z)*0.54
            if have and limit.has_point(q) and limit.has_point(last):
                draw_line(last,q,tint(Color("#59b4d0") if kind=="river" else Color("#c5c1a5"),0.85),4 if kind=="river" else 2.8,true)
            last=q
            have=true
    var heading: float=world.vehicle.heading if world.seated else world.walk_yaw
    var f:=Vector2(-sin(heading),-cos(heading))
    var side:=Vector2(-f.y,f.x)
    draw_colored_polygon(PackedVector2Array([c+f*11,c-f*6+side*5,c-f*3,c-f*6-side*5]),tint(TEAL))
    txt("N",r.position+Vector2(17,17),12,WHITE)
    txt("LOCAL",r.position+Vector2(93,16),10,SOFT)
    draw_line(r.position+Vector2(11,88),r.position+Vector2(38,88),tint(WHITE,0.8),2)
    txt("50m",r.position+Vector2(13,100),9,SOFT,false)

func draw_status() -> void:
    var v:=logical_size()
    var r:=Rect2(Vector2(v.x*0.5-126,15),Vector2(252,42))
    plate(r,12,false,true)
    var label: String="TRAIL PRO  ·  "+("4L" if world.vehicle.low_range else "4H") if world.seated else "ON FOOT  ·  %.1f m"%world.player.global_position.distance_to(world.vehicle.global_position)
    txt(label,r.get_center()-Vector2(0,3),15,WHITE)
    var minutes:=int(world.world_hour*60.0)%1440
    var weather: String=world.WEATHER_NAMES[world.weather_mode]
    txt("%02d:%02d   /   %s   /   %s"%[minutes/60,minutes%60,weather,world.GRAPHICS_NAMES[world.graphics_profile]],r.get_center()+Vector2(0,12),10,SOFT)
    if world.message_time>0.0 and world.message!="":
        var p:=Vector2(v.x*0.5,78)
        txt(world.message,p,13,AMBER)
    elif world.seated and not world.vehicle.model.panels_closed():
        txt("PARK  ·  Close panels to drive",Vector2(v.x*0.5,78),13,AMBER)

func draw_steering() -> void:
    var c:=_joy_center()
    var col:=tint(WHITE,0.83)
    if world.seated and steering_mode==1:
        for side in [-1,1]:
            var r:=_arrow_rect(side)
            var held: bool=owners.values().has("left" if side<0 else "right")
            plate(r,16,held)
            ico("LEFT" if side<0 else "RIGHT",r.get_center(),1.7,tint(TEAL if held else WHITE))
        txt("STEER",c+Vector2(0,51),10,SOFT)
    elif world.seated and steering_mode==2:
        draw_circle(c,RADIUS,tint(DARK,0.29))
        draw_arc(c,RADIUS,0,TAU,64,col,5,true)
        draw_arc(c,RADIUS-10,0,TAU,64,tint(WHITE,0.27),1.5,true)
        var turn: float=joy.x*1.35
        for a in [-PI*0.5,PI*0.17,PI*0.83]:
            var d:=Vector2.from_angle(a+turn)
            draw_line(c+d*14,c+d*(RADIUS-7),col,6,true)
        draw_circle(c,19,tint(DARK,0.72))
        draw_arc(c,19,0,TAU,30,col,2,true)
        draw_line(c+Vector2.from_angle(-PI/2+turn)*51,c+Vector2.from_angle(-PI/2+turn)*62,tint(TEAL),5,true)
        txt("WHEEL",c+Vector2(0,RADIUS+18),10,SOFT)
    else:
        draw_circle(c,RADIUS,tint(DARK,0.33))
        draw_arc(c,RADIUS,0,TAU,64,col,2.2,true)
        draw_arc(c,RADIUS-10,0,TAU,64,tint(WHITE,0.22),1,true)
        for a in [-PI*0.5,0,PI*0.5,PI]:
            var d:=Vector2.from_angle(a)
            draw_line(c+d*(RADIUS-11),c+d*(RADIUS-4),col,2,true)
        var thumb: Vector2=c+joy*43
        draw_circle(thumb,23,tint(TEAL if joy.length()>0.05 else WHITE,0.37))
        draw_arc(thumb,23,0,TAU,32,tint(TEAL if joy.length()>0.05 else WHITE),2,true)
        txt("MOVE" if not world.seated else "STEER",c+Vector2(0,RADIUS+18),10,SOFT)

func draw_pedal(key: String,held: bool) -> void:
    var r:=_pedal_rect(key)
    plate(r,15,held)
    var c:=r.get_center()
    var col:=tint(TEAL if held else WHITE,0.94)
    if key=="REV":
        ico("LEFT",c-Vector2(0,7),0.94,col)
        txt("REV",c+Vector2(0,18),11,TEAL if held else WHITE)
    else:
        var count:=4 if key=="GAS" else 3
        for i in range(count):
            var y: float=r.position.y+18+i*((r.size.y-49)/float(count))
            draw_line(Vector2(r.position.x+14,y),Vector2(r.end.x-14,y),tint(TEAL if held else WHITE,0.42),2.5,true)
        txt(key,Vector2(c.x,r.end.y-12),12,TEAL if held else WHITE)

func gauge_center() -> Vector2:
    var v:=logical_size()
    return Vector2(v.x*0.5-165,v.y-94)*scale_factor()

func draw_gauge() -> void:
    # Off-center instrument cluster keeps the vehicle silhouette and cabin gauges visible.
    var c:=gauge_center()/scale_factor()
    const R:=72.0
    var speed: float=world.vehicle.speed_kph()
    var rpm: float=world.vehicle.powertrain.rpm if world.vehicle.engine_running else 0.0
    var gear: String=world.vehicle.powertrain.gear_label() if world.vehicle.engine_running else "P"
    draw_circle(c,77,tint(DARK,0.48))
    var start:=deg_to_rad(140.0)
    var end:=deg_to_rad(400.0)
    draw_arc(c,R,start,end,72,tint(WHITE,0.63),2.4,true)
    draw_arc(c,R-6,start,lerpf(start,end,clampf(rpm/5000.0,0,1)),60,tint(TEAL),4,true)
    draw_arc(c,R,lerpf(start,end,0.84),end,18,tint(AMBER),4,true)
    for i in range(21):
        var theta:=lerpf(start,end,float(i)/20.0)
        var d:=Vector2.from_angle(theta)
        draw_line(c+d*(R-(9 if i%4==0 else 5)),c+d*(R-1),tint(WHITE,0.8),1.5,true)
        if i%4==0: txt(str(i/4),c+d*(R-16)+Vector2(0,3),9,SOFT)
    var a:=lerpf(start,end,clampf(rpm/5000.0,0,1))
    draw_line(c+Vector2.from_angle(a)*(R-21),c+Vector2.from_angle(a)*(R-8),tint(TEAL),2.8,true)
    txt(gear,c+Vector2(0,-26),20,TEAL)
    txt("%d"%roundi(speed),c+Vector2(0,14),34,WHITE)
    txt("km/h",c+Vector2(0,30),11,SOFT)
    txt("%d rpm"%roundi(rpm),c+Vector2(0,51),11,WHITE)
    var surface: String=world.vehicle.surface.get("label","Terrain")
    txt(surface,c+Vector2(0,82),10,SOFT)

func draw_modal() -> void:
    var v:=logical_size()
    draw_rect(Rect2(Vector2.ZERO,v),Color(0.015,0.033,0.037,0.55))
    var r:=_modal_rect()
    var panel:=StyleBoxFlat.new()
    panel.bg_color=Color(0.044,0.091,0.11,0.97)
    panel.set_corner_radius_all(19)
    panel.set_border_width_all(1)
    panel.border_color=Color(0.66,0.84,0.79,0.67)
    draw_style_box(panel,r)
    txt("HUD SETTINGS" if menu=="settings" else ("VEHICLE CONTROLS" if menu=="vehicle" else "RESET VEHICLE"),r.position+Vector2(23,31),19,WHITE,false)
    ico("CLOSE",_close_rect().get_center(),1.15,WHITE)
    if menu=="settings":
        var labels: Array=["Steering","HUD opacity","Graphics quality","Local map"]
        for row in range(4):
            txt(labels[row],r.position+Vector2(22,60+row*62),12,SOFT,false)
            var names: Array=MODES if row==0 else (["LIGHT","MEDIUM","SOLID"] if row==1 else (["LOW","BALANCED","HIGH"] if row==2 else ["OFF","ON"]))
            var selected: int=steering_mode if row==0 else ((0 if hud_opacity<0.6 else (2 if hud_opacity>0.9 else 1)) if row==1 else (world.graphics_profile if row==2 else int(show_map)))
            for i in range(names.size()):
                var b:=_option_rect(row,i,names.size())
                plate(b,8,i==selected,true)
                txt(names[i],b.get_center()+Vector2(0,4),12,TEAL if selected==i else WHITE)
    elif menu=="vehicle":
        txt("Park before operating body panels.",r.position+Vector2(23,53),12,SOFT,false)
        for i in range(PANELS.size()):
            var b:=_panel_rect(i)
            var opened: bool=world.vehicle.model.panel_open(PANELS[i])
            plate(b,10,opened,true)
            txt(PANEL_LABELS[i],b.get_center()-Vector2(0,4),14,WHITE)
            txt("OPEN" if opened else "CLOSED",b.get_center()+Vector2(0,16),10,TEAL if opened else SOFT)
    else:
        txt("Return to the valley spawn point?",r.get_center()-Vector2(0,66),15,SOFT)
        for i in range(2):
            var b:=_option_rect(1,i,2)
            plate(b,10,i==1,true)
            txt("CANCEL" if i==0 else "RESET",b.get_center()+Vector2(0,4),13,WHITE)

func _draw() -> void:
    if not is_instance_valid(world) or not is_instance_valid(world.vehicle): return
    draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE*scale_factor())
    if show_map: draw_minimap()
    draw_status()
    for i in range(ACTIONS.size()):
        var key:=ACTIONS[i]
        if not world.seated and key not in ["C","S","E","F","R"]: continue
        var label: String={"C":"VIEW","H":"LIGHT","G":"STOP" if world.vehicle.engine_running else "START","S":"SETUP","E":"EXIT" if world.seated else "ENTER","F":"BODY","Q":"4L" if world.vehicle.low_range else "4H","R":"RESET"}[key]
        var enabled: bool=(key=="H" and world.vehicle.lights_on) or (key=="G" and world.vehicle.engine_running) or (key=="Q" and world.vehicle.low_range)
        icon_button(_action_rect(i),key,label,enabled)
    draw_steering()
    if world.seated:
        draw_gauge()
        for i in range(SIGNALS.size()):
            var key:=SIGNALS[i]
            var mode: int=world.vehicle.signal_mode
            var on: bool=(key=="LEFT" and mode in [-1,2]) or (key=="RIGHT" and mode in [1,2]) or (key=="HAZARD" and mode==2)
            var lit: bool=on and world.vehicle.signal_lit
            var r:=_signal_rect(i)
            plate(r,10,lit)
            ico(key,r.get_center(),0.9,tint(AMBER if lit else WHITE))
        draw_pedal("REV",reverse)
        draw_pedal("BRAKE",brake)
        draw_pedal("GAS",gas)
    if menu!="": draw_modal()
