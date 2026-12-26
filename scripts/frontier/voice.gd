extends Node

const RATE := 8000
const SAMPLES := 640
var capture := AudioEffectCapture.new()
var mic := AudioStreamPlayer.new()
var speakers := {}
var bus := ""
var muted := false

func _ready() -> void:
    add_child(mic)

func start() -> bool:
    if OS.get_name()=="Android" and not OS.get_granted_permissions().has("android.permission.RECORD_AUDIO"):
        OS.request_permission("android.permission.RECORD_AUDIO")
        return false
    if bus.is_empty():
        bus = "NomadMic"+str(get_instance_id())
        var index := AudioServer.bus_count
        AudioServer.add_bus()
        AudioServer.set_bus_name(index,bus)
        AudioServer.set_bus_mute(index,true)
        capture.buffer_length = 0.25
        AudioServer.add_bus_effect(index,capture)
        mic.bus = bus
        mic.stream = AudioStreamMicrophone.new()
    capture.clear_buffer()
    mic.play()
    return true

func stop() -> void:
    if mic.playing: mic.stop()

func _exit_tree() -> void:
    stop()
    var index := AudioServer.get_bus_index(bus)
    if index>0: AudioServer.remove_bus(index)

func packet() -> String:
    if not mic.playing: return ""
    var count := roundi(AudioServer.get_mix_rate()*SAMPLES/RATE)
    if not capture.can_get_buffer(count): return ""
    return encode(capture.get_buffer(count))

func encode(frames:PackedVector2Array) -> String:
    if frames.size()<SAMPLES: return ""
    var raw := PackedByteArray()
    raw.resize(SAMPLES*2)
    var start_index := 0
    for i in SAMPLES:
        var end := floori((i+1)*frames.size()/float(SAMPLES))
        var sum := 0.0
        for j in range(start_index,end):
            sum += frames[j].x+frames[j].y
        var mono := sum/(2*(end-start_index))
        raw.encode_s16(i*2,roundi(clampf(mono,-1,1)*32767))
        start_index = end
    return Marshalls.raw_to_base64(raw)

func decode(encoded:String) -> PackedVector2Array:
    var frames := PackedVector2Array()
    if encoded.length()!=1708: return frames
    var raw := Marshalls.base64_to_raw(encoded)
    if raw.size()!=SAMPLES*2: return frames
    frames.resize(SAMPLES)
    for i in SAMPLES:
        frames[i] = Vector2.ONE*(raw.decode_s16(i*2)/32768.0)
    return frames

func listen(id:String, encoded:String) -> void:
    if muted: return
    var frames := decode(encoded)
    if frames.is_empty(): return
    if not speakers.has(id):
        var player := AudioStreamPlayer.new()
        var stream := AudioStreamGenerator.new()
        stream.mix_rate = RATE
        stream.buffer_length = 0.32
        player.stream = stream
        add_child(player)
        speakers[id] = player
        player.play()
    var output = speakers[id].get_stream_playback()
    if output and output.can_push_buffer(SAMPLES): output.push_buffer(frames)

func prune(members:Array) -> void:
    for id in speakers.keys():
        if id not in members:
            speakers[id].queue_free()
            speakers.erase(id)
