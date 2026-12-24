extends AudioStreamPlayer3D

# Fleet order follows Career.FLEET. Keep shared streams out of per-frame mixing.
const NAMES := ["uaz","lc80","lc100","p20","p30","steppe","porter"]
const PITCH := [1.04,0.86,0.73,1.22,1.37,1.65,0.94]
const LEVEL := [-7,-8,-10,-15,-18,-9,-6]
var model := -1
var revs := 800.0
@onready var vehicle = get_parent()

func select_engine(index:int) -> void:
    if index == model: return
    stop()
    model = index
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
        return
    if model<0: select_engine(0)
    revs = lerpf(revs,float(motor.rpm),1-exp(-delta*9))
    pitch_scale = clampf(PITCH[model]*pow(maxf(revs,650)/1550,0.61),0.45,3.5)
    volume_db = LEVEL[model]+linear_to_db(gain*(0.48+0.52*absf(motor.throttle)))
    if not playing and DisplayServer.get_name()!="headless": play()

func _exit_tree() -> void:
    stop()
    stream = null
    model = -1
