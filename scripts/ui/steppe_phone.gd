extends Control

const APPS:=["Газрын зураг","Зар","Банк","Цаг агаар","Камер","Дурсамж"]
const COLORS:=["#397ae5","#7254cb","#168675","#267db8","#475976","#9256af"]
const ONLINE:=["calls","transfer","Зар","Банк","Цаг агаар","loan","repay","Deposit","Withdraw","order","shop","income","contract","shift","sell_stock","Fuel station","Logistics"]
var w
var hud
var net
var panel:=Control.new()
var status:=Label.new()
var info:=Label.new()
var message:=Label.new()
var buttons:=Control.new()
var image:=TextureRect.new()
var page:="home"
var listing := 0
const STOCK := ["Sheep","Goat","Horse","Cattle","Camel"]
const STOCK_MN := ["Хонь","Ямаа","Адуу","Үхэр","Тэмээ"]
var delay:=0.0
var photos:PackedStringArray
var index:=0
var dish:=Node3D.new()

func setup(owner_hud) -> void:
    hud=owner_hud
    w=hud.w
    net=preload("res://scripts/steppe/coverage.gd").new(w)
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var shade:=ColorRect.new()
    shade.color=Color(0.01,0.04,0.08,0.54)
    add_child(shade)
    shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    add_child(panel)
    panel.size=Vector2(326,560)
    panel.draw.connect(paint)
    for label in [status,info,message]:
        panel.add_child(label)
        label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
        label.mouse_filter=MOUSE_FILTER_IGNORE
    status.position=Vector2(13,19)
    status.size=Vector2(300,26)
    status.add_theme_font_size_override("font_size",15)
    info.position=Vector2(17,64)
    info.size=Vector2(292,192)
    info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    info.add_theme_font_size_override("font_size",17)
    message.position=Vector2(14,455)
    message.size=Vector2(298,42)
    message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    message.modulate=Color("#99cbff")
    message.add_theme_font_size_override("font_size",15)
    panel.add_child(image)
    image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
    image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    image.position=Vector2(15,104)
    image.size=Vector2(296,242)
    panel.add_child(buttons)
    buttons.size=panel.size
    resized.connect(fit)
    fit()
    w.add_child(dish)
    w.block(dish,Vector3(0,0.13,0),Vector3(0.043,0.26,0.043),Color.DARK_SLATE_GRAY)
    w.block(dish,Vector3(0,0.27,0),Vector3(0.56,0.043,0.36),Color.WHITE)
    dish.get_child(-1).rotation.x=0.26
    dish.hide()
    var sign:=Label3D.new()
    sign.text="Starlink"
    sign.position=w.ground(w.career.SITES.Aimag)+Vector3.UP*3
    sign.billboard=BaseMaterial3D.BILLBOARD_ENABLED
    sign.visibility_range_end=66
    sign.pixel_size=0.013
    w.add_child(sign)
    hide()

func fit() -> void:
    panel.scale=Vector2.ONE*minf(1.2,minf(size.x/344,size.y/580))
    panel.position=(size-panel.size*panel.scale)*0.5

func paint() -> void:
    panel.draw_style_box(hud.style(Color("#080d13"),Color("#90a6b6")),Rect2(0,0,326,560))
    panel.draw_style_box(hud.style(Color("#102e43"),Color.TRANSPARENT),Rect2(8,9,310,541))
    for i in 3:
        var path:=PackedVector2Array([Vector2(9,535)])
        for j in 23:
            path.append(Vector2(9+j*14,342+i*44+sin(j*0.48+i)*26+cos(j*1.35)*8))
        path.append(Vector2(317,535))
        panel.draw_colored_polygon(path,[Color("#157e96"),Color("#10516c"),Color("#0c1a2d")][i])
    panel.draw_style_box(hud.style(Color("#020912"),Color.TRANSPARENT),Rect2(132,8,62,11))
    panel.draw_line(Vector2(108,543),Vector2(218,543),Color.WHITE,3,true)
    if page!="home": return
    panel.draw_circle(Vector2(271,333),24,Color("#f9c67755"))
    for i in 6:
        var p:=Vector2(91+144*(i%2),101+111*floori(i/2.0))
        panel.draw_style_box(hud.style(Color(COLORS[i]),Color("#ffffff33")),Rect2(p-Vector2.ONE*31,Vector2.ONE*62))
        var c:=Color.WHITE
        match i:
            0:
                panel.draw_circle(p-Vector2(0,5),12,c)
                panel.draw_colored_polygon(PackedVector2Array([p+Vector2(-11,0),p+Vector2(11,0),p+Vector2(0,18)]),c)
                panel.draw_circle(p-Vector2(0,5),5,Color(COLORS[i]))
            1:
                panel.draw_colored_polygon(PackedVector2Array([p+Vector2(-17,-15),p+Vector2(1,-15),p+Vector2(18,2),p+Vector2(2,18),p+Vector2(-17,0)]),c)
                panel.draw_circle(p-Vector2(9,8),3,Color(COLORS[i]))
            2:
                panel.draw_colored_polygon(PackedVector2Array([p+Vector2(-20,-7),p+Vector2(20,-7),p+Vector2(0,-19)]),c)
                for dx in [-12,0,12]: panel.draw_rect(Rect2(p+Vector2(dx-2,-4),Vector2(4,16)),c)
                panel.draw_rect(Rect2(p+Vector2(-18,14),Vector2(36,3)),c)
            3:
                panel.draw_circle(p+Vector2(9,-8),10,Color.GOLD)
                for dx in [-12,0,12]: panel.draw_circle(p+Vector2(dx,6),11 if dx==0 else 8,c)
            4:
                panel.draw_rect(Rect2(p-Vector2(19,12),Vector2(38,26)),c)
                panel.draw_circle(p,10,Color(COLORS[i]))
                panel.draw_circle(p,6,c)
            5:
                panel.draw_rect(Rect2(p-Vector2(19,14),Vector2(38,28)),c,false,3)
                panel.draw_circle(p+Vector2(9,-6),4,c)
                panel.draw_colored_polygon(PackedVector2Array([p+Vector2(-17,12),p+Vector2(10,12),p+Vector2(-5,-6)]),c)

func key(title:String,action:String,x:int,y:int,width:int,height:=44) -> void:
    var b:=Button.new()
    buttons.add_child(b)
    b.position=Vector2(x,y)
    b.size=Vector2(width,height)
    b.text=title
    b.focus_mode=Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size",16)
    var app:=action in APPS
    if app:
        b.text=""
        var caption:=Label.new()
        caption.text=title
        caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
        caption.mouse_filter=MOUSE_FILTER_IGNORE
        caption.position=Vector2(0,73)
        caption.size=Vector2(width,23)
        b.add_child(caption)
    b.add_theme_stylebox_override("normal",StyleBoxEmpty.new() if app else hud.style(Color("#101723"),Color("#344969")))
    for state in ["hover","pressed"]: b.add_theme_stylebox_override(state,hud.style(Color("#3079fa45"),Color("#70baff")))
    b.pressed.connect(act.bind(action))

func open() -> void:
    show()
    hud.refresh()
    show_page("home")

func close() -> void:
    hide()
    image.texture=null
    hud.refresh()

func show_page(next:String) -> void:
    page=next
    panel.queue_redraw()
    for b in buttons.get_children():
        buttons.remove_child(b)
        b.queue_free()
    message.text=""
    info.text=""
    image.texture=null
    key("Хаах" if page=="home" else "Буцах","back",82,497,162,39)
    match page:
        "home":
            for i in 6: key(APPS[i],APPS[i],22+144*(i%2),64+111*floori(i/2.0),138,100)
            key("Starlink","sat",22,403,90)
            key("Дуудлага","calls",117,403,98)
            key("Мал GPS","collar",220,403,90)
        "sat":
            if not net.s.kit:
                key("Аймгийн төв  •  GPS","gps",26,255,274)
                key("Авах   ₮%d"%net.KIT,"buy",26,309,274)
            else:
                if net.s.mount==0:
                    key("Машинд суурилуулах","car",24,246,278)
                    key("Гэрийн ACC-д холбох","home",24,296,278)
                else:
                    key("Унтраах" if net.s.switched else "Асаах","switch",24,246,134)
                    key("Хураах","pack",166,246,136)
                key("30 хоног   •   ₮%d"%net.FEE,"pay",24,347,278)
                key("Гэр  •  GPS","plot",24,398,278)
        "Банк":
            key("Онлайн • ₵ шилжүүлэг","transfer",23,213,280)
            key("Зээл авах   +₮20,000","loan",23,265,280)
            key("Зээл төлөх","repay",23,320,280)
            key("Хийх ₮1000","Deposit",23,375,136)
            key("Авах ₮1000","Withdraw",165,375,138)
        "Зар":
            key("←","previous_item",23,208,65)
            key("Авах","order",93,208,140)
            key("→","next_item",238,208,65)
            key("Хонь зарах","sell_stock",23,258,135)
            key("Байршил","locate",165,258,138)
            key("Ажил авах","contract",23,308,135)
            key("Ажиллах","shift",165,308,138)
            key("Дэлгүүр авах • ₮15000" if not w.career.data.business else "Орлого авах","income" if w.career.data.business else "shop",23,360,280)
            key("ШТС ₮35000" if net.s.station_day<0 else "ШТС орлого","Fuel station",23,410,135,39)
            key("Тээвэр ₮25000" if net.s.freight_day<0 else "Тээвэр орлого","Logistics",165,410,138,39)
        "Дурсамж":
            photos=DirAccess.get_files_at("user://")
            for j in range(photos.size()-1,-1,-1):
                if not (photos[j].begins_with("nomad-") and photos[j].ends_with(".png")): photos.remove_at(j)
            photos.sort()
            index=photos.size()-1
            if index>=0:
                key("Өмнөх","prev",23,365,135)
                key("Дараах","next",166,365,135)
                view_photo()
            else: info.text="Зураг алга. Камераар зураг аваарай."
    update_info()

func view_photo() -> void:
    var photo:=Image.load_from_file("user://"+photos[index])
    if photo!=null:
        photo.resize(512,maxi(1,roundi(512.0*photo.get_height()/photo.get_width())))
        image.texture=ImageTexture.create_from_image(photo)
    info.text="Дурсамж   %d / %d"%[index+1,photos.size()]

func update_info() -> void:
    var minutes:=floori(fposmod(w.life.clock/240.0+0.35,1.0)*1440)
    status.text="%02d:%02d     %s     ₮%d"%[floori(minutes/60.0),minutes%60,net.status(),w.life.cash]
    if page in ONLINE and not net.connected():
        info.text="Сүлжээгүй\nСумын төв эсвэл өндөрлөгт очоорой."
        return
    match page:
        "sat":
            var s:Dictionary=net.s
            if not s.kit:
                info.text="Starlink\n\nАймгийн төвөөс төхөөрөмж авна.\nМашин эсвэл гэрийн ACC-д холбоно.\n30 хоногийн эрх ₮%d."%net.FEE
            else:
                var place:String="Цүнхэнд" if s.mount==0 else ("Гэр" if s.mount==2 else w.career.FLEET[s.sat_model])
                var days:=maxi(0,ceili((s.until-w.life.clock)/240.0))
                var hint:="Машинаа асааж цэнэглэнэ" if s.mount==1 else "Нарны хавтан ACC цэнэглэнэ"
                info.text="Starlink   /   %s\nЭрх  %d хоног\nГэрийн ACC  %d%%   Авто  %d%%\n%s\n%s"%[place,days,s.power,s.auto_power,"Wi-Fi холбогдсон" if net.wifi() else "Wi-Fi байхгүй",hint if s.mount else "Холбох газраа сонгоно уу"]
        "Цаг агаар":
            var forecast := PackedStringArray()
            for offset in 7:
                var day:int = w.household.day()+offset
                var event:String = ["Цагаан сар","Үер","Цэлмэг","Наадам","Ган","Түймэр","Цэлмэг","Үер","Цэлмэг","Зуд","Шуурга","Цэлмэг"][day%12]
                var temp:int = w.household.temperature(day)
                forecast.append("%d  •  %s   %d°C"%[day+1,event,temp])
            info.text="7 хоногийн төлөв\n"+"\n".join(forecast)
        "Зар":
            var fleet_size:int = w.career.FLEET.size()
            var vehicle := listing<fleet_size
            var item:String = w.career.FLEET[listing] if vehicle else STOCK_MN[listing-fleet_size]
            var cost:int = w.career.cost(listing) if vehicle else (8000 if listing==fleet_size else 5000)
            var price := "Эзэмшдэг" if vehicle and (w.career.data.fleet & (1<<listing)) else "₮%d"%cost
            var location := "Гарааш" if vehicle else "Малын зах"
            info.text="%s    •    %s\n%s    •    %d / %d\n\nСумын ажил  •  ₮1800 / өдөр"%[item,price,location,listing+1,fleet_size+STOCK.size()]
        "Банк":
            info.text="Данс  •  ₮%d\nХадгаламж  •  ₮%d\nЗээл  •  ₮%d\nЗээлийн нөхцөл  •  ₮20,000 → ₮22,000"%[w.life.cash,w.career.data.savings,w.career.data.debt]

func act(action:String) -> void:
    if action in ONLINE and not net.connected():
        message.text="Сүлжээгүй • Өндөрлөгт гарна уу"
        return
    match action:
        "back":
            if page=="home": close()
            else: show_page("home")
        "gps","plot","garage":
            w.career.target={"gps":"Aimag","plot":"Plot","garage":"Garage"}[action]
            w.gps=true
            w.map.destination=w.career.SITES[w.career.target]
            w.map.title=w.career.target
            close()
        "calls","transfer":
            close()
            w.use("Chat")
            w.online.get_parent().current_tab=w.online.get_index()
            if w.online.account.is_empty():
                w.online.log_line.text="Эхлээд өрөөнд холбогдоно уу"
            elif action=="transfer":
                w.online.action("₵ Илгээх")
            else:
                w.online.log_line.text="Тоглогч сонгоод Хамтрах → Хувийн дуудлага"
        "collar":
            if w.life.herd<=0 or w.sheep.is_empty():
                message.text="Сүрэг алга"
                return
            close()
            w.find_sheep=true
            var sheep:Vector3=w.sheep[0].position
            w.map.open_map(true)
            w.map.atlas.collar=true
            w.map.atlas.center=Vector2(sheep.x,sheep.z)
            w.map.atlas.magnification=16
            w.map.atlas.preview_route=false
        "Газрын зураг":
            close()
            w.map.open_map(true)
        "Камер":
            close()
            w.use("Camera")
        "prev","next":
            index=posmod(index+(1 if action=="next" else -1),photos.size())
            view_photo()
        "previous_item","next_item":
            listing=posmod(listing+(1 if action=="next_item" else -1),w.career.FLEET.size()+STOCK.size())
            update_info()
        "locate":
            w.household.at("Garage" if listing<w.career.FLEET.size() else "Market")
            close()
        "Fuel station","Logistics":
            close()
            w.choose(action)
        "order","sell_stock","shop","income","contract","shift":
            var command:String = {"sell_stock":"Sell sheep","shop":"Business","income":"Collect","contract":"Job offer","shift":"Work"}.get(action,"")
            if action=="order":
                var catalog:Array = w.career.FLEET+STOCK
                command=catalog[listing]
            close()
            w.choose(command)
        "Deposit","Withdraw":
            message.text=w.career.bank(action)
            update_info()
        "loan","repay":
            message.text=w.career.bank("Loan" if action=="loan" else "Repay")
            update_info()
        "buy","pay","pack","switch","home","car":
            var result:String=net.link(action)
            show_page("sat")
            message.text=result
        _: show_page(action)

func _process(dt:float) -> void:
    net.tick()
    var mount:int=net.s.mount
    dish.visible=mount==net.HOME or (mount==net.CAR and net.vehicle_here())
    if dish.visible:
        if mount==net.HOME:
            dish.position=w.camp.position+Vector3(3.7,0,0)
            dish.rotation=Vector3.ZERO
        else:
            var height:float=[1.83,1.96,1.73,1.34,1.34,0,2.04][w.career.data.model]
            dish.global_transform=w.vehicle.global_transform*Transform3D(Basis.IDENTITY,Vector3(0,height,1.45 if w.career.data.model==6 else -0.55))
    if not visible: return
    delay-=dt
    if delay<=0:
        delay=0.25
        update_info()
