extends Control

var world
var phase := 0.0
var sweeping := false
var wet := false

func setup(scene) -> void:
    world=scene
    rng.seed=102
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    mouse_filter=MOUSE_FILTER_IGNORE

var snow:=false
var beads:=PackedVector2Array()
var delay:=PackedFloat32Array()
var rng:=RandomNumberGenerator.new()

func blade_crosses(p:Vector2,from:float,to:float) -> bool:
    for x in [.44,.791]:
        var d:=p-Vector2(size.x*x,size.y*.565)
        if d.length()<size.y*.06 or d.length()>size.y*.48: continue
        var angle:=Vector2.LEFT.angle_to(d)
        if angle>=minf(from,to)*1.67-.065 and angle<=maxf(from,to)*1.67+.095: return true
    return false

func _process(dt:float) -> void:
    var cam = world.vehicle.get_node("Camera")
    var enabled:bool=cam.current and cam.mode==1 and world.career.data.model!=5 and absf(cam.yaw)<0.75
    var kind:int=world.life.weather()
    wet=kind in [1,3]
    snow=kind==3
    sweeping=enabled and (Settings.values.wipers==2 or (wet and Settings.values.wipers==0))
    visible=enabled and (wet or sweeping or phase>0)
    if not enabled: phase=0
    if not wet:
        beads.clear()
        delay.clear()
    if not visible: return
    var start:=phase
    var speed:=1.12 if world.storm else (.65 if snow else .88)
    if sweeping or phase>0:
        phase+=dt*speed
        if phase>=1: phase=fposmod(phase,1.) if sweeping else 0.
    if wet:
        var count:=26 if Settings.values.performance_mode else 108
        while beads.size()<count:
            beads.append(Vector2(rng.randf_range(.07,.93),rng.randf_range(.085,.51)))
            delay.append(0.)
        var a:=(1.-cos(start*TAU))*.5
        var b:=(1.-cos(phase*TAU))*.5
        for i in count:
            delay[i]=maxf(0.,delay[i]-dt)
            if delay[i]>0.: continue
            var p:=beads[i]
            p.y+=dt*(.013 if snow else .025+.017*(i%6))
            if p.y>.52:
                p=Vector2(rng.randf_range(.07,.93),.085)
            if (sweeping or start>0.) and blade_crosses(p*size,a,b):
                delay[i]=rng.randf_range(.26,.95)
                p=Vector2(rng.randf_range(.07,.93),rng.randf_range(.085,.49))
            beads[i]=p
    queue_redraw()

func _draw() -> void:
    var stroke := (1-cos(phase*TAU))*0.5
    var pivot := Vector2(size.x*0.44,size.y*0.565)
    var arm := Vector2.LEFT.rotated(stroke*1.67)
    for i in mini(beads.size(),26 if Settings.values.performance_mode else 108):
        if delay[i]>0.: continue
        var p:=beads[i]*size
        var r:=1.1+.42*(i%4)
        if snow:
            draw_circle(p,r*1.45,Color(.94,.97,1,.7))
        else:
            draw_line(p-Vector2(0,r*2.),p,Color(.65,.81,.95,.27),r)
            draw_circle(p,r,Color(.13,.24,.34,.49))
            draw_circle(p-Vector2(.35,.45)*r,r*.5,Color(.89,.97,1,.8))
    if not sweeping and phase<=0: return
    for offset in [0.0,0.351]:
        var root:Vector2 = pivot+Vector2.RIGHT*offset*size.x
        var mid := root+arm*size.y*0.26
        var blade := arm*size.y*0.215
        draw_line(root,mid,Color("#1e262c"),4,true)
        draw_line(mid-blade,mid+blade,Color("#10161a"),6,true)
        draw_line(mid-blade,mid+blade,Color("#48505a"),2,true)
