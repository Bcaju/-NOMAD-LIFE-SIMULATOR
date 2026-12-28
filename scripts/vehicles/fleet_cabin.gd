extends "res://scripts/vehicles/prius_cabin.gd"

const TRIM := [0x535f4aff,0x654c38ff,0x87462bff,0x87949fff,0,0xa82125ff,0x546173ff]
const LIGHT := [0xffe7aeff,0xfff1d6ff,0xffc989ff,0x82ffd6ff,0,0xffbc62ff,0x87d8ffff]
const STYLES:=["A · Classic","B · Luxury","C · Expedition"]
const WOOD:=Color("#864427")
var style:=0
var model := -1
var dials: Array[Vector3] = []
var radius := 0.095

# Batching drops UVs, so sample a small seamless walnut tile in local space.
func walnut() -> void:
    var wood:=material(WOOD)
    if wood.albedo_texture!=null: return
    var tile:=Image.create(128,64,true,Image.FORMAT_RGB8)
    for x in 128:
        var u:=TAU*x/128.
        for y in 64:
            var v:=TAU*y/64.
            var grain:=v*11.+2.3*sin(u+v)+.9*cos(3.*u-v)
            var value:=.81+.13*sin(grain)+.06*sin(grain*3.+u)
            tile.set_pixel(x,y,Color(value,value,value))
    tile.generate_mipmaps()
    wood.albedo_texture=ImageTexture.create_from_image(tile)
    wood.uv1_triplanar=true
    wood.uv1_scale=Vector3(3.,6.,3.)
    wood.roughness=.23

# Reuse a deterministic grain across garage previews and driving.
static var hide_tile:ImageTexture

func leather(tint:Color) -> void:
    if hide_tile==null:
        var img:=Image.create(128,128,false,Image.FORMAT_RGB8)
        var rng:=RandomNumberGenerator.new()
        rng.seed=8017
        for y in 128:
            for x in 128:
                var v:=rng.randf_range(.68,1.)
                img.set_pixel(x,y,Color(v,v,v))
        img.generate_mipmaps()
        hide_tile=ImageTexture.create_from_image(img)
    var m:=material(tint)
    m.albedo_texture=hide_tile
    m.emission_texture=hide_tile
    m.uv1_triplanar=true
    m.uv1_scale=Vector3.ONE*5.
    m.roughness=[.68,.46,.84][style]

func lc_details(dash:Color) -> void:
    leather(dash)
    var thread:Color=[Color("#c9a47d"),Color("#a79783"),Color("#939778")][style]
    # Inset glovebox, latch and upper welt.
    box(self,Vector3(.78,-.48,-.933),Vector3(.412,.167,.029),BLACK)
    box(self,Vector3(.78,-.48,-.928),Vector3(.405,.159,.026),dash)
    box(self,Vector3(.78,-.43,-.91),Vector3(.094,.027,.014),RUBBER)
    box(self,Vector3(.78,-.425,-.901),Vector3(.076,.009,.006),SILVER)
    for i in 32:
        box(self,Vector3(.592+i*.012,-.405,-.914),Vector3(.008,.002,.002),thread)
    # Stitch the horn pad in wheel space so the seam follows steering.
    for side in [-1,1]:
        for i in 13:
            box(wheel,Vector3((i-6)*.011,side*.038,.046),Vector3(.007,.0016,.002),thread)

func assemble() -> void:
    for child in get_children(): child.free()
    dials.clear()
    var trim := Color.hex(TRIM[model])
    if model==1: trim=[Color("#aa805b"),WOOD,Color("#656949")][style]
    var bike := model==5
    var truck := model==6
    var classic := model==0
    var digital := model==3
    var luxury := model==2
    var top := -0.19 if truck else -0.225
    wheel = Node3D.new()
    add_child(wheel)
    lever = Node3D.new()
    add_child(lever)
    if bike:
        screen_pos = Vector3(0,-0.327,-0.78)
        shell(self,screen_pos-Vector3.BACK*0.02,Vector3(0.19,0.055,0.04),BLACK)
        wheel.position = Vector3(0,-0.36,-0.68)
        shell(self,Vector3(0,-0.54,-0.55),Vector3(0.45,0.38,0.57),trim)
        box(wheel,Vector3.ZERO,Vector3(0.76,0.024,0.035),CHROME)
        for side in [-1,1]:
            box(wheel,Vector3(side*0.36,0,0),Vector3(0.19,0.055,0.06),RUBBER)
            box(wheel,Vector3(side*0.32,0.052,-0.024),Vector3(0.17,0.012,0.02),SILVER)
            box(wheel,Vector3(side*0.4,0.145,0),Vector3(0.012,0.32,0.012),GUN,-side*0.45)
            shell(wheel,Vector3(side*0.47,0.297,0),Vector3(0.17,0.105,0.04),GUN)
            shell(wheel,Vector3(side*0.47,0.297,0.016),Vector3(0.15,0.09,0.02),Color("#829dac"))
    else:
        CabinShell.new().build(self,model,style)
        var dash := trim if classic else GUN
        if model==1: dash=[Color("#806047"),Color("#211f22"),Color("#363c40")][style]
        shell(self,Vector3(0.19,top-0.25,-1.16),Vector3(2.12,0.5,0.43),dash)
        box(self,Vector3(0.19,-0.34,-0.934),Vector3(2.06,0.057 if luxury else 0.027,0.027),trim)
        for side in [-1,1]:
            var pillar := box(self,Vector3(0.18+side*0.94,0.07,-0.88),Vector3(0.09,1.4,0.12),dash,side*(0.09 if truck or classic else 0.36))
            pillar.rotation.x = 0.12 if truck else 0.46
            shell(self,Vector3(0.18+side*0.92,-0.49,-0.46),Vector3(0.21,0.59,1.08),RUBBER)
            box(self,Vector3(0.18+side*0.81,-0.31,-0.47),Vector3(0.045,0.042,0.67),trim)
        if truck:
            box(self,Vector3(0.69,-0.215,-0.92),Vector3(0.59,0.065,0.2),RUBBER)
            box(self,Vector3(-0.74,0.06,-0.85),Vector3(0.035,0.3,0.04),SILVER)
        # Rolled dash seam, passenger vent and door mirrors.
        for side in [-1,1]:
            var pos:=Vector3(0.18+side*1.051,-0.057,-0.71)
            var h:=0.216 if truck else 0.132
            shell(self,pos,Vector3(0.246,h,0.105),BLACK)
            shell(self,pos+Vector3.BACK*0.051,Vector3(0.208,h-0.02,0.019),Color("#647d8a"))
        box(self,Vector3(0.71,top-0.046,-0.938),Vector3(0.54,0.005,0.018),trim.lightened(0.28))
        if not truck: vents(Vector3(0.864,top-0.105,-0.915),0.135)
        console(trim)
        wheel.position = Vector3(-0.135,-0.344,-0.66)
        if model==1:
            wheel.position=Vector3(-0.092,-0.308,-0.572)
            wheel.rotation.x=-0.18
        ring(wheel,Vector3.ZERO,0.177 if truck else 0.164,0.011 if classic else 0.019,Color("#4e3929") if model==1 and style==0 else BLACK)
        var count := [2,4,4,3,0,0,3][model] as int
        for i in count:
            var angle := TAU*i/count+(PI/4 if count==4 else PI/6 if count==3 else 0.0)
            box(wheel,Vector3(cos(angle),sin(angle),0)*0.092,Vector3(0.159,0.022 if classic else 0.046,0.03),SILVER if digital or luxury else RUBBER,angle)
        shell(wheel,Vector3.ZERO,Vector3(0.102 if classic else 0.16,0.108,0.058),BLACK)
        if model==1:
            shell(wheel,Vector3(0,0,0.018),Vector3(0.187,0.108,0.055),dash)
            lc_details(dash)
            if style==1:
                walnut()
                for arc in [0.,PI]:
                    for i in 14:
                        var a:float=arc+.72+i*.132
                        box(wheel,Vector3(cos(a),sin(a),0)*.165,Vector3(.04,.026,.041),WOOD,a)
                for side in [-1,1]:
                    box(self,Vector3(.39+side*.186,-.375,-.852),Vector3(.016,.32,.026),WOOD)
                box(self,Vector3(.79,-.354,-.903),Vector3(.42,.053,.029),WOOD)
            ring(wheel,Vector3(0,0.009,0.047),0.027,0.002,SILVER,0.64)
            ring(wheel,Vector3(0,0.009,0.048),0.007,0.0015,SILVER,2.3)
            ring(wheel,Vector3(0,0.015,0.049),0.019,0.0015,SILVER,0.3)
            for side in [-1,1]:
                box(self,Vector3(-0.1+side*0.121,-0.279,-0.709),Vector3(0.162,0.021,0.021),RUBBER,side*0.27)
        elif not classic:
            for side in [-1,1]:
                shell(wheel,Vector3(side*0.098,0,0.023),Vector3(0.061,0.057,0.026),GUN)
                for k in [-1,0,1]:
                    box(wheel,Vector3(side*0.098,k*0.014,0.037),Vector3(0.033,0.009,0.006),BLACK)
                    box(wheel,Vector3(side*0.098,k*0.014,0.041),Vector3(0.011,0.002,0.002),CHROME)
            box(wheel,Vector3(0,0.164,0.013),Vector3(0.009,0.035,0.014),Color.hex(LIGHT[model]))
        if model!=1: ring(wheel,Vector3(0,0,0.032),0.025,0.002,trim,0.7)
        lever.position = Vector3(0.184 if digital else 0.24,-0.53,-0.705)
        box(lever,Vector3(0,0.052,0),Vector3(0.019,0.104,0.02),SILVER)
        oval(lever,Vector3(0,0.112,0),Vector3(0.072,0.078,0.068),BLUE if digital else BLACK)
    if digital:
        dash_pos = Vector3(0.26,-0.175,-1.15)
        shell(self,dash_pos-Vector3.BACK*0.06,Vector3(0.71,0.115,0.115),BLACK)
    else:
        radius = [0.097,0.088,0.101,0.0,0.0,0.074,0.093][model]
        var origin := Vector3(0,-0.233,-0.846) if bike else Vector3(-0.148,-0.216,-0.92)
        if model==1: origin=Vector3(-0.144,-0.215,-0.918)
        if not bike: shell(self,origin-Vector3.BACK*0.081,Vector3(0.27 if classic else 0.55,0.257,0.15),trim if classic else BLACK)
        for i in (1 if classic else 2):
            var p := origin+Vector3.RIGHT*(0.0 if classic else (i-0.5)*radius*2.27)
            dials.insert(i,p)
            oval(self,p,Vector3(radius*2,radius*2,0.025),BLACK)
            if model==1:
                ring(self,p,radius+.005,.0025,SILVER if style!=2 else RUBBER)
            ring(self,p,radius,0.006,CHROME if luxury or classic else GUN)
    if world==null:
        for center in dials:
            for i in 21:
                var a:=2.36+i*4.712/20
                box(self,center+Vector3(cos(a)*.072,sin(a)*.072,.015),Vector3(.011,.003,.003),CHROME,a)
            box(self,center+Vector3(-.025,-.014,.018),Vector3(.064,.004,.003),Color.CORAL,.51)
    elif not bike: fit_hands(0.177 if truck else 0.164)
    for part in [self,wheel,lever]: batch(part)

func vents(center:Vector3,width:float,vertical:=false) -> void:
    var frame := Vector3(width,0.071,0.024)
    if vertical: frame=Vector3(0.061,width,0.024)
    shell(self,center,frame,BLACK)
    for i in 4:
        var offset := (i-1.5)*0.013
        var p := Vector3(offset,0,0) if vertical else Vector3(0,offset,0)
        var slat := Vector3(0.005,width*0.85,0.008) if vertical else Vector3(width*0.85,0.005,0.008)
        box(self,center+p+Vector3.BACK*0.014,slat,GUN)

func knob(p:Vector3,r:float) -> void:
    oval(self,p,Vector3(r*2,r*2,r),BLACK)
    mesh_part(self,preload("res://assets/cabin/bezel.obj"),p,SILVER).scale=Vector3.ONE*r
    box(self,p+Vector3(0,r*0.55,r*0.51),Vector3(0.004,r*0.48,0.004),CHROME)

func console(trim:Color) -> void:
    var stack := [0.29,0.39,0.39,0.306,0,0,0.32][model] as float
    screen_pos = Vector3(stack,-0.288,-0.83)
    match model:
        0:
            # Exposed steel, chrome bezels, pull switches and passenger grab rail.
            shell(self,Vector3(0.36,-0.32,-0.94),Vector3(0.69,0.235,0.074),trim)
            for i in 3:
                var p := Vector3(0.178+i*0.124,-0.273,-0.887)
                dials.append(p)
                oval(self,p,Vector3(0.109,0.109,0.025),BLACK)
                ring(self,p,0.055,0.004,CHROME)
            for i in 6: knob(Vector3(0.142+0.066*i,-0.38,-0.885),0.019)
            for x in [0.53,0.88]:
                box(self,Vector3(x,-0.265,-0.88),Vector3(0.031,0.031,0.14),GUN)
            box(self,Vector3(0.705,-0.265,-0.81),Vector3(0.38,0.035,0.034),BLACK)
            box(self,Vector3(0.29,0.17,-1.08),Vector3(0.029,0.88,0.035),trim)
        1:
            # Recessed glovebox, padded grab handle and outer louvre.
            shell(self,Vector3(.796,-.466,-.926),Vector3(.404,.178,.036),BLACK)
            shell(self,Vector3(.796,-.465,-.91),Vector3(.393,.166,.029),Color("#755337") if style==0 else RUBBER)
            box(self,Vector3(.796,-.408,-.89),Vector3(.103,.026,.016),BLACK)
            box(self,Vector3(.796,-.402,-.88),Vector3(.086,.009,.007),SILVER)
            for x in [.633,.93]:
                box(self,Vector3(x,-.321,-.877),Vector3(.036,.042,.115),BLACK)
            shell(self,Vector3(.781,-.321,-.824),Vector3(.331,.043,.043),Color("#302923"))
            vents(Vector3(.949,-.27,-.904),.119)
            # Twin vents, inclinometer pod and three sliding heater controls.
            shell(self,Vector3(stack,-0.37,-0.94),Vector3(0.39,0.41,0.15),RUBBER)
            screen_pos=Vector3(stack,-0.147,-1.0)
            shell(self,screen_pos-Vector3.BACK*0.065,Vector3(0.328,0.132,0.124),GUN)
            for i in [-1,1]:
                vents(Vector3(stack+i*0.089,-0.258,-0.848),0.166)
                ring(self,screen_pos+Vector3.RIGHT*i*0.078,0.055,0.003,SILVER)
            for i in 3:
                var p := Vector3(stack,-0.328-i*0.036,-0.851)
                box(self,p,Vector3(0.29,0.014,0.02),BLACK)
                box(self,p+Vector3(0.075*(i-1),0,0.018),Vector3(0.03,0.025,0.026),SILVER)
            if style==2:
                expedition_console(stack)
                return
            # Cassette deck, amber tuner, presets and heater scale.
            shell(self,Vector3(stack,-0.477,-0.85),Vector3(0.34,0.097,0.035),BLACK)
            box(self,Vector3(stack,-0.453,-0.831),Vector3(0.196,0.013,0.008),GUN)
            box(self,Vector3(stack,-0.477,-0.829),Vector3(0.182,0.017,0.008),Color("#ca8642"))
            for side in [-1,1]:
                knob(Vector3(stack+side*0.134,-0.473,-0.818),0.027)
                box(self,Vector3(stack+side*0.068,-0.312,-0.833),Vector3(0.13,0.005,0.004),Color("#86bbe4") if side<0 else Color("#e65c40"))
            for i in 6:
                var preset:=Vector3(stack-0.085+0.034*i,-0.504,-0.826)
                box(self,preset,Vector3(0.029,0.018,0.012),GUN)
                box(self,preset+Vector3.BACK*0.007,Vector3(0.009,0.002,0.002),SILVER)
        2:
            # Wood bezel, inset navigation and dual climate knobs.
            shell(self,Vector3(stack,-0.355,-0.93),Vector3(0.445,0.44,0.151),trim,0.11)
            screen_pos.y=-0.258
            shell(self,screen_pos-Vector3.BACK*0.018,Vector3(0.29,0.187,0.035),BLACK)
            for i in [-1,1]:
                vents(Vector3(stack+i*0.177,-0.26,-0.835),0.178,true)
                knob(Vector3(stack+i*0.134,-0.406,-0.832),0.037)
                for j in 3: box(wheel,Vector3(i*0.096,0.037-j*0.022,0.033),Vector3(0.04,0.015,0.009),GUN)
            for i in 4: box(self,Vector3(stack+(i-1.5)*0.043,-0.404,-0.833),Vector3(0.038,0.031,0.02),RUBBER)
        3:
            # High central display, vertical air outlets and dash-mounted shifter.
            shell(self,Vector3(stack,-0.378,-0.932),Vector3(0.451,0.417,0.15),RUBBER,0.16)
            shell(self,screen_pos-Vector3.BACK*0.025,Vector3(0.29,0.176,0.05),BLACK)
            for side in [-1,1]:
                vents(Vector3(stack+side*0.193,-0.298,-0.846),0.222,true)
                for j in 3:
                    box(self,Vector3(stack+side*0.144,-0.235-j*0.048,-0.828),Vector3(0.026,0.041,0.019),SILVER)
            box(self,Vector3(stack,-0.407,-0.844),Vector3(0.24,0.011,0.024),BLACK)
            for i in 5: box(self,Vector3(stack+(i-2)*0.049,-0.445,-0.84),Vector3(0.043,0.022,0.02),GUN)
        6:
            # Cab-over utility shelf and compact trip computer.
            shell(self,Vector3(stack,-0.36,-0.934),Vector3(0.328,0.391,0.148),trim)
            vents(Vector3(stack,-0.207,-0.849),0.291)
            shell(self,screen_pos-Vector3.BACK*0.014,Vector3(0.265,0.075,0.03),BLACK)
            for i in 3: knob(Vector3(stack+(i-1)*0.094,-0.389,-0.841),0.032)
            shell(self,Vector3(0.726,-0.312,-0.932),Vector3(0.428,0.121,0.038),BLACK)
            box(self,Vector3(0.72,-0.372,-0.85),Vector3(0.445,0.031,0.19),GUN)
            box(self,Vector3(0.72,-0.351,-0.766),Vector3(0.445,0.033,0.022),SILVER)

func expedition_console(stack:float) -> void:
    # Navigation unit, radio face, microphone and coiled lead.
    shell(self,Vector3(stack,-.486,-.846),Vector3(.346,.154,.049),BLACK)
    box(self,Vector3(stack,-.486,-.819),Vector3(.28,.122,.008),Color("#253c3c"))
    for i in 4:
        box(self,Vector3(stack-.119+.08*i,-.583,-.849),Vector3(.059,.031,.022),BLACK)
        box(self,Vector3(stack-.119+.08*i,-.58,-.836),Vector3(.027,.006,.004),Color("#e49736"))
    shell(self,Vector3(.748,-.438,-.864),Vector3(.27,.109,.081),BLACK)
    box(self,Vector3(.748,-.432,-.82),Vector3(.129,.042,.01),Color("#d49442"))
    for x in [.647,.851]: knob(Vector3(x,-.437,-.813),.022)
    shell(self,Vector3(.94,-.446,-.845),Vector3(.076,.117,.062),GUN)
    for i in 5: box(self,Vector3(.94,-.411-.01*i,-.812),Vector3(.052,.004,.006),BLACK)
    for i in 36:
        var t:=i/35.
        box(self,Vector3(.94-.263*t,-.497-.134*sin(t*PI),-.836+.006*cos(i*PI)),Vector3(.014,.021,.015),BLACK)
    if world==null:
        for i in 5:
            box(self,Vector3(stack-.1+i*.05,-.486+.024*sin(i*1.6),-.811),Vector3(.059,.008,.004),CYAN,.48*cos(i*1.6))

func dial_values() -> Array:
    var speed:float = car.linear_velocity.length()*3.6
    var rpm:float = car.motor.rpm
    var fuel:float = car.condition.fuel/car.condition.CAPACITY*100
    var temp:float = car.condition.temperature
    match model:
        0: return [[speed,160,"km/h"],[fuel,100,"FUEL"],[temp,120,"°C"],[car.condition.health,100,"COND"]]
        1: return [[rpm,6000,"rpm"],[speed,200,"km/h"]]
        2: return [[rpm,8000,"rpm"],[speed,240,"km/h"]]
        5: return [[speed,160,"km/h"],[rpm,10000,"rpm"]]
        6: return [[speed,160,"km/h"],[rpm,6000,"rpm"]]
    return []

func draw_panel() -> void:
    if active and absf(view.yaw)<0.6: draw_fracture()
    if not active or absf(view.yaw)>1.24: return
    var light := Color.hex(LIGHT[model])
    var gear := str(car.transmission.selector if car.transmission.automatic else car.motor.gear)
    var readings := dial_values()
    for i in dials.size():
        var p := dials[i]
        if not on_panel(p): continue
        var center:=Vector2.ZERO
        var small:=model==0 and i>0
        var r:=26.0 if small else 48.0
        overlay.draw_set_transform_matrix(panel_frame(p,(0.055 if small else radius)/r))
        var value:float = readings[i][0]
        var limit:float = readings[i][1]
        var unit:String = readings[i][2]
        var count := 8 if small else 20
        if model==1:
            overlay.draw_circle(center,r,Color("#141719"))
            overlay.draw_arc(center,r,0,TAU,56,Color("#766957"),2,true)
            overlay.draw_arc(center,r,-2.85,-.42,28,Color("#cabb9f"),1.5,true)
            overlay.draw_arc(center,r*.89,2.36,7.072,48,Color("#473a2a"),4,true)
            if unit=="rpm":
                overlay.draw_arc(center,r*.89,6.13,7.072,12,Color("#993523"),4,true)
            if i==0:
                overlay.draw_rect(Rect2(-31,r*.76-7,62,14),Color("#060907"))
        if model==2: overlay.draw_arc(center,r*0.93,2.36,7.07,40,Color("#7fb4ec"),3,true)
        for tick in count+1:
            var dir := Vector2.RIGHT.rotated(2.36+tick*4.712/count)
            var ink := Color.CORAL if unit=="rpm" and tick>=count*0.8 else light
            overlay.draw_line(center+dir*r*(0.72 if tick%5==0 else 0.84),center+dir*r*0.93,ink,2,true)
            if not small and tick%5==0:
                draw_text(center+dir*r*0.55,str(roundi(tick*limit/(20 if unit!="rpm" else 20000))),36,10,light)
        var needle := Vector2.RIGHT.rotated(2.36+4.712*clampf(value/limit,0,1))
        overlay.draw_line(center,center+needle*r*0.76,Color("#ff902c") if model==1 else Color.CORAL,3,true)
        if model==1:
            overlay.draw_line(center-needle*9,center+needle*5,Color("#ff902c"),3,true)
            overlay.draw_circle(center,5,Color("#373433"))
        overlay.draw_circle(center,3,SILVER)
        if i==0 and not small and r>=30:
            draw_text(center+Vector2.DOWN*r*0.76,car.condition.trip_display(),68,10,CHROME)
        draw_text(center+Vector2.DOWN*r*0.49,"×1000" if unit=="rpm" else unit,58,10,light)
    overlay.draw_set_transform_matrix(Transform2D.IDENTITY)
    if model==0:
        if on_panel(dials[0]): draw_alerts(dials[0]+Vector3.UP*0.112,0.0018)
        return
    if model==3 and not view.is_position_behind(to_global(dash_pos)):
        overlay.draw_set_transform_matrix(panel_frame(dash_pos,0.3/126))
        draw_text(Vector2(-93,0),gear,36,16,CHROME)
        draw_text(Vector2(-36,0),"%d"%roundi(car.linear_velocity.length()*3.6),82,32,light)
        draw_text(Vector2(10,5),"km/h",48,12,light)
        for j in 10:
            overlay.draw_rect(Rect2(42+j*7,-6,5,12),light if j<roundi(car.condition.fuel/car.condition.CAPACITY*10) else GUN)
        overlay.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
    if not on_panel(screen_pos): return
    var dy:=24 if model==5 else (33 if model==6 else 54)
    draw_alerts(screen_pos+Vector3.DOWN*dy*0.1/53,0.1/53)
    overlay.draw_set_transform_matrix(panel_frame(screen_pos,0.1/53))
    if model==1 and style==2:
        var gps_point:=Vector3(.39,-.486,-.81)
        if on_panel(gps_point):
            overlay.draw_set_transform_matrix(panel_frame(gps_point,.00172))
            if world.gps: draw_route(light)
            else: draw_text(Vector2.ZERO,"GPS",80,15,CYAN)
        overlay.draw_set_transform_matrix(panel_frame(screen_pos,.1/53))
    elif world.gps and model!=5:
        draw_route(light)
        overlay.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
        return
    match model:
        1:
            for side in [-1,1]:
                var angle:float = car.global_rotation.z if side<0 else car.global_rotation.x
                var c := Vector2(41*side,0)
                var line := Vector2.RIGHT.rotated(-angle)*22
                overlay.draw_circle(c,26,BLACK)
                for mark in range(-60,61,15):
                    var axis:=Vector2.RIGHT.rotated(deg_to_rad(mark))
                    for edge in [-1,1]:
                        overlay.draw_line(c+axis*edge*22,c+axis*edge*25,Color.CORAL if abs(mark)>=45 else SILVER,1,true)
                overlay.draw_circle(c,3,light)
                overlay.draw_line(c-line,c+line,light,2,true)
                draw_text(c+Vector2.UP*12,"ROLL" if side<0 else "PITCH",48,9,CHROME)
                draw_text(c+Vector2.DOWN*12,"%d°"%roundi(rad_to_deg(angle)),48,11,light)
        2: draw_route(light)
        3:
            draw_text(Vector2(0,-20),car.condition.economy_display(),120,12,CHROME)
            for j in 12:
                overlay.draw_rect(Rect2(-57+j*10,-5,7,11),light if j<roundi(absf(car.motor.throttle)*12) else GUN)
            draw_text(Vector2(0,22),"%d rpm"%car.motor.rpm,120,13,light)
        5: draw_text(Vector2.ZERO,"%s   %.1f L"%[gear,car.condition.fuel],96,13,light)
        6: draw_text(Vector2.ZERO,"%s  %.1f L  %d°C"%[gear,car.condition.fuel,car.condition.temperature],133,14,light)
    overlay.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func _unhandled_input(_event:InputEvent) -> void:
    pass

func _process(delta:float) -> void:
    var idx:int = world.career.data.model
    active = idx!=4 and view.current and view.mode==1
    visible = active
    overlay.visible = active
    if not active: return
    position.x = 0.43
    var desired:int=world.household.s.lc_cabin if idx==1 else 0
    if model!=idx or style!=desired:
        style=desired
        model=idx
        assemble()
    car.get_node("Cockpit").hide()
    wheel.rotation.z = lerpf(wheel.rotation.z,car.steering*(0.35 if model==5 else 5.22),1-exp(-delta*13))
    update_hands(delta)
    var gear:int=car.motor.gear
    var gate:=Vector2.ZERO
    if car.transmission.automatic:
        gate.y=-0.29+car.transmission.ranges().find(car.transmission.selector)*0.117
    elif gear!=0:
        gate=Vector2(-0.24 if gear<0 else (0.17 if gear<=2 else -0.045),-0.19 if gear>0 and gear%2 else 0.19)
    lever.rotation.z=lerpf(lever.rotation.z,gate.x,1-exp(-delta*12))
    lever.rotation.x=lerpf(lever.rotation.x,gate.y,1-exp(-delta*12))
    overlay.queue_redraw()

func draw_route(light:Color) -> void:
    var delta_pos:Vector2 = world.map.destination-Vector2(car.position.x,car.position.z)
    var front:Vector3 = car.global_basis.z
    var angle := Vector2(front.x,front.z).angle_to(delta_pos)
    var dir := Vector2.UP.rotated(angle)
    overlay.draw_circle(Vector2(-38,0),25,GUN)
    overlay.draw_colored_polygon([Vector2(-38,0)+dir*21,Vector2(-38,0)-dir*13+dir.orthogonal()*11,Vector2(-38,0)-dir*13-dir.orthogonal()*11],CYAN)
    draw_text(Vector2(26,-10),world.map.place_label(world.map.title),83,13,CHROME)
    draw_text(Vector2(26,10),"%d m"%delta_pos.length(),83,14,light)
