extends AudioStreamPlayer3D

var playback: AudioStreamGeneratorPlayback
var phase: float = 0.0
var sample_rate: float = 22050.0
var smooth_rpm: float = 800.0
var amplitude: float = 0.0

@onready var vehicle = get_parent()

func _ready() -> void:
    if DisplayServer.get_name() == "headless":
        set_process(false)
        return
    var generator := AudioStreamGenerator.new()
    generator.mix_rate = sample_rate
    generator.buffer_length = 0.2

    stream = generator
    volume_db = -5.0
    unit_size = 10.0
    max_distance = 100.0

    play()
    playback = get_stream_playback() as AudioStreamGeneratorPlayback

    print("ENGINE AUDIO READY")

func _process(delta: float) -> void:
    var gain := float(Settings.values["engine_volume"]) / 100.0

    if not Settings.values["engine_sound"]:
        gain = 0.0

    volume_db = -5.0 + linear_to_db(maxf(gain, 0.0001))

    if playback == null:
        return

    var motor = vehicle.motor

    smooth_rpm = lerpf(
        smooth_rpm,
        float(motor.rpm),
        minf(delta * 8.0, 1.0)
    )

    var target_volume: float = 0.0

    if motor.running:
        target_volume = 0.3 + float(motor.throttle) * 0.3

    amplitude = move_toward(
        amplitude, target_volume, delta * 2.0
    )

    var frequency := maxf(
        smooth_rpm / 60.0 * 2.0, 15.0
    )

    var frames := playback.get_frames_available()

    for i in range(frames):
        phase = fmod(
            phase + TAU * frequency / sample_rate,
            TAU
        )

        var wave := (
            sin(phase) * 0.50
            + sin(phase * 2.0) * 0.25
            + sin(phase * 3.0) * 0.15
            + sin(phase * 5.0) * 0.10
        )

        var sample := wave * amplitude
        playback.push_frame(Vector2(sample, sample))
