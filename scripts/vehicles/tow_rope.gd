extends MeshInstance3D

@onready var w = get_parent()
var rescue := false
var start := Vector3.ZERO
var axis := Vector3.ZERO
var model := -1
var distance := 0.0
const REST := 6.5

func _ready() -> void:
    mesh=BoxMesh.new()
    material_override=StandardMaterial3D.new()
    material_override.albedo_color=Color("#ffb53c")
    hide()

func status() -> String:
    var label:String=w.drive_hud.title("Tow")
    if rescue: label="Татуулж байна" if w.language=="mn" else "Being pulled"
    return "%s  •  %.1f m"%[label,distance]

func detach() -> void:
    if w.tow_target>=0:
        w.traffic[w.tow_target].remove_meta("on_rope")
    w.tow_target=-1
    rescue=false
    hide()

func toggle() -> void:
    var mn:bool=w.language=="mn"
    if w.tow_target>=0:
        detach()
        w.tell("Олс саллаа" if mn else "Released")
        return
    var car=w.vehicle
    if w.rider.walking or w.actor_speed()>.5 or w.household.s.trailer or w.career.data.model==5:
        w.tell("Зогсоод чиргүүлээ салга" if mn else "Stop and detach trailer")
        return
    distance=10
    for i in w.traffic.size():
        var other:Node3D=w.traffic[i]
        var gap:float=car.position.distance_to(other.position)
        if other.visible and gap<distance and gap>=3.5 and Vector2(other.position.x-car.position.x,other.position.z-car.position.z).length()>3:
            distance=gap
            w.tow_target=i
    if w.tow_target<0:
        w.tell("Машинаас 3.5–10 м зайд зогсоно уу" if mn else "Stop 3.5–10 m from a car")
        return
    var bot:Node3D=w.traffic[w.tow_target]
    bot.set_meta("on_rope",true)
    start=car.position
    model=w.career.data.model
    axis=bot.position-start
    axis.y=0
    axis=axis.normalized()
    rescue=not car.motor.running or w.household.s.stuck
    if rescue: w.tell("N араа • гар тоормос сулла" if mn else "Neutral • release handbrake")
    else: w.tell("Олс холбогдлоо" if mn else "Attached")

func _physics_process(dt:float) -> void:
    if w.tow_target<0: return
    var bot:Node3D=w.traffic[w.tow_target]
    var car=w.vehicle
    var span:Vector3=bot.position-car.position
    distance=span.length()
    if not bot.visible or w.rider.walking or w.household.s.trailer or model!=w.career.data.model or distance>14 or distance<2.8 or span.cross(Vector3.UP).length()<.1:
        detach()
        return
    var dir:=span.normalized()
    position=car.position+span*.5+Vector3.UP*.55
    look_at(to_global(Vector3.ZERO)+dir,Vector3.UP)
    scale=Vector3(.04,.04,distance-2.6)
    show()
    var step:=Vector3.ZERO
    if rescue:
        var tx=car.transmission
        var neutral:bool=tx.selector=="N" if tx.automatic else car.motor.gear==0
        if not neutral or car.parking_brake or car.freeze or car.parked or car.brake>1: return
        if distance<REST+1.5: step=axis*dt*2
        if distance>REST:
            var pull:=clampf((distance-REST)*5-1.7*car.linear_velocity.dot(dir),0,7)
            car.apply_central_force(dir*car.mass*pull)
            if (car.position-start).dot(axis)>1.2:
                w.household.s.stuck=false
    else:
        # Slack rope exerts no push. Follow the actual path through turns.
        step=-dir*minf(maxf(distance-REST,0),dt*24)
    if step.length_squared()>0:
        var p:Vector3=bot.position+step
        bot.position=w.ground(Vector2(p.x,p.z))
        bot.rotation.y=atan2(step.x,step.z)
