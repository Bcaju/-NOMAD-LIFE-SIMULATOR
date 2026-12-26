extends AudioStreamPlayer3D

# Fleet order follows Career.FLEET. Keep shared streams out of per-frame mixing.
const NAMES := ["uaz","lc80","lc100","p20","p30","steppe","porter"]
const PITCH := [1.04,0.86,0.73,1.22,1.37,1.65,0.94]
const LEVEL := [-7,-8,-10,-15,-18,-9,-6]
# Approximate sound insulation in dB per cabin. Bike has no enclosure.
const CABIN_DB := [3.0,5.5,8.0,6.5,7.5,0.0,3.5]
var insulation := 0.0
var shift_dip := 0.0
var last_gear := 0
@onready var camera = get_parent().get_node_or_null("Camera")
var model := -1
var revs := 800.0
@onready var vehicle = get_parent()

func select_engine(index:int) -> void:
    if index == model: return
    stop()
    spool=0
    electric_mix=0
    model = index
    insulation=0
    shift_dip=0
    last_gear=0
    var clip := load("res://assets/motors/%s.ogg" % NAMES[index]) as AudioStreamOggVorbis
    clip.loop = true
    stream = clip
    unit_size = 10.0
    max_distance = 100.0
    revs = 800

func _process(delta:float) -> void:
    var motor = vehicle.motor
    var gain := float(Settings.values.engine_volume)/100.0
    if not motor.running or not Settings.values.engine_sound or gain<=0:
        if playing: stop()
        auxiliary.stop()
        squeal.stop()
        spool=0
        electric_mix=0
        last_gear=0
        shift_dip=0
        return
    if model<0: select_engine(0)
    var enclosed:bool=camera!=null and camera.current and camera.mode==1
    insulation=move_toward(insulation,CABIN_DB[model] if enclosed else 0.0,delta*36)
    var gear:int=motor.gear
    shift_dip=move_toward(shift_dip,0.0,delta*24)
    if gear>0 and last_gear>0 and gear!=last_gear and model not in [3,4]:
        shift_dip=4.0
    last_gear=gear
    gain*=db_to_linear(-insulation)
    revs = lerpf(revs,float(motor.rpm),1-exp(-delta*9))
    mechanical(delta,gain)
    pitch_scale = clampf(PITCH[model]*pow(maxf(revs,650)/1550,0.61),0.45,3.5)
    volume_db = LEVEL[model]+linear_to_db(gain*(0.48+0.52*absf(motor.throttle)))
    volume_db-=electric_mix*54+shift_dip
    if not playing and DisplayServer.get_name()!="headless": play()

func _exit_tree() -> void:
    stop()
    stream = null
    model = -1

var auxiliary:=AudioStreamPlayer3D.new()
var electric_mix:=0.0
var spool:=0.0
var squeal:=AudioStreamPlayer3D.new()

# Short, seamless mechanical tones. No generator or sample allocations during driving.
func tone(hz:int, gritty:bool) -> AudioStreamWAV:
    var clip:=AudioStreamWAV.new()
    clip.format=AudioStreamWAV.FORMAT_16_BITS
    clip.mix_rate=16000
    clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
    clip.loop_end=4000
    var pcm:=PackedByteArray()
    pcm.resize(8000)
    for i in 4000:
        var a:=TAU*i/16000.0
        var wave:=sin(a*hz)+0.23*sin(a*hz*2)
        if gritty: wave+=sin(a*(hz+36))*0.42+sin(a*hz*3)*0.25
        pcm.encode_s16(i*2,int(wave*12000))
    clip.data=pcm
    return clip

func _ready() -> void:
    for channel in [auxiliary,squeal]:
        add_child(channel)
        channel.unit_size=7
        channel.max_distance=45
    auxiliary.stream=tone(480,false)
    squeal.stream=tone(1344,true)

func layer(channel:AudioStreamPlayer3D,level:float,pitch:float) -> void:
    if level<0.001 or DisplayServer.get_name()=="headless":
        if channel.playing: channel.stop()
        return
    channel.volume_db=linear_to_db(level)
    channel.pitch_scale=pitch
    if not channel.playing: channel.play()

func mechanical(dt:float,gain:float) -> void:
    var speed:float=vehicle.linear_velocity.length()
    var load_factor:=absf(vehicle.motor.throttle)
    var hybrid:bool=model in [3,4] and vehicle.transmission.automatic
    var electric:bool=hybrid and vehicle.transmission.selector in ["D","B","R"] and speed<11 and load_factor<0.43
    electric_mix=move_toward(electric_mix,float(electric),dt*3) if hybrid else 0.0
    var boost:float=load_factor*smoothstep(1150,3100,revs) if model in [1,6] else 0.0
    spool=lerpf(spool,boost,1-exp(-dt*4))
    if hybrid:
        layer(auxiliary,gain*electric_mix*minf(speed/4,1)*0.12,0.5+minf(speed,14)*0.12)
    else:
        layer(auxiliary,gain*spool*0.109,1.1+spool*1.65)
    var stopping:=smoothstep(3,30,vehicle.brake)*smoothstep(0.6,4,speed)
    layer(squeal,gain*stopping*0.084 if vehicle.rear_left.is_in_contact() else 0.0,0.81+minf(speed,24)*0.02)
