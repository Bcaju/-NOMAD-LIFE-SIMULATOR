extends Control

# Keep the middle of the windshield and both thumb zones clear.
const GROUPS=[
    ["Light","High","Wipers","Horn","Windows","Dome light","Door","Hood","Boot","Phone"],
    ["Left","Hazard","Right","Park","Suspension","Drive mode","Lock","Winch","Tow","Trailer"],
    ["Pressure -","Pressure +","Panels","Recover","Service","Map","Trail","Drive"]]
const PATHS={
"Light":[[-1,-8,5,-7,10,-3,10,3,5,7,-1,8,-1,-8],[-4,-6,-11,-2],[-4,-1,-11,3],[-4,4,-11,8]],
"High":[[-1,-8,5,-7,10,-3,10,3,5,7,-1,8,-1,-8],[-4,-6,-11,-6],[-4,0,-11,0],[-4,6,-11,6]],
"Wipers":[[-11,-5,-5,-8,5,-8,11,-5,6,6,-6,6,-11,-5],[0,9,6,-2],[-2,-2,8,-2]],
"Horn":[[-10,-3,-5,-3,3,-9,3,9,-5,3,-10,3,-10,-3],[6,-4,8,0,6,4],[9,-7,12,0,9,7]],
"Windows":[[-10,5,-4,-7,9,-7,10,5,-10,5],[1,-4,1,10],[-3,6,1,10,5,6]],
"Dome light":[[-9,0,-6,-7,6,-7,9,0,-9,0],[0,3,0,10],[-5,3,-9,8],[5,3,9,8]],
"Door":[[-9,9,-9,-1,-3,-9,8,-9,8,9,-9,9],[-8,-1,8,-1],[1,3,5,3]],
"Hood":[[-11,5,-11,0,-3,-2,2,-7,10,-7,10,5,-11,5],[-3,-2,-10,-9],[-6,4,-6,8],[6,4,6,8]],
"Boot":[[11,5,11,0,3,-2,-2,-7,-10,-7,-10,5,11,5],[3,-2,10,-9],[-6,4,-6,8],[6,4,6,8]],
"Left":[[-10,0,8,-10,8,10,-10,0]],
"Right":[[10,0,-8,-10,-8,10,10,0]],
"Hazard":[[0,-10,11,8,-11,8,0,-10],[0,-3,4,4,-4,4,0,-3]],
"Park":[[-3,7,-3,-6,2,-6,5,-3,5,0,2,2,-3,2],[-8,-8,-11,-4,-11,4,-8,8],[8,-8,11,-4,11,4,8,8]],
"Suspension":[[0,-11,0,-8,-7,-6,7,-3,-7,0,7,3,-7,6,0,8,0,11]],
"Lock":[[-8,-1,8,-1,8,9,-8,9,-8,-1],[-5,-1,-5,-6,-2,-9,2,-9,5,-6,5,-1],[0,2,0,6]],
"Winch":[[-10,-8,10,-8,10,0,-10,0,-10,-8],[-5,-8,-5,0],[5,-8,5,0],[0,0,0,4,4,6,3,10,-2,10,-5,7]],
"Tow":[[-10,6,-10,-7,-4,-7,0,1,10,1,10,6,-10,6],[0,-5,7,-10,7,-5,4,-3]],
"Trailer":[[-11,3,-6,3,-6,-6,10,-6,10,5,5,5,4,8,0,8,-1,5,-6,5,-6,3]],
"Pressure -":[[-9,7,-11,1,-9,-6,-4,-9,4,-9,9,-6,11,1,9,7],[-5,1,5,1]],
"Pressure +":[[-9,7,-11,1,-9,-6,-4,-9,4,-9,9,-6,11,1,9,7],[-5,1,5,1],[0,-4,0,6]],
"Panels":[[-10,-6,10,-6],[-10,0,10,0],[-10,6,10,6],[-5,-9,-5,-3],[4,-3,4,3],[-2,3,-2,9]],
"Recover":[[-10,-1,-8,-7,-1,-10,6,-8,10,-2,9,5,3,10,-4,9,-8,5],[-11,-8,-10,0,-3,-3]],
"Service":[[-10,7,0,-3,0,-8,5,-10,4,-5,6,-3,11,-5,9,1,3,1,-7,11,-10,7]],
"Trail":[[-11,7,-1,-9,4,0,7,-4,12,7,-11,7],[-5,-2,-1,0,2,-3]]}
const FLASH={"Left":1,"Right":2,"Hazard":3}
const MN={"Left":"Зүүн дохио","Right":"Баруун дохио","Hazard":"Ослын дохио","Wipers":"Шил арчигч"}
var hud
var buttons:={}
var states:={}
var expanded:=false
var more:=Button.new()
const LEFT=["Light","High","Wipers","Horn"]
const RIGHT=["Recover","Map","Phone","Drive"]
const SIGNALS=["Left","Hazard","Right"]
var last_wheel:=Rect2()

func setup(owner_hud) -> void:
    hud=owner_hud
    mouse_filter=MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    for group in GROUPS:
        for key in group:
            var b:=Button.new()
            b.flat=true
            b.focus_mode=FOCUS_NONE
            b.size=Vector2(48,48)
            hud.clear_skin(b)
            b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
            b.pressed.connect(activate.bind(key))
            b.draw.connect(icon.bind(b,key))
            add_child(b)
            buttons[key]=b
    add_child(more)
    more.size=Vector2(48,48)
    more.focus_mode=FOCUS_NONE
    hud.clear_skin(more)
    more.draw.connect(draw_more)
    more.pressed.connect(toggle_more)
    resized.connect(layout)
    layout()

func toggle_more() -> void:
    expanded=not expanded
    sync()

func draw_more() -> void:
    for row in 2:
        for col in 2:
            var p:=Vector2(13+col*13,13+row*13)
            more.draw_rect(Rect2(p,Vector2(8,8)),Color.WHITE,expanded,2,true)

func layout() -> void:
    last_wheel=hud.mobile.wheel_area
    more.position=Vector2(405,76)
    var slot:=0
    for key in buttons:
        var b:Button=buttons[key]
        if key in LEFT:
            b.position=Vector2(181+LEFT.find(key)*56,76)
        elif key in RIGHT:
            b.position=Vector2(size.x-346+RIGHT.find(key)*54,76)
        elif key in SIGNALS:
            b.position=Vector2(last_wheel.get_center().x-24+(SIGNALS.find(key)-1)*53,size.y-54)
        else:
            b.position=Vector2(12+(slot%6)*50,194+floori(slot/6.0)*50)
            slot+=1

func activate(key:String) -> void:
    if not is_visible_in_tree() or hud.mobile.blocked: return
    if FLASH.has(key):
        hud.car.indicator=0 if hud.car.indicator==FLASH[key] else FLASH[key]
    elif key=="Wipers":
        var next:int=(Settings.values.wipers+1)%3
        Settings.set_value("wipers",next)
        hud.w.tell(["AUTO","OFF","ON"][next])
    else:
        hud.perform(key)
    sync()

func sync() -> void:
    if hud.mobile.wheel_area!=last_wheel: layout()
    more.tooltip_text="Нэмэлт удирдлага" if hud.w.language=="mn" else "More controls"
    more.queue_redraw()
    var c=hud.car
    var t=c.transmission
    states={"Light":c.headlights,"High":c.high_beam,"Wipers":Settings.values.wipers==2 or hud.windshield.sweeping,
        "Windows":hud.windows_open,"Dome light":hud.dome.visible,"Park":c.parking_brake,
        "Lock":t.locked,"Winch":hud.recovery_line.remaining>0,"Tow":hud.w.tow_target>=0,
        "Trailer":hud.w.household.s.trailer,"Suspension":hud.w.household.firm,"Drive mode":c.drive_mode!=0}
    for key in buttons:
        var b:Button=buttons[key]
        b.visible=expanded or key in LEFT or key in RIGHT or key in SIGNALS
        b.tooltip_text=MN.get(key,hud.title(key)) if hud.w.language=="mn" else key
        b.queue_redraw()

func icon(b:Button,key:String) -> void:
    var center:=b.size/2
    var lit:bool=states.get(key,false)
    if FLASH.has(key): lit=hud.car.indicator==FLASH[key]
    var tint:=Color("#ff6859") if key=="Hazard" else Color("#5af6ac") if FLASH.has(key) else Color("#62deff")
    var ink:=tint if lit else Color.WHITE if b.is_pressed() or key in SIGNALS else Color("#ffffffbd")
    if Settings.values.dark_buttons or expanded and key not in LEFT and key not in RIGHT and key not in SIGNALS:
        b.draw_circle(center,22,Color("#08142170"))
    if key=="Drive mode":
        b.draw_string(ThemeDB.fallback_font,Vector2(0,29),hud.car.drive_modes[hud.car.drive_mode],HORIZONTAL_ALIGNMENT_CENTER,46,16,ink)
        return
    for line in PATHS.get(key,hud.ICONS.get(key,[])):
        var path:=PackedVector2Array()
        for i in range(0,line.size(),2): path.append(center+Vector2(line[i],line[i+1])*1.18)
        b.draw_polyline(path,Color("#00000066"),4.3,true)
        b.draw_polyline(path,ink,2.2,true)
