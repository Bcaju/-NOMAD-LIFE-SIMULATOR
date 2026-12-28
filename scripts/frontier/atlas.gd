extends Control

const DATA=preload("res://scripts/frontier/atlas_data.gd").DATA
const INK:=Color("#0a1b2a")
const SKY:=Color("#6de1fc")
var province:=OptionButton.new()
var district:=OptionButton.new()
var info:=Label.new()
var host
var chart:=Control.new()
var relief:ImageTexture
var border:=PackedVector2Array()
var relief_uv:=PackedVector2Array()
var markers:={}
var lines:={}
var selected:Array
var previous_key:=""

# About 1:160 at 47 degrees north, expressed in game metres.
static func locate(site:Array) -> Vector2:
    return Vector2((site[1]-103.5)*472.0,(47.0-site[2])*692.0)

func setup(map) -> void:
    host=map
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var bg:=ColorRect.new()
    bg.color=INK
    add_child(bg)
    bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var column:=VBoxContainer.new()
    add_child(column)
    column.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    column.offset_left=28
    column.offset_right=-28
    column.offset_top=18
    column.offset_bottom=-14
    var top:=HBoxContainer.new()
    column.add_child(top)
    for label in ["Хаах","Ойрын зураг","Аймаг","Сум","Google Maps","GPS →"]:
        var btn:Button
        if label=="Аймаг": btn=province
        elif label=="Сум": btn=district
        elif label=="Google Maps":
            var menu:=MenuButton.new()
            btn=menu
            menu.text=label+" ▾"
            for option in ["Газрыг нээх","Авто зам","Street View","Хиймэл дагуул","Замын хөдөлгөөн"]:
                menu.get_popup().add_item(option)
            menu.get_popup().id_pressed.connect(func(id):OS.shell_open(external_url(id)))
        else:
            btn=Button.new()
            btn.text=label
        top.add_child(btn)
        btn.custom_minimum_size=Vector2(120,54)
        if btn is OptionButton:
            btn.size_flags_horizontal=SIZE_EXPAND_FILL
            btn.fit_to_longest_item=false
            btn.get_popup().max_size=Vector2i(0,440)
        elif label=="Хаах": btn.pressed.connect(host.open_map.bind(false))
        elif label=="Ойрын зураг": btn.pressed.connect(hide)
        elif label=="GPS →": btn.pressed.connect(navigate)
    setup_places(column)
    for region in DATA:
        province.add_item(region)
        var raw:Array=DATA[region][0]
        var path:=PackedVector2Array()
        for i in range(0,raw.size(),2): path.append(locate(["",raw[i],raw[i+1]]))
        lines[region]=path
    province.item_selected.connect(change_region)
    district.item_selected.connect(select_place)
    column.add_child(chart)
    chart.size_flags_vertical=SIZE_EXPAND_FILL
    chart.clip_contents=true
    var buttons:=VBoxContainer.new()
    chart.add_child(buttons)
    buttons.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT)
    buttons.grow_horizontal=GROW_DIRECTION_BEGIN
    buttons.grow_vertical=GROW_DIRECTION_BOTH
    for label in ["+","−","Би энд","Улс"]:
        var button:=Button.new()
        button.text=label
        button.custom_minimum_size=Vector2(90,56)
        button.add_theme_font_size_override("font_size",26 if label.length()==1 else 17)
        buttons.add_child(button)
        match label:
            "+": button.pressed.connect(zoom_center.bind(2.0))
            "−": button.pressed.connect(zoom_center.bind(0.5))
            "Би энд": button.pressed.connect(recenter)
            "Улс": button.pressed.connect(overview)
    visibility_changed.connect(overview)
    chart.draw.connect(plot)
    chart.resized.connect(chart.queue_redraw)
    chart.gui_input.connect(pick)
    column.add_child(info)
    info.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    info.add_theme_font_size_override("font_size",21)
    var source:="Зам • Гол нуур • Copernicus DEM • Natural Earth   •   NSO Mongolia / OCHA, CC BY-IGO 3.0   •   Wikidata via mongolmaps"
    var credits:=Button.new()
    credits.flat=true
    credits.text="ⓘ  "+source
    credits.add_theme_font_size_override("font_size",14)
    column.add_child(credits)
    var notice:=AcceptDialog.new()
    notice.title="Газрын зураг • Эх сурвалж"
    notice.dialog_text="""NSO Mongolia / OCHA • CC BY-IGO 3.0
Wikidata via mongolmaps • Natural Earth
produced using Copernicus WorldDEM™-90 © DLR e.V. 2010-2014
and © Airbus Defence and Space GmbH 2014-2018 provided under
COPERNICUS by the European Union and ESA; all rights reserved

The licensor and Copernicus providers assume no liability for the DEM.
Redistribution requires passing on these notices and obligations."""
    add_child(notice)
    credits.pressed.connect(func(): notice.popup_centered())
    change_region(0)
    preview_route=false

func change_region(index:int) -> void:
    province.select(index)
    district.clear()
    for site in DATA[province.text][1]: district.add_item(site[0])
    select_place(0)

func select_place(index:int) -> void:
    district.select(index)
    selected=DATA[province.text][1][index]
    preview_route=true
    refresh_star()
    panel.hide()
    info.text="%s  /  %s   •   %.4f° N   %.4f° E%s"%[province.text,selected[0],selected[2],selected[1],"   •   Ойролцоо цэг" if selected[3] else ""]
    chart.queue_redraw()

func maps_url() -> String:
    var q:String=selected[0]+", "+province.text+", Монгол" if selected[3] else "%.5f,%.5f"%[selected[2],selected[1]]
    return "https://www.google.com/maps/search/?api=1&query="+q.uri_encode()

func navigate() -> void:
    var w=host.world
    var name_:=key_name()
    remember("Сүүлд")
    if previous_key!="": w.career.SITES.erase(previous_key)
    previous_key=name_
    w.career.SITES[name_]=locate(selected)
    w.career.target=name_
    w.gps=true
    host.title=name_
    host.destination=locate(selected)
    host.open_map(false)

var magnification:=1.0
var center:=Vector2.ZERO
var following:=false
var fingers:={}
var start:=Vector2.ZERO
var moved:=false
var timer:=0.0

func overview() -> void:
    collar=false
    panel.hide()
    fingers.clear()
    overview_view()
    magnification=1.0
    chart.queue_redraw()

func _process(delta:float) -> void:
    if not is_visible_in_tree(): return
    timer+=delta
    if timer<0.08: return
    timer=0
    if following: center=host.actor_pos()
    chart.queue_redraw()

func scale_factor() -> float:
    return maxf(0.0001,minf(chart.size.x/15700,chart.size.y/8000))*magnification

func recenter() -> void:
    following=true
    center=host.actor_pos()
    magnification=maxf(16,magnification)
    chart.queue_redraw()

func zoom_center(factor:float) -> void:
    var anchor:=chart.size*0.5
    zoom_at(factor,anchor,anchor)

func zoom_at(factor:float,old:Vector2,next:Vector2) -> void:
    var half:=chart.size*0.5
    var fixed:=center+(old-half)/scale_factor()
    magnification=clampf(magnification*factor,1,128)
    if magnification==1:
        overview_view()
    else:
        center=fixed-(next-half)/scale_factor()
        if old!=half or next!=half: following=false
        constrain()
    chart.queue_redraw()

func overview_view() -> void:
    center=Vector2.ZERO
    following=false

func constrain() -> void:
    if not following:
        center=center.clamp(Vector2(-10000,-10000),Vector2(10000,16000))

func pick(event:InputEvent) -> void:
    if event is InputEventMouse and event.device==InputEvent.DEVICE_ID_EMULATION: return
    if event is InputEventMouseButton:
        if event.button_index in [4,5] and event.pressed:
            zoom_at(1.4 if event.button_index==4 else 1/1.4,event.position,event.position)
        elif event.button_index==1:
            contact(-1,event.position,event.pressed,event.canceled)
    elif event is InputEventMouseMotion:
        drag(-1,event.position)
    elif event is InputEventScreenTouch:
        contact(event.index,event.position,event.pressed,event.canceled)
    elif event is InputEventScreenDrag:
        drag(event.index,event.position)
    elif event is InputEventMagnifyGesture:
        zoom_at(event.factor,event.position,event.position)

func contact(id:int,p:Vector2,down:bool,canceled:bool) -> void:
    if down:
        moved=not fingers.is_empty()
        start=p
        fingers[id]=p
    elif fingers.erase(id) and fingers.is_empty() and not canceled and not moved and start.distance_to(p)<8:
        select_nearest(p)

func drag(id:int,p:Vector2) -> void:
    if not fingers.has(id): return
    var last:Vector2=fingers[id]
    if not moved and start.distance_to(p)<8: return
    moved=true
    fingers[id]=p
    if fingers.size()==2:
        var keys:=fingers.keys()
        var other:Vector2=fingers[keys[1] if keys[0]==id else keys[0]]
        zoom_at(p.distance_to(other)/maxf(1,last.distance_to(other)),(last+other)/2,(p+other)/2)
    elif fingers.size()==1:
        following=false
        center-=(p-last)/scale_factor()
        constrain()
        chart.queue_redraw()

func select_nearest(at:Vector2) -> void:
    var nearest:=24.0
    var found:Array=[]
    for pos in markers:
        var dist:float=pos.distance_to(at)
        if dist<nearest:
            found=markers[pos]
            nearest=dist
    if not found.is_empty():
        change_region(found[0])
        select_place(found[1])
    else: panel.hide()

func plot() -> void:
    var k:=scale_factor()
    var mid:=chart.size*0.5-center*k
    var area:=Rect2(Vector2.ZERO,chart.size)
    markers.clear()
    prepare_border()
    if not relief:
        relief=ImageTexture.create_from_image(preload("res://scripts/world/geography.gd").decode(preload("res://scripts/world/overview.gd").PNG))
    chart.draw_set_transform(mid,0,Vector2.ONE*k)
    chart.draw_colored_polygon(border,Color.WHITE,relief_uv,relief)
    chart.draw_set_transform(Vector2.ZERO)
    if magnification>=8: host.draw_local(chart,mid,k)
    preload("res://scripts/world/soum_roads.gd").draw(chart,mid,k,Color("#e9bc7f99"),1.2)
    for region in lines:
        var points:=PackedVector2Array()
        for p in lines[region]: points.append(mid+p*k)
        chart.draw_polyline(points,SKY if region==province.text else Color("#456785"),2 if region==province.text else 1,true)
    var rim:=PackedVector2Array()
    for point_on_border in border: rim.append(mid+point_on_border*k)
    rim.append(rim[0])
    chart.draw_polyline(rim,Color("#a3d8dd"),2.2,true)
    var i:=0
    for region in DATA:
        var j:=0
        for site in DATA[region][1]:
            var p:=mid+locate(site)*k
            if not area.has_point(p):
                j+=1
                continue
            if magnification>=8: caption(p+Vector2(7,5),site[0])
            markers[p]=[i,j]
            chart.draw_circle(p,4 if region==province.text else 2.4,SKY if region==province.text else Color("#91a8bf"))
            j+=1
        i+=1
    var player_pos:Vector2=host.actor_pos()
    var paved:=preload("res://scripts/world/surfaces/surface_profile.gd").paved(player_pos.x,player_pos.y)
    guide.text="Засмал зам" if paved else "Шороон зам / Хээр"
    if preview_route:
        route.update(host.actor_pos(),locate(selected))
        route.draw(chart,mid,k)
        if not route.points.is_empty(): guide.text+="   •   "+route.summary()
    var point:=mid+locate(selected)*k
    chart.draw_circle(point,9,INK)
    chart.draw_circle(point,6,Color("#ffb64d"))
    chart.draw_arc(point,12,0,TAU,32,Color.WHITE,2,true)

    var me:Vector2=mid+host.actor_pos()*k
    if magnification>=8:
        var labels:Array[Rect2]=[Rect2(me-Vector2(20,37),Vector2(150,57))]
        for key in ["Fuel","Town","Garage","Plot","Market","Bridge","Hotel","Cafe","Wash"]:
            if not host.world.career.SITES.has(key): continue
            var pos:Vector2=mid+host.world.career.SITES[key]*k
            if not area.has_point(pos): continue
            chart.draw_circle(pos,5,Color("#24dfb2"))
            var rect:=Rect2(pos+Vector2(8,-15),Vector2(95,24))
            if labels.any(func(other):return other.intersects(rect)): continue
            labels.append(rect)
            caption(rect.position+Vector2.DOWN*17,host.place_label(key))
    if host.world.online and host.world.online.connected:
        var room=host.world.online
        for friend in room.friends:
            if not room.remote.has(friend): continue
            var peer:Vector3=room.remote[friend].position
            var dot:=mid+Vector2(peer.x,peer.z)*k
            if not area.has_point(dot): continue
            chart.draw_circle(dot,7,Color("#63ebaa"))
            caption(dot+Vector2(9,-4),str(friend))
    if "find_sheep" in host.world and (host.world.find_sheep or collar) and host.world.life.herd>0 and not host.world.sheep.is_empty():
        var sheep:Vector3=host.world.sheep[0].position
        var tag:=mid+Vector2(sheep.x,sheep.z)*k
        chart.draw_circle(tag,7,Color.GOLD)
        caption(tag+Vector2(9,-5),"GPS • Сүрэг")
    var axis:Vector3=host.world.actor_basis().z
    var dir:=Vector2(axis.x,axis.z).normalized()*(-1 if host.world.rider.walking else 1)
    chart.draw_circle(me,23,Color("#358aff55"))
    chart.draw_circle(me,14,Color.WHITE)
    chart.draw_circle(me,11,Color("#126afa"))
    chart.draw_colored_polygon([me+dir*21,me+dir.orthogonal()*7,me-dir.orthogonal()*7],Color.WHITE)
    if area.has_point(me): caption(me+Vector2(18,-16),"Та энд байна")
    var meters:=pow(10,floor(log(140/k)/log(10)))
    var bar:=Vector2(18,chart.size.y-14)
    chart.draw_line(bar,bar+Vector2.RIGHT*meters*k,Color.WHITE,4)
    caption(bar+Vector2.UP*9,"%d м"%meters if meters<1000 else "%d км"%(meters/1000))

func caption(p:Vector2,value:String) -> void:
    chart.draw_string_outline(ThemeDB.fallback_font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,16,4,INK)
    chart.draw_string(ThemeDB.fallback_font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.WHITE)
var collar:=false
var preview_route:=false
var route=preload("res://scripts/frontier/route.gd").new()
var search:=LineEdit.new()
var results:=ItemList.new()
var panel:=PanelContainer.new()
var saved:=ConfigFile.new()
var catalog:={}
var star:=Button.new()
var guide:=Label.new()
const PREFS:="user://nomad_places.cfg"

func setup_places(column:VBoxContainer) -> void:
    if FileAccess.file_exists(PREFS): saved.load(PREFS)
    var i:=0
    for region in DATA:
        var j:=0
        for site in DATA[region][1]:
            catalog[region+" · "+site[0]]=[i,j]
            j+=1
        i+=1
    var row:=HBoxContainer.new()
    column.add_child(row)
    search.placeholder_text="Аймаг, сум хайх"
    search.clear_button_enabled=true
    search.size_flags_horizontal=SIZE_EXPAND_FILL
    row.add_child(search)
    for text in ["Хайх","☆","Хадгалсан","Сүүлд","Ойр","Зам","Дуу","Хуваалцах"]:
        var b:=star if text=="☆" else Button.new()
        row.add_child(b)
        b.text=text
        b.custom_minimum_size=Vector2(68,46)
        match text:
            "☆": b.pressed.connect(toggle_star)
            "Хуваалцах": b.pressed.connect(copy_link)
            "Дуу": b.pressed.connect(toggle_voice.bind(b))
            "Зам": b.pressed.connect(fit_route)
            _: b.pressed.connect(list_places.bind(text))
    chart.add_child(panel)
    panel.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
    panel.offset_right=435
    panel.add_child(results)
    results.add_theme_constant_override("v_separation",10)
    results.fixed_icon_size=Vector2i(1,36)
    panel.hide()
    results.item_selected.connect(choose_place)
    search.text_changed.connect(func(_s):list_places("Хайх"))
    search.text_submitted.connect(func(_s):list_places("Хайх"))
    chart.add_child(guide)
    guide.mouse_filter=MOUSE_FILTER_IGNORE
    guide.add_theme_constant_override("outline_size",5)
    guide.add_theme_color_override("font_outline_color",INK)
    guide.position=Vector2(12,5)
    panel.move_to_front()

func key_name() -> String:
    return province.text+" · "+district.text

func remember(section:String,toggle:=false) -> void:
    var items:Array=saved.get_value("places",section,[])
    var key:=key_name()
    var remove:=toggle and items.has(key)
    items.erase(key)
    if not remove: items.push_front(key)
    if section=="Сүүлд" and items.size()>15: items.resize(15)
    saved.set_value("places",section,items)
    if saved.save(PREFS)!=OK: info.text="Хадгалах боломжгүй"

func toggle_star() -> void:
    remember("Хадгалсан",true)
    refresh_star()

func refresh_star() -> void:
    star.text="★" if saved.get_value("places","Хадгалсан",[]).has(key_name()) else "☆"

func list_places(mode:String) -> void:
    results.clear()
    var query:=search.text.strip_edges().to_lower()
    if mode=="Ойр":
        var pos:Vector2=host.actor_pos()
        var sites:Array=[]
        for key in host.world.career.SITES:
            if host.MN.has(key): sites.append(key)
        sites.sort_custom(func(a,b):return pos.distance_to(host.world.career.SITES[a])<pos.distance_to(host.world.career.SITES[b]))
        for key in sites:
            var d:=pos.distance_to(host.world.career.SITES[key])
            results.add_item("%s   •   %d м"%[host.place_label(key),roundi(d)])
            results.set_item_metadata(results.item_count-1,key)
    else:
        var names:Array=catalog.keys() if mode=="Хайх" else saved.get_value("places",mode,[])
        for key in names:
            if not catalog.has(key) or (mode=="Хайх" and not query in key.to_lower()): continue
            results.add_item(key)
            results.set_item_metadata(results.item_count-1,catalog[key])
    if results.item_count==0: results.add_item("Илэрц алга")
    results.add_item("×   Хаах")
    panel.show()

func choose_place(index:int) -> void:
    var entry=results.get_item_metadata(index)
    panel.hide()
    search.release_focus()
    if entry is Array:
        change_region(entry[0])
        select_place(entry[1])
        remember("Сүүлд")
        fit_route()
    elif entry is String:
        host.world.career.target=entry
        host.world.gps=true
        host.title=entry
        host.destination=host.world.career.SITES[entry]
        host.open_map(false)

func fit_route() -> void:
    preview_route=true
    panel.hide()
    following=false
    route.update(host.actor_pos(),locate(selected))
    var bounds:=Rect2(host.actor_pos(),Vector2.ZERO).expand(locate(selected))
    for p in route.points: bounds=bounds.expand(p)
    center=bounds.get_center()
    magnification=1
    var ratio:Vector2=chart.size/(bounds.size+Vector2.ONE)
    magnification=clampf(0.72*minf(ratio.x,ratio.y)/scale_factor(),1,64)
    if magnification==1: center=Vector2.ZERO
    chart.queue_redraw()

func copy_link() -> void:
    DisplayServer.clipboard_set(maps_url())
    info.text="Google Maps холбоосыг хууллаа • "+key_name()

func external_url(id:int) -> String:
    var coords:="%.5f,%.5f"%[selected[2],selected[1]]
    var query:=coords.uri_encode()
    var base:="https://www.google.com/maps/"
    if selected[3] and id==1: query=(selected[0]+", "+province.text+", Монгол").uri_encode()
    match id:
        1: return base+"dir/?api=1&destination="+query+"&travelmode=driving"
        2: return base+"@?api=1&map_action=pano&viewpoint="+query
        3: return base+"@?api=1&map_action=map&center="+query+"&zoom=14&basemap=satellite"
        4: return base+"@?api=1&map_action=map&center="+query+"&zoom=13&layer=traffic"
        _: return maps_url()

# The atlas projection stays fixed. Only the relief texture is cut to the
# country's outline, so GPS, roads and hit targets keep the same coordinates.
func prepare_border() -> void:
    if not border.is_empty(): return
    var pending:=lines.values()
    border=pending.pop_front()
    while not pending.is_empty():
        var before:=pending.size()
        for index in range(before-1,-1,-1):
            var parts:=Geometry2D.merge_polygons(border,pending[index])
            var exteriors:=parts.filter(func(ring):return not Geometry2D.is_polygon_clockwise(ring))
            if exteriors.size()==1:
                border=exteriors[0]
                pending.remove_at(index)
        if pending.size()==before:
            push_error("Disconnected Mongolia atlas boundary")
            break
    for p in border:
        relief_uv.append(Vector2(0.5,0.5)+p/Vector2(16384,8192))

func toggle_voice(button:Button) -> void:
    if not host.narrator.is_empty():
        DisplayServer.tts_stop()
        host.narrator=""
        button.text="Дуу"
        return
    var voices:=DisplayServer.tts_get_voices_for_language("mn")
    if voices.is_empty():
        info.text="Төхөөрөмжид монгол хэлний дуу суулгаагүй байна"
        return
    host.narrator=voices[0]
    host.last_prompt=""
    button.text="Дуу ✓"
    host.announce("ready","Дуут чиглүүлэг идэвхжлээ")
