extends Node
const WORLD=preload("res://scenes/world/open_world_v7.tscn")
var failures:=0

func check(value:bool,label:String) -> void:
    print("PASS: " if value else "FAIL: ",label)
    if not value: failures+=1

func spawn(slot:String):
    get_tree().set_meta("nomad_slot",slot)
    var w=WORLD.instantiate()
    add_child(w)
    return w

func _ready() -> void:
    if OS.get_environment("NOMAD_TEST")!="1":
        get_tree().quit(1)
        return
    var old_path:="user://steppe_auto.cfg"
    var existing:=FileAccess.file_exists(old_path)
    var old_bytes:=FileAccess.get_file_as_bytes(old_path) if existing else PackedByteArray()
    var w=spawn("career")
    var v=w.vehicle
    var j=w.journey
    var ui=w.drive_hud
    var sites=w.career.SITES
    for i in 10: await get_tree().physics_frame
    check(w.life.cash==10000 and w.life.herd==5 and w.career.data.animals==[3,1,1,0],"career starting assets")
    check(w.rider.walking and v.parked and w.rider.camera.current and not j.owns_car(),"on foot without car")
    check(w.camp.visible and w.household.s.Barn and j.place==[j.BARN,j.NONE],"ger, barn and empty 20L")
    w.rider.velocity=Vector3.ZERO
    ui.perform("Milk run")
    check(j.delivery and w.career.target=="Town","milk pickup and GPS")
    ui.perform("Mount")
    check(w.rider.mounted,"ride to town")
    ui.perform("Mount")
    w.rider.position=w.ground(sites.Garage)+Vector3(2,0.3,0)
    w.rider.velocity=Vector3.ZERO
    ui.perform("Exit")
    check(w.rider.walking,"prevent unpaid entry")
    ui.perform("Porter")
    check(not j.owns_car() and w.life.cash==10000,"no free trial in career")
    ui.perform("UAZ-469")
    check(j.owns_car() and w.life.cash==5000,"buy first vehicle at garage")
    ui.perform("Exit")
    check(not w.rider.walking and not v.parked,"enter purchased vehicle")
    v.motor.stop_engine()
    v.linear_velocity=Vector3.ZERO
    v.position=w.buildings.Barn.position+Vector3(0,0.6,6)
    j.use(0,"hand")
    j.use(0,"load")
    j.use(0,"fill")
    check(j.litres[0]==0 and w.life.cash==5000,"no rural pump")
    v.position=w.ground(sites.Fuel)+Vector3.UP
    j.use(0,"fill")
    j.use(0,"fill")
    check(j.litres[0]==20 and w.life.cash==4600,"20L debited once")
    v.condition.fuel=73
    j.use(0,"pour")
    check(v.condition.fuel==77 and j.litres[0]==16,"partial pour conserves litres")
    j.use(1,"buy")
    j.use(1,"fill")
    j.use(1,"load")
    j.update()
    check(j.litres[1]==40 and w.life.cash==2900 and v.mass>j.base_mass,"40L and loaded mass")
    v.position=w.buildings.Barn.position+Vector3(0,0.6,6)
    j.use(0,"store")
    j.use(1,"store")
    j.update()
    check(j.place==[j.BARN,j.BARN] and is_equal_approx(v.mass,j.base_mass),"unload at barn")
    j.start_walk(sites.Plot+Vector2(0,7),true)
    v.save_vehicle()
    check(FileAccess.file_exists(j.SLOTS.career) and FileAccess.file_exists(old_path)==existing,"separate profile")
    if existing: check(old_bytes==FileAccess.get_file_as_bytes(old_path),"classic autosave byte-for-byte intact")
    w.queue_free()
    await get_tree().process_frame
    w=spawn("free")
    check(w.career.data.fleet==127 and w.career.pay(999999) and w.life.cash==999999999,"free play unlocked and unlimited")
    w.drive_hud.perform("Porter")
    check(w.career.data.model==6,"free vehicle switch")
    w.vehicle.save_vehicle()
    w.queue_free()
    await get_tree().process_frame
    w=spawn("career")
    check(w.life.cash==2900 and w.journey.litres==[16.0,40.0] and w.career.data.fleet==1,"career stock and money persist")
    check(w.rider.walking and w.rider.mounted and w.rider.camera.current,"mounted resume")
    check(w.journey.delivery,"pending delivery resumes")
    w.rider.position=w.ground(w.career.SITES.Town)
    w.journey.milk_run()
    w.journey.milk_run()
    check(w.life.cash==5400 and not w.journey.delivery,"single payout for completed delivery")
    w.queue_free()
    await get_tree().process_frame
    w=spawn("free")
    check(w.career.data.model==6 and w.journey.litres==[0.0,0.0],"free slot isolated")
    w.queue_free()
    for i in 3: await get_tree().process_frame
    get_tree().quit(failures)
