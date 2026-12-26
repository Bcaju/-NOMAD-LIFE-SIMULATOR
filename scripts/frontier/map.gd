extends Control

var world
var destination := Vector2.ZERO
var title := "Job"
var expanded := false
var hud
var zoom := 1.2
var focus := Vector2.ZERO
var dragging := false
var start := Vector2.ZERO
var pins := {}
const BLUE := Color("#186bff")
const INK := Color("#17384d")
const WATER := Color("#8ecfed")
const LAND := Color("#deeada")

func enable_navigation(owner_hud) -> void:
    hud = owner_hud
    mouse_filter = MOUSE_FILTER_STOP
    clip_contents = true
    size = Vector2(184,196)
    get_viewport().size_changed.connect(layout)

func actor_pos() -> Vector2:
    var p:Vector3 = world.actor().position
    return Vector2(p.x,p.z)

func layout() -> void:
    position = Vector2.ZERO if expanded else Vector2(14,9)
    scale = Vector2.ONE if expanded else Vector2.ONE*0.88
    size = get_viewport_rect().size if expanded else Vector2(184,196)

func open_map(value:bool) -> void:
    expanded = value
    dragging = false
    focus = actor_pos()
    layout()
    hud.refresh()
    queue_redraw()

func _gui_input(event:InputEvent) -> void:
    # The project emulates mouse events on touchscreen devices.
    if event is InputEventMouseMotion and dragging:
        focus -= event.relative/zoom
        queue_redraw()
    if not event is InputEventMouseButton: return
    if event.button_index!=MOUSE_BUTTON_LEFT: return
    var p:Vector2 = event.position
    if event.pressed:
        start = p
        dragging = expanded
    elif not expanded:
        open_map(true)
    else:
        dragging = false
        if p.distance_to(start)>10: return
        if p.x>size.x-82 and p.y<284:
            match int(p.y/71):
                0: open_map(false)
                1: zoom = minf(zoom*2,8)
                2: zoom = maxf(zoom/2,0.02)
                3: focus = actor_pos()
        elif p.x<212 and p.y>size.y-68:
            world.gps = false
            open_map(false)
        else:
            for site in pins:
                if pins[site].has_point(p):
                    world.career.target = site
                    world.gps = true
                    destination = world.career.SITES[site]
                    title = site
                    open_map(false)
                    break
        queue_redraw()

func label_at(p:Vector2,s:String,c:Color,fs:=18) -> void:
    draw_string(ThemeDB.fallback_font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,c)

func _draw() -> void:
    var pos := actor_pos()
    var center := size/2 if expanded else Vector2(92,82)
    var k := zoom if expanded else 0.32
    var origin := center-(focus if expanded else pos)*k
    var area := Rect2(Vector2.ZERO,size)
    draw_rect(area,LAND if expanded else Color("#101a2f"))
    if not expanded:
        draw_circle(center,68,Color("#1c2d47"))
        draw_arc(center,69,0,TAU,48,Color("#74baff"),1,true)
    var a := maxf(-9995,-origin.y/k-25)
    var b := minf(15995,(size.y-origin.y)/k+25)
    draw_circle(origin+Vector2(-120,220)*k,34*k,WATER)
    draw_circle(origin+Vector2(-460,20)*k,78*k,Color("#aed5a6"))
    draw_rect(Rect2(origin+Vector2(1,-114)*k,Vector2(38,56)*k),Color("#ccd0ce"))
    draw_line(origin+Vector2(world.terrain.road_center(-76),-76)*k,origin+Vector2(2,-76)*k,Color.WHITE,maxf(4,k*6))
    for key in ["Garage","Town"]:
        draw_rect(Rect2(origin+(world.career.SITES[key]-Vector2(5,17))*k,Vector2(10,6)*k),Color("#98a6ad"))
    for line in 3:
        var path := PackedVector2Array()
        var lo := maxf(a,[-9995,-120,-400][line])
        var hi := minf(b,[15995,230,400][line])
        for i in range(ceili((hi-lo)/8)+1):
            var z := minf(hi,lo+i*8)
            var x:float = world.terrain.road_center(z)
            if line==1: x+=65*sin((z+120)*0.009)
            if line==2: x=-360+12*sin(z*0.015)
            path.append(origin+Vector2(x,z)*k)
        if path.size()<2: continue
        if line==2:
            draw_polyline(path,WATER,maxf(3,k*11),true)
        else:
            var width := maxf(4,k*6)
            draw_polyline(path,Color("#b2bfb9"),width+2,true)
            draw_polyline(path,Color.WHITE if expanded else Color("#859aba"),width,true)
    var me := origin+pos*k
    var pin := origin+destination*k
    if not expanded: pin=center+(pin-center).limit_length(70)
    if world.gps and absf(pos.y-destination.y)>320 and title in ["Garage","Town","Plot","Fuel"]:
        var path:=PackedVector2Array([me])
        var end:=destination.y if expanded else move_toward(pos.y,destination.y,212)
        var steps:=clampi(ceili(absf(end-pos.y)/16),1,1100)
        for i in range(1,steps+1):
            var z:=lerpf(pos.y,end,float(i)/steps)
            path.append(origin+Vector2(world.terrain.road_center(z),z)*k)
        if expanded: path.append(pin)
        draw_polyline(path,BLUE,4,true)
    else:
        draw_dashed_line(me,pin,BLUE,3,maxf(8,me.distance_to(pin)/150))
    pins.clear()
    for site in world.career.SITES:
        var point:Vector2 = origin+world.career.SITES[site]*k
        if not area.has_point(point): continue
        draw_circle(point,5,Color("#21826d"))
        if expanded:
            var rect := Rect2(point+Vector2(7,-20),Vector2(98,40))
            for n in 6:
                if not pins.values().any(func(r):return r.intersects(rect)): break
                rect.position.y+=42
            if not area.encloses(rect) or rect.end.x>size.x-85: continue
            pins[site]=rect
            draw_line(point,rect.position+Vector2(0,20),INK,1)
            draw_rect(rect,Color.WHITE)
            label_at(rect.position+Vector2(7,27),site,INK)
    draw_circle(pin,9,Color("#df5040"))
    draw_circle(pin,4,Color.WHITE)
    var f:Vector3 = world.actor_basis().z
    var dir := Vector2(f.x,f.z).normalized()*(-1 if world.rider.walking else 1)
    draw_circle(me,15,Color.WHITE)
    draw_colored_polygon([me+dir*15,me-dir*10+dir.orthogonal()*10,me-dir*6,me-dir*10-dir.orthogonal()*10],BLUE)
    var dist := pos.distance_to(destination)
    var info := "%s • %dm" % [title,dist] if dist<1000 else "%s • %.1f km" % [title,dist/1000]
    if expanded:
        for i in 4:
            var at := Vector2(size.x-46,36+71*i)
            draw_circle(at,31,INK)
            label_at(at+Vector2(-10,9),["×","+","−","◎"][i],Color.WHITE,27)
        draw_rect(Rect2(12,12,245,55),INK)
        label_at(Vector2(25,47),info,Color.WHITE,21)
        draw_rect(Rect2(12,size.y-64,197,52),INK)
        label_at(Vector2(28,size.y-31),"Job GPS",Color.WHITE)
        var meters := pow(10,floor(log(145/k)/log(10)))
        draw_line(Vector2(size.x-190,size.y-22),Vector2(size.x-190+meters*k,size.y-22),INK,4)
        label_at(Vector2(size.x-190,size.y-30),"%d m"%meters,INK)
    else:
        draw_rect(Rect2(0,160,184,36),INK)
        label_at(Vector2(10,185),info,Color.WHITE,16)
    label_at(Vector2(size.x-30,23) if not expanded else Vector2(size.x-110,40),"N",INK)
