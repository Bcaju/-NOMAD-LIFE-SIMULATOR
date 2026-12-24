extends Control

var world
var phase := 0.0
var sweeping := false
var wet := false

func setup(scene) -> void:
    world=scene
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    mouse_filter=MOUSE_FILTER_IGNORE

func _process(dt:float) -> void:
    var cam = world.vehicle.get_node("Camera")
    var enabled:bool=cam.current and cam.mode==1 and world.career.data.model!=5 and absf(cam.yaw)<0.75
    wet=world.life.weather() in [1,3]
    sweeping=enabled and (Settings.values.wipers==2 or (wet and Settings.values.wipers==0))
    visible=enabled and (wet or sweeping or phase>0)
    if not enabled: phase=0
    if not visible: return
    if sweeping or phase>0:
        phase+=dt*0.78
        if phase>=1: phase=0
    queue_redraw()

func _draw() -> void:
    var stroke := (1-cos(phase*TAU))*0.5
    var pivot := Vector2(size.x*0.44,size.y*0.565)
    var arm := Vector2.LEFT.rotated(stroke*1.67)
    if wet:
        var t := Time.get_ticks_msec()*0.00013
        for i in (24 if Settings.values.performance_mode else 72):
            var p:=Vector2(fposmod(i*0.618,1.0)*size.x,(0.08+fposmod(i*0.39+t,0.45))*size.y)
            if sweeping and p.x>size.x*0.11 and p.x<size.x*0.82 and p.y>size.y*0.15: continue
            draw_line(p,p+Vector2(-1,5),Color(0.79,0.9,1,0.5),1.6)
    if not sweeping and phase<=0: return
    for offset in [0.0,0.351]:
        var root:Vector2 = pivot+Vector2.RIGHT*offset*size.x
        var mid := root+arm*size.y*0.255
        var blade := arm.rotated(0.16)*size.y*0.229
        draw_line(root,mid,Color("#1e262c"),4,true)
        draw_line(mid-blade,mid+blade,Color("#10161a"),6,true)
        draw_line(mid-blade,mid+blade,Color("#48505a"),2,true)
