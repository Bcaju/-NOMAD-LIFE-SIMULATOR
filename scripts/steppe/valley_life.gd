extends Node3D

const RATE:=12000
var flight:=0.
var flock:Array[Node3D]=[]
var stream:=AudioStreamPlayer3D.new()
var call:=AudioStreamPlayer3D.new()
var rest:=2.
var w
var rng:=RandomNumberGenerator.new()

# Short mono PCM effects. Generate once, never in the frame loop.
func sound(bird:bool) -> AudioStreamWAV:
    var clip:=AudioStreamWAV.new()
    clip.mix_rate=RATE
    clip.format=AudioStreamWAV.FORMAT_16_BITS
    var frames:=RATE/2 if bird else RATE*3
    var pcm:=PackedByteArray()
    pcm.resize(frames*2)
    var phase:=0.
    var filtered:=0.
    var noise:=RandomNumberGenerator.new()
    noise.seed=409
    for i in frames:
        var t:=float(i)/RATE
        var sample:=0.
        if bird:
            var u:=fmod(t,.25)/.25
            phase+=TAU*(2350.+820.*sin(u*PI)+310.*t)/RATE
            sample=sin(phase)*pow(sin(PI*u),4)*.38
        else:
            filtered=lerpf(filtered,noise.randf_range(-1.,1.),.19)
            sample=filtered*(.57+.13*sin(TAU*t/3.)) * minf(1.,minf(t,3.-t)*70.)
        pcm.encode_s16(i*2,int(sample*32767))
    clip.data=pcm
    if not bird:
        clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
        clip.loop_end=frames
    return clip

func setup(world) -> void:
    w=world
    rng.seed=711
    position=Vector3(-348,-3.7,90)
    var forms=preload("res://scripts/steppe/forms.gd").new()
    for i in 5:
        var bird:=Node3D.new()
        add_child(bird)
        flock.append(bird)
        forms.oval(Vector3.ZERO,Vector3(.18,.15,.52),Color("#373331"))
        forms.box(Vector3(0,0,.29),Vector3(.24,.044,.23),Color("#262328"))
        forms.finish(bird,"body",155)
        for side in [-1,1]:
            var wing:=Node3D.new()
            bird.add_child(wing)
            forms.box(Vector3(.25,0,0),Vector3(.52,.055,.24),Color("#524941"),.18)
            forms.box(Vector3(.66,.018,.06),Vector3(.37,.043,.16),Color("#27242a"),-.34)
            forms.finish(wing,"wing",155)
            wing.rotation.y=PI if side<0 else 0.
    for player in [stream,call]:
        add_child(player)
        player.max_distance=85.
        player.unit_size=14.
        player.volume_db=-16. if player==stream else -20.
    if DisplayServer.get_name()!="headless":
        stream.stream=sound(false)
        call.stream=sound(true)
        stream.play()

func _process(dt:float) -> void:
    var day:bool=w.sun_time>.24 and w.sun_time<.76 and not w.storm
    var close:bool=w.actor().position.distance_squared_to(position)<155.*155.
    visible=day and close
    if not visible:
        if call.playing: call.stop()
        return
    flight+=dt
    for i in flock.size():
        var bird:=flock[i]
        bird.visible=i<2 or not Settings.values.performance_mode
        if not bird.visible: continue
        var a:=flight*.37+i*.21
        var r:=13.+i*1.6
        bird.position=Vector3(cos(a)*r,12.+i*.78+sin(a*2.),sin(a)*r)
        bird.rotation=Vector3(.1*cos(a*2.),PI-a,-.29)
        var flap:=.13+sin(flight*15.+i)*.52*smoothstep(-.35,.4,sin(flight*2.+i))
        for j in [1,2]: bird.get_child(j).rotation.z=flap
    call.position=flock[0].position
    rest-=dt
    if rest<0 and call.stream:
        rest=rng.randf_range(6.,14.)
        call.pitch_scale=rng.randf_range(.87,1.14)
        call.play()
