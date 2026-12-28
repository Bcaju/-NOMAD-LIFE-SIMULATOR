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
        else: btn.pressed.connect(func(): OS.shell_open(maps_url()))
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

func change_region(index:int) -> void:
    province.select(index)
    district.clear()
    for site in DATA[province.text][1]: district.add_item(site[0])
    select_place(0)

func select_place(index:int) -> void:
    district.select(index)
    selected=DATA[province.text][1][index]
    info.text="%s  /  %s   •   %.4f° N   %.4f° E%s"%[province.text,selected[0],selected[2],selected[1],"   •   Ойролцоо цэг" if selected[3] else ""]
    chart.queue_redraw()

func maps_url() -> String:
    var q:String=selected[0]+", "+province.text+", Монгол" if selected[3] else "%.5f,%.5f"%[selected[2],selected[1]]
    return "https://www.google.com/maps/search/?api=1&query="+q.uri_encode()

func navigate() -> void:
    var w=host.world
    var name_:=province.text+" · "+district.text
    if previous_key!="": w.career.SITES.erase(previous_key)
    previous_key=name_
    w.career.SITES[name_]=locate(selected)
    w.career.target=name_
    w.gps=true
    host.title=name_
    host.destination=locate(selected)
    host.open_map(false)

func pick(event:InputEvent) -> void:
    if not event is InputEventMouseButton or not event.pressed or event.button_index!=1: return
    var nearest:=24.0
    var found:Array=[]
    for pos in markers:
        var dist:float=pos.distance_to(event.position)
        if dist<nearest:
            found=markers[pos]
            nearest=dist
    if not found.is_empty():
        change_region(found[0])
        select_place(found[1])

func plot() -> void:
    var k:=minf(chart.size.x/15700,chart.size.y/8000)
    var mid:=chart.size*0.5
    markers.clear()
    if not relief:
        relief=ImageTexture.create_from_image(preload("res://scripts/world/geography.gd").decode(preload("res://scripts/world/overview.gd").PNG))
    var span:=Vector2(16384,8192)*k
    chart.draw_texture_rect(relief,Rect2(mid-span*0.5,span),false)
    preload("res://scripts/world/soum_roads.gd").draw(chart,mid,k,Color("#e9bc7f99"),1.2)
    for region in lines:
        var points:=PackedVector2Array()
        for p in lines[region]: points.append(mid+p*k)
        chart.draw_polyline(points,SKY if region==province.text else Color("#456785"),2 if region==province.text else 1,true)
    var i:=0
    for region in DATA:
        var j:=0
        for site in DATA[region][1]:
            var p:=mid+locate(site)*k
            markers[p]=[i,j]
            chart.draw_circle(p,4 if region==province.text else 2.4,SKY if region==province.text else Color("#91a8bf"))
            j+=1
        i+=1
    var point:=mid+locate(selected)*k
    chart.draw_circle(point,9,INK)
    chart.draw_circle(point,6,Color("#ffb64d"))
    chart.draw_arc(point,12,0,TAU,32,Color.WHITE,2,true)
