extends Node3D
# Procedural, original non-musical engine SFX. Two phase-locked 2-second loops.
const RATE:=24000
const SECONDS:=2
const BASE_RPM:=1200.0
var idle_player: AudioStreamPlayer3D
var load_player: AudioStreamPlayer3D
var running:=false
var pitch:=0.65
var blend:=0.0
var muted:=false

static func make_loop(loaded: bool) -> AudioStreamWAV:
    var data:=PackedByteArray()
    var count:=RATE*SECONDS
    data.resize(count*2)
    # Periodic cylinder firing at 40 Hz for a representative four-cylinder
    # four-stroke. Integer-cycle oscillators make the loop boundary continuous.
    for i in range(count):
        var t:=float(i)/RATE
        var phase:=fposmod(t*40.0,1.0)
        var pulse:=exp(-phase*(11.0 if loaded else 17.0))
        var firing: float=(pulse-0.07)*0.46
        var rumble:=sin(TAU*40.0*t)*0.28+sin(TAU*80.0*t+0.6)*0.16+sin(TAU*120.0*t+1.2)*0.085
        var valve:=sin(TAU*20.0*t)*0.045+sin(TAU*200.0*t+sin(TAU*20.0*t)*0.3)*0.055
        var grit:=0.0
        for j in range(1,7):
            var hz:=float(151+j*103)*2.0
            grit+=sin(TAU*hz*t+float(j*j)*0.81)
        grit*=0.008*(0.45+0.55*pulse)
        var sample: float=(rumble+firing+valve+grit)*(0.64 if loaded else 0.47)
        data.encode_s16(i*2,roundi(clampf(sample,-0.95,0.95)*32767.0))
    var stream:=AudioStreamWAV.new()
    stream.format=AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate=RATE
    stream.stereo=false
    stream.data=data
    stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
    stream.loop_begin=0
    stream.loop_end=count
    return stream

func build() -> void:
    idle_player=AudioStreamPlayer3D.new()
    load_player=AudioStreamPlayer3D.new()
    idle_player.stream=make_loop(false)
    load_player.stream=make_loop(true)
    for player in [idle_player,load_player]:
        player.unit_size=4.0
        player.max_distance=65.0
        player.volume_db=-35.0
        add_child(player)
    idle_player.pitch_scale=pitch
    load_player.pitch_scale=pitch

func update_engine(dt: float,rpm: float,throttle: float,enabled: bool,in_cabin: bool) -> void:
    running=enabled
    var target_pitch:=clampf(rpm/BASE_RPM,0.55,3.85)
    pitch=lerpf(pitch,target_pitch,1.0-exp(-dt*8.0))
    blend=lerpf(blend,clampf(absf(throttle),0.0,1.0),1.0-exp(-dt*5.0))
    idle_player.pitch_scale=pitch
    load_player.pitch_scale=pitch
    var cabin_db: float=-7.0 if in_cabin else -2.0
    idle_player.volume_db=linear_to_db(maxf(0.001,1.0-blend*0.82))+cabin_db-9.0
    load_player.volume_db=linear_to_db(maxf(0.001,blend))+cabin_db-8.0
    if enabled and not muted:
        if not idle_player.playing:
            idle_player.play()
        if not load_player.playing:
            load_player.play()
    else:
        if idle_player.playing:
            idle_player.stop()
        if load_player.playing:
            load_player.stop()

func _exit_tree() -> void:
    for voice in [idle_player,load_player]:
        if is_instance_valid(voice):
            voice.stop()
            voice.stream=null
