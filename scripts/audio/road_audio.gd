extends Node3D

const Surface = preload("res://scripts/world/surfaces/surface_profile.gd")
const START = preload("res://assets/road/start.ogg")
const STOP = preload("res://assets/road/stop.ogg")
const DOOR = preload("res://assets/road/door.ogg")
var PAVED = preload("res://assets/road/paved.ogg")
var GRAVEL = preload("res://assets/road/gravel.ogg")
var rolling := AudioStreamPlayer3D.new()
var ignition := AudioStreamPlayer3D.new()
var latch := AudioStreamPlayer3D.new()
var running := false
var car
var audible := false
var last_surface := -1

func _ready() -> void:
    car=get_parent()
    running=car.motor.running
    audible=DisplayServer.get_name()!="headless"
    for channel in [rolling,ignition,latch]:
        add_child(channel)
        channel.unit_size=8
        channel.max_distance=65
    latch.stream=DOOR
    latch.volume_db=1
    PAVED.loop=true
    GRAVEL.loop=true

func closed() -> void:
    if audible: latch.play()

func _process(_delta:float) -> void:
    if running!=car.motor.running:
        running=car.motor.running
        ignition.stream=START if running else STOP
        ignition.volume_db=(4.0 if running else 26.0)+linear_to_db(maxf(0.0001,Settings.values.engine_volume*0.008))
        if audible and Settings.values.engine_sound: ignition.play()
    var speed:float=car.linear_velocity.length()
    if Settings.values.tyre_volume==0 or speed<1 or car.freeze or not (car.rear_left.is_in_contact() or car.rear_right.is_in_contact()):
        if rolling.playing: rolling.stop()
        return
    var paved:=Surface.paved(car.position.x,car.position.z)
    if last_surface!=int(paved):
        last_surface=int(paved)
        rolling.stream=PAVED if paved else GRAVEL
    var depth:=clampf(car.water_depth,0,1)
    rolling.pitch_scale=(1.0-0.3*depth)*clampf(0.6+speed*0.034,0.65,1.7)
    rolling.volume_db=linear_to_db(Settings.values.tyre_volume/100.0)+4*depth-5*car.road_snow+lerpf(-13,10,clampf(speed/19,0,1))
    if audible and not rolling.playing: rolling.play()

func _exit_tree() -> void:
    for channel in [rolling,ignition,latch]:
        channel.stop()
        channel.stream=null
