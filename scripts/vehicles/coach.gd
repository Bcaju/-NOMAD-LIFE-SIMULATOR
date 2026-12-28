extends "res://scripts/vehicles/expedition.gd"

# Dimensions in shared chassis space. Each shell is batched into one draw.
var van := false
var canvas := false
var lip := 0.0
const CLOTH := Color("#393c42")
const AMBER := Color("#ff871c")

var bonnet_faces: Array = []

func assemble(vehicle,idx:int,scene) -> void:
    home=scene
    car=vehicle
    van=idx==6
    canvas=idx==0
    shader.shader=preload("res://scripts/vehicles/expedition.gdshader")
    begin()
    lower()
    configure_glass()
    glazing()
    if van: flatbed()
    elif canvas: field()
    else: wagon()
    if not van: engine_bay()
    finish(self,"Coachwork")
    var key:="Boot" if van else "Hood"
    var hinge:=Node3D.new()
    hinge.name=key
    hinge.position=Vector3(0,0.35,-2.54) if van else Vector3(0,0.81,1.105 if canvas else 1.32)
    panels[key]=hinge
    add_child(hinge)
    begin()
    if van: tailgate()
    else:
        for row in bonnet_faces:
            face(row[0],row[1],row[2],row[3],Y,Color.WHITE,BODY)
            face(row[0],row[1],row[2],row[3],-Y,INK)
        bonnet_faces.clear()
        if canvas:
            for i in 5: tube(Vector3((i-2)*0.228,0.818,1.164),Vector3((i-2)*0.228,0.741,1.962),0.012,Color.WHITE,BODY)
    finish(hinge,"Panel",hinge.position)
    contact.free()

func _process(_delta:float) -> void:
    if not is_visible_in_tree(): return
    if van: panels.Boot.rotation.x=-home.garage.panels.Boot.rotation.x*1.25
    else: panels.Hood.rotation.x=home.garage.panels.Hood.rotation.x
    shader.set_shader_parameter("daylight",smoothstep(0.18,0.32,minf(home.sun_time,1.0-home.sun_time)))
    shader.set_shader_parameter("impact",car.transmission.damage*0.01)
    shader.set_shader_parameter("lamps",float(car.headlights)+0.5*float(car.high_beam))
    shader.set_shader_parameter("braking",float(car.brake>0.5))
    var blink:int=car.indicator if Time.get_ticks_msec()%1000<500 else 0
    shader.set_shader_parameter("turn_left",float(blink in [1,3]))
    shader.set_shader_parameter("turn_right",float(blink in [2,3]))

func lower() -> void:
    var rear:=0.30 if van else (-2.14 if canvas else -2.33)
    lip=2.30 if van else (2.10 if canvas else 2.33)
    var top:=0.98 if van else 0.79
    box(Vector3(0,0.05,0),Vector3(1.51,0.29,4.13),INK)
    for s in [-1,1]:
        var side:Vector3=X*s
        var prev:=[]
        for i in 145:
            var z:=lerpf(rear,lip,i/144.0)
            var d:=absf(absf(z)-1.35)
            var arch:=sqrt(maxf(0,1-pow(d/0.52,4 if canvas else 2)))*0.5
            var base:=-0.055+arch
            var flare:=1.0-smoothstep(0.46,0.71,d)
            var w:=1.0+0.085*flare-0.17*pow(absf(2*(z-rear)/(lip-rear)-1),16)
            var row:=[]
            for t in [0.0,0.09,0.45,0.76,0.90,0.97,1.0]:
                row.append(Vector3(s*(w+0.034*sin(t*PI)-0.097*pow(t,8)),lerpf(base,top,t)-0.085*smoothstep(lip-0.85,lip,z)*t,z))
            row.append(Vector3(0,top+0.032-0.085*smoothstep(lip-0.85,lip,z),z))
            if i>0:
                for j in 7:
                    if not van and j==6 and prev[j].z>=(1.105 if canvas else 1.32):
                        bonnet_faces.append([prev[j],prev[j+1],row[j+1],row[j]])
                        continue
                    face(prev[j],prev[j+1],row[j+1],row[j],side+Y*(2 if j>=5 else 0),Color.WHITE,BODY)
                face(prev[0],row[0],row[0]-side*0.32,prev[0]-side*0.32,-Y,INK)
                if d<0.56:
                    tube(prev[0],row[0],0.032 if canvas else 0.043,SILVER if van else RUBBER,CHROME if van else 0,6)
            if i==0 or i==144:
                for j in 6:
                    var a:Vector3=row[j]
                    var b:Vector3=row[j+1]
                    face(a,b,Vector3(0,b.y,z),Vector3(0,a.y,z),Z if i else -Z,Color.WHITE,BODY)
                face(row[6],row[7],Vector3(0,row[6].y,z),row[6],Z if i else -Z,Color.WHITE,BODY)
            prev=row
        soft(Vector3(s*0.82,0.34,rear-0.025),Vector3(0.185,0.38,0.11),0.04,Color.FIREBRICK,BRAKE)
        soft(Vector3(s*1.036,-0.054,0),Vector3(0.19,0.07,1.52),0.032,RUBBER)
    soft(Vector3(0,0.037,rear-0.06),Vector3(2,0.19,0.19),0.06,STEEL)

func glazing() -> void:
    var y:=0.963 if van else 0.775
    var h:=1.84 if van else (1.59 if canvas else 1.49)
    var front:=2.26 if van else (1.045 if canvas else 1.245)
    var top:=front-(0.49 if van else (0.24 if canvas else 0.656))
    var back:=0.38 if van else (-1.48 if canvas else -2.24)
    var roof_end:=0.39 if van else (-2.1 if canvas else -2.15)
    var tilt:=(top-front)/(h-y)
    var rot:=Basis(X,atan(tilt))
    var p:=Vector3(0,(h+y)*0.5,(front+top)*0.5)
    var height:=(h-y)*sqrt(1+tilt*tilt)
    lc_window(Vector3(-.975,y,front),Vector3(-.898,h,top),Vector3(.898,h,top),Vector3(.975,y,front))
    var trim:=Color("#474e38") if canvas else (Color("#374456") if van else Color("#79614e"))
    var seat_z:=.59 if van else -.06
    var dash_z:=front-.275
    soft(Vector3(0,y+.062,dash_z),Vector3(1.78,.145,.395),.043,trim)
    var hub:=Vector3(.456,y+.173,dash_z-.328)
    tube(hub,hub+Z*.215-Y*.084,.044,INK)
    oval(hub,Z,.19,.19,.014 if canvas else .022,RUBBER)
    tube(hub-X*.176,hub+X*.176,.016,INK)
    tube(hub,hub-Y*.174,.018,INK)
    soft(hub,Vector3(.154,.087,.053),.029,trim)
    for side in [-1,1]:
        var seat:=Vector3(side*.462,y+.085,seat_z)
        soft(seat,Vector3(.612,.492,.151),.072,trim)
        soft(seat+Y*(.306 if van else .283),Vector3(.313,.161,.14),.05,trim)
        if not van:
            soft(seat-Z*.95,Vector3(.645,.423,.152),.068,trim)
    if not canvas:
        tube(Vector3(0,h,top),Vector3(0,h-.14,top-.087),.014,INK)
        soft(Vector3(0,h-.14,top-.087),Vector3(.26,.073,.047),.016,INK)
    else:
        tube(Vector3(0,y,front),Vector3(0,h,top),.016,INK)
    var center:=(top+roof_end)*0.5
    var depth:=top-roof_end
    for i in 3:
        soft(Vector3(0,h+0.037*i,center),Vector3(1.856-i*0.116,depth+0.15-i*0.11,0.104),0.145,CLOTH if canvas else Color.WHITE,0 if canvas else BODY,Basis(X,PI/2))
    if not canvas:
        lc_window(Vector3(-.975,y,back),Vector3(-.898,h,back),Vector3(.898,h,back),Vector3(.975,y,back))
        if van:
            for i in range(-3,4):
                tube(Vector3(i*.226,y,back-.052),Vector3(i*.226,h,back-.052),.014,STEEL)
        else:
            for i in 7:
                tube(Vector3(-.886,y+.105+i*.077,back-.005),Vector3(.886,y+.105+i*.077,back-.005),.002,STEEL,0,5)
    for s in [-1,1]:
        var side:Vector3=X*s
        var a:=Vector3(s*0.975,y,front)
        var b:=Vector3(s*0.898,h,top)
        var c:=Vector3(b.x,h,back)
        var d:=Vector3(a.x,y,back)
        lc_window(a,b,c,d)
        tube(a,b,0.062,INK if canvas else Color.WHITE,0 if canvas else BODY)
        tube(b,c,0.038,INK)
        tube(d,a,0.035,INK)
        tube(c,d,0.066,Color.WHITE,BODY)
        for z in ([0.73] if van else ([-0.11] if canvas else [0.025,-1.085])):
            tube(Vector3(a.x,y,z),Vector3(b.x,h,z-0.11),0.046,INK)
            tube(Vector3(s*1.033,0.012,z),Vector3(s*1.027,0.742,z),0.006,INK)
        for z in ([0.61] if van else [0.165,-0.812]):
            soft(Vector3(s*1.055,0.644,z),Vector3(0.19,0.052,0.05),0.024,INK if canvas else SILVER,0 if canvas else CHROME,Basis(Y,PI/2))
        var m:=a+Vector3(s*0.185,0.169,-0.17)
        tube(a,m,0.031,INK)
        mirror_cap(m,Vector3(0.191 if canvas or van else 0.265,0.277 if van else 0.158,0.142),INK if canvas else Color.WHITE,0 if canvas else BODY)
        soft(m-Z*0.07,Vector3(0.169,0.124,0.023),0.029,SILVER,CHROME)
        var wiper:Vector3=p+rot.z*0.092-rot.y*(height/2-0.093)+X*s*0.406
        tube(wiper-X*0.306,wiper+X*0.304+rot.y*0.058,0.014,INK)

func emblem(p:Vector3) -> void:
    oval(p,Z,0.096,0.063,0.007,SILVER,CHROME)
    if van:
        for i in [-1,1]: tube(p+Vector3(i*0.035-0.023,-0.046,0),p+Vector3(i*0.035+0.023,0.046,0),0.008,SILVER,CHROME)
        tube(p-X*0.032,p+X*0.032,0.009,SILVER,CHROME)
    else:
        oval(p,Z,0.023,0.058,0.006,SILVER,CHROME)
        oval(p+Y*0.024,Z,0.072,0.024,0.006,SILVER,CHROME)

func field() -> void:
    soft(Vector3(0,1.177,-1.79),Vector3(1.964,0.948,0.739),0.14,CLOTH)
    for y in [0.345,0.57]:
        soft(Vector3(0,y,2.116),Vector3(0.888,0.164,0.045),0.065,INK)
        for i in 33:
            var p:=Vector3((i-16)*0.023,y,2.141)
            for s in [-1,1]: tube(p-Y*0.067,p+Vector3(s*0.053,0.067,0),0.003,STEEL,0,5)
    for s in [-1,1]:
        var p:=Vector3(s*0.664,0.491,2.12)
        tube(p,p+Z*0.069,0.161,INK,0,32)
        tube(p+Z*0.07,p+Z*0.079,0.133,SILVER,HEAD,32)
        oval(p+Z*0.081,Z,0.139,0.139,0.01,SILVER,CHROME)
        tube(p-Y*0.259,p-Y*0.259+Z*0.071,0.077,AMBER,7 if s<0 else 8)
        for i in 4: tube(Vector3(s*0.99,0.71,-1.5-i*0.169),Vector3(s*0.99,0.85,-1.5-i*0.169),0.012,INK)
    soft(Vector3(0,0.054,2.162),Vector3(2.13,0.141,0.223),0.043,RUBBER)
    tube(Vector3(0,0.71,-2.17),Vector3(0,0.71,-2.415),0.397,RUBBER,0,32)
    tube(Vector3(0,0.71,-2.415),Vector3(0,0.71,-2.435),0.224,STEEL,0,24)

func wagon() -> void:
    soft(Vector3(0,0.482,2.351),Vector3(1.102,0.442,0.109),0.107,SILVER,CHROME)
    soft(Vector3(0,0.482,2.406),Vector3(1.046,0.391,0.045),0.091,INK)
    for i in 5: box(Vector3(0,0.35+i*0.068,2.432),Vector3(0.981,0.021,0.018),STEEL)
    emblem(Vector3(0,0.49,2.455))
    soft(Vector3(0,0.099,2.32),Vector3(2.067,0.338,0.339),0.115,STEEL)
    soft(Vector3(0,0.099,2.49),Vector3(1.067,0.126,0.026),0.046,INK)
    for s in [-1,1]:
        var p:=Vector3(s*0.749,0.497,2.301)
        var rot:=Basis(Y,s*0.25)
        soft(p,Vector3(0.466,0.366,0.192),0.083,INK,0,rot)
        soft(p+rot.z*0.096,Vector3(0.439,0.321,0.025),0.067,SILVER,HEAD,rot)
        for i in [-1,1]: oval(p+rot.z*0.111+rot.x*i*0.094,rot.z,0.079,0.104,0.011,SILVER,CHROME)
        soft(Vector3(s*0.758,0.076,2.492),Vector3(0.234,0.123,0.029),0.035,WARM,FOG)
        box(Vector3(s*1.058,0.231,0),Vector3(0.029,0.102,1.708),SILVER,CHROME)
        pipe([Vector3(s*0.728,1.589,-1.995),Vector3(s*0.728,1.702,-1.778),Vector3(s*0.728,1.702,0.231),Vector3(s*0.728,1.589,0.436)],0.033,INK)

func flatbed() -> void:
    soft(Vector3(0,0.283,-1.105),Vector3(2.112,0.14,2.944),0.06,STEEL)
    soft(Vector3(0,0.142,2.292),Vector3(2.044,0.344,0.267),0.102,Color.WHITE,BODY)
    soft(Vector3(0,0.549,2.315),Vector3(1.281,0.385,0.118),0.122,Color.WHITE,BODY)
    emblem(Vector3(0,0.541,2.387))
    box(Vector3(0,0.083,2.431),Vector3(1.058,0.061,0.019),INK)
    for s in [-1,1]:
        var p:=Vector3(s*0.756,0.555,2.291)
        soft(p,Vector3(0.368,0.507,0.158),0.089,INK)
        soft(p+Z*0.078,Vector3(0.326,0.284,0.028),0.055,SILVER,HEAD)
        soft(p+Z*0.083+Y*0.187,Vector3(0.312,0.102,0.021),0.045,AMBER,7 if s<0 else 8)
        oval(p+Z*0.101,Z,0.106,0.104,0.012,SILVER,CHROME)
        tube(Vector3(s*0.71,0.13,2.423),Vector3(s*0.71,0.13,2.447),0.089,WARM,FOG,24)
        box(Vector3(s*1.016,0.518,-1.107),Vector3(0.073,0.389,2.916),Color.WHITE,BODY)
        for i in 4:
            box(Vector3(s*1.055,0.372+0.102*i,-1.107),Vector3(0.023,0.026,2.906),SILVER if i==3 else STEEL,CHROME if i==3 else 0)
        for i in 5: box(Vector3(s*1.074,0.377,-2.404+i*0.64),Vector3(0.032,0.104,0.056),INK)
        soft(Vector3(s*0.826,0.161,-2.58),Vector3(0.273,0.104,0.053),0.019,Color.FIREBRICK,BRAKE)

func tailgate() -> void:
    for y in [0.4,0.51,0.62]:
        box(Vector3(0,y,-2.587),Vector3(1.89,0.029,0.023),Color.WHITE,BODY)
    for side in [-1,1]:
        tube(Vector3(side*0.55,0.35,-2.581),Vector3(side*0.79,0.35,-2.581),0.031,STEEL)
        box(Vector3(side*0.94,0.59,-2.61),Vector3(0.055,0.14,0.043),SILVER,CHROME)
    box(Vector3(0,0.514,-2.54),Vector3(2.041,0.394,0.079),Color.WHITE,BODY)

func engine_bay() -> void:
    var z:=1.61 if canvas else 1.83
    box(Vector3(0,0.37,z),Vector3(1.77,0.07,1.1),INK)
    box(Vector3(0,0.51,z),Vector3(0.68,0.28,0.68),STEEL)
    box(Vector3(0,0.66,z),Vector3(0.57,0.064,0.61),INK)
    for i in (4 if canvas else 8):
        box(Vector3(0,0.699,z-0.24+i*(0.15 if canvas else 0.067)),Vector3(0.49,0.016,0.023),STEEL)
    box(Vector3(-0.57,0.53,z-0.1),Vector3(0.32,0.24,0.35),INK)
    box(Vector3(-0.67,0.665,z),Vector3(0.065,0.034,0.065),Color.FIREBRICK)
    tube(Vector3(0.57,0.44,z),Vector3(0.57,0.65,z),0.154,RUBBER)
    pipe([Vector3(0.57,0.6,z),Vector3(0.41,0.61,z+0.14),Vector3(0.28,0.61,z+0.14)],0.056,RUBBER)
