extends "res://scripts/vehicles/prius_cabin.gd"

const TRIM := [0x535f4aff,0x705140ff,0x87462bff,0x87949fff,0,0xa82125ff,0x546173ff]
const LIGHT := [0xffe7aeff,0xa5e399ff,0xffc989ff,0x82ffd6ff,0,0xffbc62ff,0x87d8ffff]
var model := -1
var dials: Array[Vector3] = []
var radius := 0.095

func assemble() -> void:
    for child in get_children(): child.free()
    dials.clear()
    var trim := Color.hex(TRIM[model])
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
        var dash := trim if classic else GUN
        shell(self,Vector3(0.19,top-0.25,-1.16),Vector3(2.12,0.5,0.43),dash)
        box(self,Vector3(0.19,-0.34,-0.934),Vector3(2.06,0.057 if luxury else 0.027,0.027),trim)
        for side in [-1,1]:
            var pillar := box(self,Vector3(0.18+side*0.94,0.07,-0.88),Vector3(0.09,1.4,0.12),dash,side*(-0.09 if truck or classic else -0.36))
            pillar.rotation.x = 0.12 if truck else 0.46
            shell(self,Vector3(0.18+side*0.92,-0.49,-0.46),Vector3(0.21,0.59,1.08),RUBBER)
            box(self,Vector3(0.18+side*0.81,-0.31,-0.47),Vector3(0.045,0.042,0.67),trim)
        if truck:
            box(self,Vector3(0.69,-0.215,-0.92),Vector3(0.59,0.065,0.2),RUBBER)
            box(self,Vector3(-0.74,0.06,-0.85),Vector3(0.035,0.3,0.04),SILVER)
        var stack := 0.32 if truck else 0.395
        screen_pos = Vector3(stack,-0.296,-0.834)
        shell(self,Vector3(stack,-0.38,-0.94),Vector3(0.37,0.42,0.15),trim)
        shell(self,screen_pos-Vector3.BACK*0.02,Vector3(0.278,0.106 if classic else 0.15,0.04),BLACK)
        for side in [-1,1]:
            for i in 4:
                box(self,Vector3(stack+side*0.08,-0.215+i*0.012,-0.851),Vector3(0.145,0.006,0.028),BLACK)
        for i in 3:
            var p := Vector3(stack+(i-1)*0.101,-0.424,-0.843)
            oval(self,p,Vector3(0.068,0.068,0.035),BLACK)
            ring(self,p+Vector3.BACK*0.008,0.033,0.003,SILVER)
            box(self,p+Vector3(0,0.017,0.019),Vector3(0.004,0.012,0.004),CHROME)
        wheel.position = Vector3(-0.135,-0.344,-0.66)
        ring(wheel,Vector3.ZERO,0.177 if truck else 0.164,0.011 if classic else 0.019,BLACK)
        var count := [2,4,4,3,0,0,3][model] as int
        for i in count:
            var angle := TAU*i/count+(PI/4 if count==4 else PI/6 if count==3 else 0.0)
            box(wheel,Vector3(cos(angle),sin(angle),0)*0.092,Vector3(0.159,0.022 if classic else 0.046,0.03),SILVER if digital or luxury else RUBBER,angle)
        shell(wheel,Vector3.ZERO,Vector3(0.102 if classic else 0.16,0.108,0.058),BLACK)
        ring(wheel,Vector3(0,0,0.032),0.025,0.002,trim,0.7)
        lever.position = Vector3(0.184 if digital else 0.24,-0.53,-0.705)
        box(lever,Vector3(0,0.052,0),Vector3(0.019,0.104,0.02),SILVER)
        oval(lever,Vector3(0,0.112,0),Vector3(0.072,0.078,0.068),BLUE if digital else BLACK)
    if digital:
        dash_pos = Vector3(0.26,-0.175,-1.15)
        shell(self,dash_pos-Vector3.BACK*0.06,Vector3(0.71,0.115,0.115),BLACK)
    else:
        radius = 0.074 if bike else 0.092
        var origin := Vector3(0,-0.233,-0.846) if bike else Vector3(-0.148,-0.216,-0.92)
        if not bike: shell(self,origin-Vector3.BACK*0.081,Vector3(0.55,0.257,0.15),trim if classic else BLACK)
        for i in (1 if classic else 2):
            var p := origin+Vector3.RIGHT*(0.0 if classic else (i-0.5)*radius*2.27)
            dials.append(p)
            oval(self,p,Vector3(radius*2,radius*2,0.025),BLACK)
            ring(self,p,radius,0.006,CHROME if luxury or classic else GUN)
    for part in [self,wheel,lever]: batch(part)

func draw_panel() -> void:
    if not active: return
    var light := Color.hex(LIGHT[model])
    var speed:float = car.linear_velocity.length()*3.6
    var gear:String = str(car.transmission.selector if car.transmission.automatic else car.motor.gear)
    for i in dials.size():
        var p := dials[i]
        if view.is_position_behind(to_global(p)): continue
        var center := project(p)
        var r := center.distance_to(project(p+Vector3.RIGHT*radius))
        if r>150 or r<10: continue
        var value:float = speed if i==0 else car.motor.rpm
        var limit := 160.0 if i==0 else 6000.0
        for tick in 21:
            var dir := Vector2.RIGHT.rotated(2.36+tick*0.2356)
            overlay.draw_line(center+dir*r*(0.72 if tick%5==0 else 0.84),center+dir*r*0.93,light,2)
            if tick%5==0:
                draw_text(center+dir*r*0.55,str(roundi(tick*limit/(20 if i==0 else 20000))),36,10,light)
        var needle := Vector2.RIGHT.rotated(2.36+4.712*clampf(value/limit,0,1))
        overlay.draw_line(center,center+needle*r*0.76,Color.CORAL,3)
        overlay.draw_circle(center,4,SILVER)
        draw_text(center+Vector2.DOWN*r*0.49,"km/h" if i==0 else "×1000",58,10,light)
    if model==3 and not view.is_position_behind(to_global(dash_pos)):
        draw_text(project(dash_pos),"%s    %03d km/h     %.1f L"%[gear,speed,car.condition.fuel],300,20,light)
    if model!=5 and not view.is_position_behind(to_global(screen_pos)):
        var at := project(screen_pos)
        draw_text(at+Vector2.UP*11,world.career.FLEET[model],148,14,CHROME)
        draw_text(at+Vector2.DOWN*11,"%s   %.1f L   %d°C"%[gear,car.condition.fuel,car.condition.temperature],155,13,light)

func _unhandled_input(_event:InputEvent) -> void:
    pass

func _process(delta:float) -> void:
    var idx:int = world.career.data.model
    active = idx!=4 and view.current and view.mode==1
    visible = active
    overlay.visible = active
    if not active: return
    position.x = 0.43
    if model!=idx:
        model=idx
        assemble()
    car.get_node("Cockpit").hide()
    wheel.rotation.z = lerpf(wheel.rotation.z,car.steering*(0.35 if model==5 else 5.22),1-exp(-delta*13))
    lever.rotation.z = lerpf(lever.rotation.z,car.motor.gear*0.065,1-exp(-delta*10))
    overlay.queue_redraw()
