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
var strong_overlay:=false
const Layout=preload("res://hud_layout.gd")
const PhoneMap=preload("res://phone_map.gd")
const PhoneEconomyUI=preload("res://phone_economy_ui.gd")
var phone_apps=PhoneEconomyUI.new()
var layout=Layout.new()
var phone_map=PhoneMap.new()
var settings_path: String=""
var selected: String="GAS"
var layout_snapshot: Dictionary={}
var editor_pointer: int=-999
var drag_offset:=Vector2.ZERO
var editor_message: String=""
var phone_page: String="home"
var phone_pointer: int=-999
var phone_drag_total:=0.0
var phone_start:=Vector2.ZERO
const PREFS_PATH: String="user://reborn-mobile-2.6.cfg"
const RADIUS:=62.0
const ACTIONS: Array[String]=["C","H","G","S","E","F","Q","R","P"]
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
    phone_apps.setup(self,world)
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    resized.connect(queue_redraw)
    if DisplayServer.get_name()!="headless" and not "--capture" in OS.get_cmdline_user_args():
        settings_path=PREFS_PATH
        load_preferences()

func scale_factor() -> float:
    return maxf(0.1,minf(size.x/960.0,size.y/540.0))

func logical_size() -> Vector2:
    return size/scale_factor()

func scaled_rect(r: Rect2) -> Rect2:
    return Rect2(r.position*scale_factor(),r.size*scale_factor())

func _base_joy_center() -> Vector2:
    return Vector2(113,logical_size().y-101)

func _joy_center() -> Vector2:
    return element_rect("STEER").get_center()

func _joy_radius() -> float:
    return RADIUS*layout.element_scale("STEER")

func joystick_center() -> Vector2:
    return _joy_center()*scale_factor()

func _base_arrow_rect(side: int) -> Rect2:
    return Rect2(_base_joy_center()+Vector2(-76 if side<0 else 5,-34),Vector2(71,68))

func _arrow_rect(side: int) -> Rect2:
    var base:=_base_arrow_rect(side)
    var factor:=layout.element_scale("STEER")
    return Rect2(_joy_center()+(base.position-_base_joy_center())*factor,base.size*factor)

func arrow_rect(side: int) -> Rect2:
    return scaled_rect(_arrow_rect(side))

func _base_pedal_rect(key: String) -> Rect2:
    var v:=logical_size()
    match key:
        "GAS": return Rect2(v-Vector2(88,151),Vector2(66,131))
        "BRAKE": return Rect2(v-Vector2(177,106),Vector2(76,86))
        _: return Rect2(v-Vector2(251,78),Vector2(59,58))

func _pedal_rect(key: String) -> Rect2:
    return element_rect(key)

func pedal_rect(key: String) -> Rect2:
    return scaled_rect(_pedal_rect(key))

func _base_action_rect(i: int) -> Rect2:
    if ACTIONS[i]=="P": return Rect2(15,130,50,46)
    var v:=logical_size()
    return Rect2(Vector2(v.x-224+(i%4)*52,15+floori(float(i)/4.0)*53),Vector2(46,46))

func _action_rect(i: int) -> Rect2:
    return element_rect(ACTIONS[i])

func action_rect(i: int) -> Rect2:
    return scaled_rect(_action_rect(i))

func _base_signal_rect(i: int) -> Rect2:
    var v:=logical_size()
    return Rect2(Vector2(v.x*0.5+43+i*42,v.y-63),Vector2(38,43))

func _signal_rect(i: int) -> Rect2:
    return element_rect(SIGNALS[i])

func signal_rect(i: int) -> Rect2:
    return scaled_rect(_signal_rect(i))

func element_keys() -> Array[String]:
    var keys: Array[String]=["MAP","STEER","GAUGE","GAS","BRAKE","REV"]
    keys.append_array(ACTIONS)
    keys.append_array(SIGNALS)
    return keys

func base_rect(key: String) -> Rect2:
    if key=="MAP": return Rect2(15,15,144,105)
    if key=="STEER": return Rect2(_base_joy_center()-Vector2(80,84),Vector2(160,168))
    if key=="GAUGE": return Rect2(_base_gauge_center()-Vector2(79,84),Vector2(158,168))
    if key in ["GAS","BRAKE","REV"]: return _base_pedal_rect(key)
    if ACTIONS.has(key): return _base_action_rect(ACTIONS.find(key))
    return _base_signal_rect(SIGNALS.find(key))

func element_rect(key: String) -> Rect2:
    return layout.element_rect(key,base_rect(key),logical_size())

func element_screen_rect(key: String) -> Rect2:
    return scaled_rect(element_rect(key))

func transform_element(key: String) -> void:
    var factor: float=layout.element_scale(key)
    var offset: Vector2=element_rect(key).get_center()-base_rect(key).get_center()*factor
    draw_set_transform(offset*scale_factor(),0,Vector2.ONE*factor*scale_factor())

func reset_transform() -> void:
    draw_set_transform(Vector2.ZERO,0,Vector2.ONE*scale_factor())

func preference_save() -> bool:
    if settings_path=="": return false
    var cf:=ConfigFile.new()
    cf.set_value("hud","steering",steering_mode)
    cf.set_value("hud","opacity",hud_opacity)
    cf.set_value("hud","map",show_map)
    cf.set_value("hud","graphics",world.graphics_profile)
    cf.set_value("layout","elements",layout.items)
    return cf.save(settings_path)==OK

func load_preferences() -> bool:
    if settings_path=="": return false
    var cf:=ConfigFile.new()
    if cf.load(settings_path)!=OK: return false
    var mode: Variant=cf.get_value("hud","steering",0)
    var opacity: Variant=cf.get_value("hud","opacity",0.78)
    var map_value: Variant=cf.get_value("hud","map",true)
    var graphics: Variant=cf.get_value("hud","graphics",world.graphics_profile)
    if mode is int: steering_mode=clampi(mode,0,2)
    if (opacity is float or opacity is int) and is_finite(float(opacity)): hud_opacity=clampf(float(opacity),0.48,1.0)
    if map_value is bool: show_map=map_value
    if graphics is int: world.set_graphics_profile(clampi(graphics,0,2))
    layout.restore(cf.get_value("layout","elements",{}),element_keys())
    if size.x>=960*scale_factor() and size.y>=540*scale_factor() and not layout_valid(): layout.items.clear()
    style_cache.clear()
    release_all()
    return true

func layout_valid() -> bool:
    var keys:=element_keys()
    for i in range(keys.size()):
        var r:=element_rect(keys[i])
        if r.grow(3).intersects(editor_bar()): return false
        for j in range(i+1,keys.size()):
            if r.grow(3).intersects(element_rect(keys[j])): return false
    return true

func editor_bar() -> Rect2:
    return Rect2(Vector2(logical_size().x*0.5-222,8),Vector2(444,84))

func editor_button(key: String) -> Rect2:
    var bar:=editor_bar()
    var keys: Array[String]=["-","+","RESET","CANCEL","SAVE"]
    var i:=keys.find(key)
    var widths: Array[float]=[42,42,88,100,110]
    var x:=bar.position.x+10.0
    for j in range(i): x+=widths[j]+6
    return Rect2(Vector2(x,bar.position.y+42),Vector2(widths[i],33))

func settings_edit_rect() -> Rect2:
    var r:=_modal_rect()
    return Rect2(r.position+Vector2(22,310),Vector2(r.size.x-44,34))

func open_editor() -> void:
    release_all()
    layout_snapshot=layout.items.duplicate(true)
    selected="GAS"
    editor_message="Drag any control to move it"
    menu="editor"
    queue_redraw()

func finish_editor(save: bool) -> void:
    if not save: layout.items=layout_snapshot.duplicate(true)
    layout_snapshot.clear()
    release_all()
    menu=""
    if save:
        var stored:=preference_save()
        world.notify("HUD layout saved" if stored else "HUD layout applied" if settings_path=="" else "HUD applied: save failed")
    queue_redraw()

func editor_place(key: String,center: Vector2,factor: float) -> bool:
    var old: Variant=layout.items.get(key,null)
    layout.items[key]=layout.candidate(key,base_rect(key),logical_size(),center,factor)
    var r:=element_rect(key)
    var valid:=not r.grow(3).intersects(editor_bar())
    for other in element_keys():
        if other!=key and r.grow(3).intersects(element_rect(other)):
            valid=false
            break
    if not valid:
        if old==null: layout.items.erase(key)
        else: layout.items[key]=old
        editor_message="Keep controls clear of each other"
        return false
    editor_message="Drag to move  /  +/- to resize"
    return true

func editor_press(index: int,p: Vector2) -> void:
    for key in ["-","+","RESET","CANCEL","SAVE"]:
        if editor_button(key).has_point(p):
            match key:
                "-","+": editor_place(selected,element_rect(selected).get_center(),layout.element_scale(selected)+(0.1 if key=="+" else -0.1))
                "RESET": layout.items.clear()
                "CANCEL": finish_editor(false)
                "SAVE": finish_editor(true)
            return
    if editor_pointer!=-999: return
    for key in element_keys():
        var r:=element_rect(key)
        if r.has_point(p):
            selected=key
            editor_pointer=index
            drag_offset=r.get_center()-p
            owners[index]="edit"
            return

func _modal_rect() -> Rect2:
    var v:=logical_size()
    return Rect2(v*0.5-Vector2(204,177),Vector2(408,354))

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
    editor_pointer=-999
    phone_pointer=-999
    queue_redraw()

func set_steering_mode(mode: int) -> void:
    steering_mode=clampi(mode,0,2)
    release_all()
    preference_save()

func show_menu(which: String) -> void:
    release_all()
    menu=which
    queue_redraw()

func close_menu() -> void:
    if menu=="editor": finish_editor(false)
    else: show_menu("")

func _handle_action(key: String) -> void:
    match key:
        "S": show_menu("settings")
        "P": open_phone()
        "F": show_menu("vehicle")
        "R": show_menu("reset")
        _: world.touch_action(key)

func _handle_modal(p: Vector2) -> void:
    if _close_rect().has_point(p):
        close_menu()
        return
    if menu=="settings":
        if settings_edit_rect().has_point(p):
            open_editor()
            return
        for i in range(3):
            if _option_rect(0,i).has_point(p):
                set_steering_mode(i)
                return
            if _option_rect(1,i).has_point(p):
                hud_opacity=[0.48,0.78,1.0][i]
                style_cache.clear()
                preference_save()
                return
            if _option_rect(2,i).has_point(p):
                world.set_graphics_profile(i)
                preference_save()
                return
        for i in range(2):
            if _option_rect(3,i,2).has_point(p):
                show_map=i==1
                preference_save()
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
        if key=="edit": editor_pointer=-999
        if key=="map_pan":
            if phone_drag_total<5.0 and phone_area().has_point(p):
                phone_map.set_waypoint(phone_map.to_world(p,phone_area()))
            phone_pointer=-999
        if key=="joy": joy=Vector2.ZERO
        if key=="GAS": gas=owners.values().has("GAS")
        if key=="REV": reverse=owners.values().has("REV")
        if key=="BRAKE": brake=owners.values().has("BRAKE")
        queue_redraw()
        return true
    if owners.has(index): return true
    if menu=="editor":
        editor_press(index,p)
        queue_redraw()
        return true
    if menu=="phone":
        phone_press(index,p)
        queue_redraw()
        return true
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
    elif p.distance_to(_joy_center())<=_joy_radius()+15*layout.element_scale("STEER") and not owners.values().has("joy"):
        owners[index]="joy"
        if world.seated and steering_mode==2:
            wheel_last_angle=(p-_joy_center()).angle()
            joy=Vector2.ZERO
        else:
            joy=((p-_joy_center())/_joy_radius()).limit_length()
        queue_redraw()
        return true
    for i in range(ACTIONS.size()):
        if _action_rect(i).has_point(p):
            if world.seated or ACTIONS[i] in ["C","S","E","F","R","P"]:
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
    if show_map and element_rect("MAP").has_point(p):
        open_phone("map")
        return true
    owners[index]="look"
    queue_redraw()
    return true

func route_drag(index: int,p: Vector2,relative: Vector2) -> bool:
    if not owners.has(index): return false
    p/=scale_factor()
    if owners[index]=="edit" and menu=="editor":
        editor_place(selected,p+drag_offset,layout.element_scale(selected))
    elif owners[index]=="map_pan" and menu=="phone":
        var delta: Vector2=p-phone_start
        phone_drag_total+=delta.length()
        phone_map.pan(delta,phone_area())
        phone_start=p
    elif owners[index]=="joy":
        if world.seated and steering_mode==2:
            var d:=p-_joy_center()
            if d.length()>15*layout.element_scale("STEER"):
                var angle:=d.angle()
                joy.x=clampf(joy.x+angle_difference(wheel_last_angle,angle)/1.25,-1.0,1.0)
                wheel_last_angle=angle
        else:
            joy=((p-_joy_center())/_joy_radius()).limit_length()
    elif owners[index]=="look":
        world.touch_look(relative/scale_factor())
    queue_redraw()
    return true

func _input(event: InputEvent) -> void:
    if not visible or not is_instance_valid(world) or (is_instance_valid(world.account_ui) and world.account_ui.visible): return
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
    if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_APPLICATION_PAUSED:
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
    return Color(c.r,c.g,c.b,c.a*a*(1.0 if strong_overlay else hud_opacity))

func plate(r: Rect2,radius: int=11,active: bool=false,heavy: bool=false) -> void:
    var key:=str(radius)+":"+str(active)+":"+str(heavy)+":"+str(strong_overlay)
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
        "P":
            path([[-7,-12],[7,-12],[7,12],[-7,12]],c,s,col,true)
            draw_line(c+Vector2(-3,-8)*s,c+Vector2(3,-8)*s,col,1.8,true)
            draw_circle(c+Vector2(0,8)*s,1.3*s,col)
        "CLOSE":
            path([[-7,-7],[7,7]],c,s,col)
            path([[-7,7],[7,-7]],c,s,col)

func icon_button(r: Rect2,key: String,label: String,active: bool=false) -> void:
    plate(r,11,active)
    var c:=r.get_center()-Vector2(0,5)
    ico(key,c,0.86,tint(TEAL if active else WHITE))
    txt(label,Vector2(r.get_center().x,r.end.y-5),9,TEAL if active else WHITE)

func draw_minimap() -> void:
    var r:=base_rect("MAP")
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
    if phone_map.has_waypoint:
        var direction: Vector2=phone_map.waypoint-Vector2(p.x,p.z)
        var target: Vector2=(c+direction*0.54).clamp(limit.position+Vector2.ONE*4,limit.end-Vector2.ONE*4)
        if c.distance_to(target)>1.0: draw_dashed_line(c,target,tint(AMBER,0.9),1.7,5.0,true)
        draw_circle(target,4.0,tint(AMBER))
    txt("N",r.position+Vector2(17,17),12,WHITE)
    txt("GPS" if phone_map.has_waypoint else "LOCAL",r.position+Vector2(93,16),10,SOFT)
    draw_line(r.position+Vector2(11,88),r.position+Vector2(38,88),tint(WHITE,0.8),2)
    txt("50m",r.position+Vector2(13,100),9,SOFT,false)

func draw_status() -> void:
    var v:=logical_size()
    var r:=Rect2(Vector2(v.x*0.5-126,15),Vector2(252,42))
    plate(r,12,false,true)
    var label: String=String(world.economy.FLEET[world.economy.active_model].name).to_upper()+"  ·  "+("FWD" if world.vehicle.drive_front_only else ("4L" if world.vehicle.low_range else "4H")) if world.seated else "ON FOOT  ·  %.1f m"%world.player.global_position.distance_to(world.vehicle.global_position)
    txt(label,r.get_center()-Vector2(0,3),15,WHITE)
    var minutes:=int(world.world_hour*60.0)%1440
    var weather: String=world.WEATHER_NAMES[world.weather_mode]
    txt("%02d:%02d   /   %s   /   %s"%[minutes/60,minutes%60,weather,world.GRAPHICS_NAMES[world.graphics_profile]],r.get_center()+Vector2(0,12),10,SOFT)
    if world.message_time>0.0 and world.message!="":
        var p:=Vector2(v.x*0.5,78)
        txt(world.message,p,13,AMBER)
    elif world.seated and not world.vehicle.model.panels_closed():
        txt("PARK  ·  Close panels to drive",Vector2(v.x*0.5,78),13,AMBER)
    if world.activities!=null and world.activities.kind!="":
        txt("%s   /   %.0f m"%[world.activities.objective(),player_location().distance_to(world.activities.target())],Vector2(v.x*0.5,100),13,TEAL)

func draw_steering() -> void:
    var c:=_base_joy_center()
    var col:=tint(WHITE,0.83)
    if world.seated and steering_mode==1:
        for side in [-1,1]:
            var r:=_base_arrow_rect(side)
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
    var r:=_base_pedal_rect(key)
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

func _base_gauge_center() -> Vector2:
    var v:=logical_size()
    return Vector2(v.x*0.5-165,v.y-94)

func gauge_center() -> Vector2:
    return element_rect("GAUGE").get_center()*scale_factor()

func draw_gauge() -> void:
    # Off-center instrument cluster keeps the vehicle silhouette and cabin gauges visible.
    var c:=_base_gauge_center()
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
    txt("%s  |  FUEL %.1f L"%[surface,world.economy.fuel_ml/1000.0],c+Vector2(0,82),10,AMBER if world.economy.fuel_ml<5000 else SOFT)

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
        var edit:=settings_edit_rect()
        plate(edit,9,true,true)
        txt("CUSTOMIZE HUD",edit.get_center()+Vector2(0,4),13,TEAL)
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
    var editing: bool=menu=="editor"
    reset_transform()
    if show_map or editing:
        transform_element("MAP")
        draw_minimap()
    reset_transform()
    if not editing: draw_status()
    for i in range(ACTIONS.size()):
        var key:=ACTIONS[i]
        if not world.seated and not editing and key not in ["C","S","E","F","R","P"]: continue
        var label: String={"C":"VIEW","H":"LIGHT","G":"STOP" if world.vehicle.engine_running else "START","S":"SETUP","E":"EXIT" if world.seated else "ENTER","F":"BODY","Q":"4L" if world.vehicle.low_range else "4H","R":"RESET","P":"PHONE"}[key]
        var enabled: bool=(key=="H" and world.vehicle.lights_on) or (key=="G" and world.vehicle.engine_running) or (key=="Q" and world.vehicle.low_range)
        transform_element(key)
        icon_button(_base_action_rect(i),key,label,enabled)
    transform_element("STEER")
    draw_steering()
    if world.seated or editing:
        transform_element("GAUGE")
        draw_gauge()
        for i in range(SIGNALS.size()):
            var key:=SIGNALS[i]
            var mode: int=world.vehicle.signal_mode
            var on: bool=(key=="LEFT" and mode in [-1,2]) or (key=="RIGHT" and mode in [1,2]) or (key=="HAZARD" and mode==2)
            var lit: bool=on and world.vehicle.signal_lit
            var r:=_base_signal_rect(i)
            transform_element(key)
            plate(r,10,lit)
            ico(key,r.get_center(),0.9,tint(AMBER if lit else WHITE))
        for key in ["REV","BRAKE","GAS"]:
            transform_element(key)
            draw_pedal(key,{"REV":reverse,"BRAKE":brake,"GAS":gas}[key])
    reset_transform()
    if menu=="editor": draw_editor()
    elif menu=="phone": draw_phone()
    elif menu!="": draw_modal()

func draw_editor() -> void:
    strong_overlay=true
    for key in element_keys():
        var r:=element_rect(key)
        var active:=key==selected
        draw_rect(r.grow(3),Color(0.10,0.22,0.20,0.22),true)
        draw_rect(r.grow(3),TEAL if active else Color(0.76,0.89,0.85,0.56),false,2.5 if active else 1.0)
        if active:
            for corner in [r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]:
                draw_rect(Rect2(corner-Vector2.ONE*4,Vector2.ONE*8),TEAL)
    var bar:=editor_bar()
    var panel:=StyleBoxFlat.new()
    panel.bg_color=Color("#101f24")
    panel.border_color=TEAL
    panel.set_corner_radius_all(12)
    panel.set_border_width_all(1)
    draw_style_box(panel,bar)
    txt("HUD EDITOR   /   "+selected+"  %d%%"%roundi(layout.element_scale(selected)*100),bar.position+Vector2(13,17),14,TEAL,false)
    txt(editor_message,bar.position+Vector2(13,33),11,SOFT,false)
    for key in ["-","+","RESET","CANCEL","SAVE"]:
        var b:=editor_button(key)
        plate(b,8,key=="SAVE",true)
        txt(key,b.get_center()+Vector2(0,4),12,TEAL if key=="SAVE" else WHITE)
    strong_overlay=false

func phone_panel() -> Rect2:
    return Rect2(logical_size()*0.5-Vector2(360,227),Vector2(720,454))

func phone_area() -> Rect2:
    var r:=phone_panel()
    return Rect2(r.position+Vector2(139,57),Vector2(218,359))

const PHONE_TABS: Array[String]=["HOME","MAP","VEHICLE","BANK","MARKET","WORK","PROFILE","CAMP"]

func phone_button(key: String) -> Rect2:
    var r:=phone_panel()
    if key in PHONE_TABS:
        return Rect2(r.position+Vector2(14,61+PHONE_TABS.find(key)*42),Vector2(112,37))
    match key:
        "CLOSE": return Rect2(r.position+Vector2(14,406),Vector2(112,35))
        "ZOOM-": return Rect2(r.position+Vector2(376,191),Vector2(72,40))
        "ZOOM+": return Rect2(r.position+Vector2(456,191),Vector2(72,40))
        "CENTER": return Rect2(r.position+Vector2(536,191),Vector2(163,40))
        "CLEAR": return Rect2(r.position+Vector2(376,242),Vector2(323,40))
        "BODY": return Rect2(r.position+Vector2(139,344),Vector2(260,42))
        "SETTINGS": return Rect2(r.position+Vector2(417,344),Vector2(282,42))
    return phone_apps.btn(key)

func player_location() -> Vector2:
    var p: Vector3=world.vehicle.global_position if world.seated else world.player.global_position
    return Vector2(p.x,p.z)

func waypoint_distance() -> float:
    return player_location().distance_to(phone_map.waypoint) if phone_map.has_waypoint else -1.0

func open_phone(page: String="home") -> void:
    release_all()
    if phone_map.texture==null: phone_map.build(world)
    phone_page=page
    menu="phone"
    queue_redraw()

func phone_press(index: int,p: Vector2) -> void:
    if phone_button("CLOSE").has_point(p):
        close_menu()
        return
    for key in PHONE_TABS:
        if phone_button(key).has_point(p):
            phone_page=key.to_lower()
            return
    if phone_page=="vehicle":
        if phone_button("BODY").has_point(p): show_menu("vehicle")
        elif phone_button("SETTINGS").has_point(p): show_menu("settings")
        return
    if phone_page!="map":
        phone_apps.press(phone_page,p)
        return
    if phone_button("ZOOM-").has_point(p): phone_map.zoom_by(0.8)
    elif phone_button("ZOOM+").has_point(p): phone_map.zoom_by(1.25)
    elif phone_button("CENTER").has_point(p): phone_map.recenter(player_location())
    elif phone_button("CLEAR").has_point(p): phone_map.has_waypoint=false
    elif phone_area().has_point(p) and phone_pointer==-999:
        owners[index]="map_pan"
        phone_pointer=index
        phone_start=p
        phone_drag_total=0.0

func phone_chip(key: String,label: String,active: bool=false) -> void:
    var b:=phone_button(key)
    plate(b,9,active,true)
    txt(label,b.get_center()+Vector2(0,4),13,TEAL if active else WHITE)

func draw_phone() -> void:
    strong_overlay=true
    draw_rect(Rect2(Vector2.ZERO,logical_size()),Color(0.018,0.032,0.041,0.63))
    var r:=phone_panel()
    var panel:=StyleBoxFlat.new()
    panel.bg_color=Color("#101f24")
    panel.set_corner_radius_all(24)
    panel.set_border_width_all(2)
    panel.border_color=Color("#47615f")
    draw_style_box(panel,r)
    txt("NOMAD",r.position+Vector2(19,31),22,TEAL,false)
    txt("FIELD OS",r.position+Vector2(138,30),14,WHITE,false)
    var minutes:=int(world.world_hour*60.0)%1440
    txt("OFFLINE   /   %02d:%02d"%[minutes/60,minutes%60],r.end-Vector2(108,426),11,SOFT)
    draw_line(r.position+Vector2(14,48),r.position+Vector2(706,48),Color("#32474b"),1)
    var nav_titles: Array[String]=["HOME","MAPS","VEHICLE","BANK","GARAGE","CONTRACTS","PROFILE","CAMP"]
    for i in range(PHONE_TABS.size()):
        phone_chip(PHONE_TABS[i],nav_titles[i],phone_page==PHONE_TABS[i].to_lower())
    phone_chip("CLOSE","CLOSE")
    if phone_page=="map":
        var map:=phone_area()
        if phone_map.texture!=null:
            draw_texture_rect_region(phone_map.texture,map,phone_map.source_rect(),Color.WHITE)
        draw_rect(map,Color("#70847e"),false,1.5)
        for i in range(2):
            var poi: Vector2=world.camp.home if i==0 else world.camp.sum_center
            var dot:=phone_map.to_screen(poi,map)
            if map.grow(-9).has_point(dot):
                draw_circle(dot,6,Color("#101f24"))
                draw_circle(dot,4,TEAL if i==0 else AMBER)
        var my:=phone_map.to_screen(player_location(),map)
        if map.grow(-8).has_point(my):
            var heading: float=world.vehicle.heading if world.seated else world.walk_yaw
            var f:=Vector2(-sin(heading),-cos(heading))
            var side:=Vector2(-f.y,f.x)
            draw_circle(my,11,Color("#101f24"))
            draw_colored_polygon(PackedVector2Array([my+f*9,my-f*6+side*6,my-f*3,my-f*6-side*6]),TEAL)
        var route:=phone_map.road_route(world,player_location())
        if phone_map.has_waypoint:
            for i in range(1,route.size()):
                var a:=phone_map.to_screen(route[i-1],map)
                var b:=phone_map.to_screen(route[i],map)
                var clipped:=clip_line(a,b,map.grow(-2))
                if clipped.size()==2 and clipped[0].distance_to(clipped[1])>0.4:
                    if i==1 or i==route.size()-1: draw_dashed_line(clipped[0],clipped[1],AMBER,1.7,4.0,true)
                    else: draw_line(clipped[0],clipped[1],AMBER,2.1,true)
            var target:=phone_map.to_screen(phone_map.waypoint,map)
            if map.grow(-7).has_point(target):
                draw_circle(target,8,Color("#101f24"))
                draw_arc(target,6,0,TAU,24,AMBER,2.2,true)
                draw_circle(target,2,AMBER)
        draw_rect(Rect2(map.position+Vector2(5,5),Vector2(25,24)),Color("#152729"))
        txt("N",map.position+Vector2(17,22),13,WHITE)
        var info:=r.position+Vector2(376,75)
        txt("VALLEY NAVIGATION",info,18,WHITE,false)
        txt("Your location",info+Vector2(0,28),12,SOFT,false)
        txt("E %.0f m  /  N %.0f m"%[player_location().x,-player_location().y],info+Vector2(0,48),15,TEAL,false)
        if phone_map.has_waypoint:
            txt("ROAD EST.   %.0f m"%phone_map.route_length(route),info+Vector2(0,78),19,AMBER,false)
            txt("Direct %.0f m  /  E %.0f  N %.0f"%[waypoint_distance(),phone_map.waypoint.x,-phone_map.waypoint.y],info+Vector2(0,98),12,SOFT,false)
        else:
            txt("No waypoint selected",info+Vector2(0,78),16,WHITE,false)
            txt("Tap the map to mark a destination.",info+Vector2(0,98),12,SOFT,false)
        phone_chip("ZOOM-","–")
        phone_chip("ZOOM+","+")
        phone_chip("CENTER","MY LOCATION")
        phone_chip("CLEAR","CLEAR WAYPOINT",phone_map.has_waypoint)
        txt("%.2fx  /  Drag to pan"%phone_map.zoom,info+Vector2(0,234),12,SOFT,false)
        for i in range(3):
            var colors: Array[Color]=[Color("#d8c69b"),Color("#429ab9"),Color("#a09672")]
            var words: Array[String]=["Dirt road","River","Higher ground"]
            draw_rect(Rect2(info+Vector2(0,251+24*i),Vector2(21,8)),colors[i])
            txt(words[i],info+Vector2(30,260+24*i),12,SOFT,false)
        txt("Teal: camp  /  Amber: sum center",r.position+Vector2(376,421),11,SOFT,false)
    elif phone_page=="vehicle":
        var car: RigidBody3D=world.vehicle
        txt(String(world.economy.FLEET[world.economy.active_model].name).to_upper(),r.position+Vector2(139,82),23,TEAL,false)
        txt("LIVE VEHICLE DATA  /  FUEL %.2f L of 60 L"%(world.economy.fuel_ml/1000.0),r.position+Vector2(139,104),12,SOFT,false)
        var values: Array[String]=["%d km/h"%roundi(car.speed_kph()),"%d rpm"%roundi(car.powertrain.rpm if car.engine_running else 0.0),"RUNNING" if car.engine_running else "OFF","FWD" if car.drive_front_only else ("4L" if car.low_range else "4H"),"ON" if car.lights_on else "OFF","CLOSED" if car.model.panels_closed() else "OPEN"]
        var titles: Array[String]=["Speed","Engine speed","Ignition","Drive range","Headlights","Body panels"]
        for i in range(6):
            var b:=Rect2(r.position+Vector2(139+(i%2)*278,120+floori(float(i)/2.0)*68),Vector2(260 if i%2==0 else 282,59))
            plate(b,9,false,true)
            txt(titles[i],b.position+Vector2(12,19),12,SOFT,false)
            txt(values[i],b.position+Vector2(12,44),19,WHITE,false)
        phone_chip("BODY","BODY CONTROLS")
        phone_chip("SETTINGS","HUD SETTINGS")
    else:
        phone_apps.draw(phone_page)
    strong_overlay=false

func clip_line(a: Vector2,b: Vector2,r: Rect2) -> PackedVector2Array:
    var d:=b-a
    var lo:=0.0
    var hi:=1.0
    var p: Array[float]=[-d.x,d.x,-d.y,d.y]
    var q: Array[float]=[a.x-r.position.x,r.end.x-a.x,a.y-r.position.y,r.end.y-a.y]
    for i in range(4):
        if absf(p[i])<0.00001:
            if q[i]<0: return PackedVector2Array()
        else:
            var t:=q[i]/p[i]
            if p[i]<0: lo=maxf(lo,t)
            else: hi=minf(hi,t)
            if lo>hi: return PackedVector2Array()
    return PackedVector2Array([a+d*lo,a+d*hi])
