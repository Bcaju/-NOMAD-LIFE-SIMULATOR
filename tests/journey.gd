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
    await get_tree().process_frame
    check(w.traffic[0].basis.z.dot(w.traffic[1].basis.z)<0,"traffic directions")
    check(is_equal_approx(sites.Plot.distance_to(sites.Town),15000.0),"new valley is 15 km from town")
    check(w.terrain.chunks.has(w.terrain.get_chunk_position(w.rider.position)) and w.rider.position.y> -60,"valley ground streams")
    check(w.wolf.position.distance_to(w.sheep[0].position)<100,"wolf den near remote herd")
    check(w.drive_hud.handset.net.cell(sites.Plot)==0,"remote valley is offline")
    check(w.pasture.grazing.size()>=17 and w.pasture.joints[0].size()==4,"animated flock and mount")
    ui.perform("Pack")
    check(ui.sheet.visible and ui.sheet_title.text.contains("20 L"),"inventory can summary")
    ui.perform("Close")
    check(w.life.cash==10000 and w.life.herd==5 and w.career.data.animals==[3,1,1,0],"career starting assets")
    w.household.s.Chair=true
    w.choose("Enter ger")
    await get_tree().process_frame
    await get_tree().process_frame
    check(w.household.inside and w.rider.body.position.x==w.chair.position.x,"sit in furnished ger")
    w.choose("Move chair")
    await get_tree().process_frame
    check(w.rider.body.position.x==w.chair.position.x,"seat follows chair")
    w.choose("Enter ger")
    check(w.rider.body.position==Vector3.ZERO,"leave chair and restore walking pose")
    w.household.s.Chair=false
    check(w.rider.walking and v.parked and w.rider.camera.current and not j.owns_car(),"on foot without car")
    check(w.camp.visible and w.household.s.Barn and j.place==[j.BARN,j.NONE],"ger, barn and empty 20L")
    w.rider.velocity=Vector3.ZERO
    ui.perform("Milk run")
    check(j.delivery and w.career.target=="Town","milk pickup and GPS")
    ui.perform("Mount")
    check(w.rider.mounted,"ride to town")
    check(w.rider.travel_speed(false)==7.0 and w.rider.travel_speed(true)==11.0,"horse trot and gallop")
    w.online.connected=true
    ui.perform("Ride")
    check(w.household.near("Plot"),"no online teleport")
    w.online.connected=false
    ui.perform("Ride")
    check(w.household.near("Town") and w.rider.mounted and w.life.clock>=20,"mounted trip to town")
    ui.perform("Ride")
    check(w.household.near("Plot"),"mounted return")
    ui.perform("Ride")
    ui.perform("Mount")
    w.rider.position=w.ground(sites.Garage)+Vector3(2,0.3,0)
    w.rider.velocity=Vector3.ZERO
    ui.perform("Exit")
    check(w.rider.walking,"prevent unpaid entry")
    ui.perform("Porter")
    check(not j.owns_car() and w.life.cash==10000,"no free trial in career")
    ui.perform("UAZ-469")
    check(j.owns_car() and w.life.cash==5000,"buy first vehicle at garage")
    ui.perform("Key")
    ui.perform("Exit")
    check(j.locked() and w.rider.walking,"locked door blocks entry")
    ui.perform("Key")
    check(not j.locked(),"key unlock")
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
    check(w.journey.completed_runs==0,"pickup gives no XP")
    check(w.household.near("Plot") and w.rider.position.z>14900 and w.vehicle.position.z>14800,"valley coordinates survive reload")
    w.rider.position=w.ground(w.career.SITES.Town)
    w.journey.milk_run()
    w.journey.milk_run()
    check(w.life.cash==5400 and not w.journey.delivery,"single payout for completed delivery")
    check(w.journey.completed_runs==1,"same day repeat gives no XP")
    w.drive_hud.perform("Jobs")
    check(w.drive_hud.sheet_title.text.contains("25/100"),"career XP shown in jobs")
    var snapshot := ConfigFile.new()
    w.journey.save(snapshot)
    w.journey.completed_runs=4
    check(w.journey.level()==2,"four runs reach level two")
    w.journey.restore(snapshot)
    w.journey.milk_run()
    check(w.journey.completed_runs==1 and w.life.cash==5400,"resume retains progress and payout guard")
    snapshot.erase_section_key("journey","completed_runs")
    w.journey.restore(snapshot)
    check(w.journey.completed_runs==0 and w.journey.level()==1,"old saves start at level one")
    var surface=preload("res://scripts/world/surfaces/surface_profile.gd")
    check(surface.water_depth(w.ground(Vector2(-360,0)))==0,"dry bridge")
    var ford:=Vector2(-360+12*sin(1.35),90)
    check(is_equal_approx(surface.water_depth(w.ground(ford)),0.35),"ford depth")
    check(surface.water_depth(w.ground(Vector2(-120,220)))>1,"deep lake")
    w.life.clock=240
    w.rider.set_walking(false)
    w.vehicle.linear_velocity=Vector3.ZERO
    w.vehicle.position=w.ground(sites.Town)
    w.journey.update()
    var empty_mass:float=w.vehicle.mass
    w.drive_hud.perform("Relief")
    w.journey.update()
    check(w.journey.relief=="Bridge" and is_equal_approx(w.vehicle.mass,empty_mass+80),"flood relief loaded")
    w.journey.save(snapshot)
    w.life.clock=480
    w.journey.relief=""
    w.journey.restore(snapshot)
    check(w.journey.relief=="Bridge" and w.career.target=="Bridge","route survives weather change")
    w.vehicle.position=w.ground(sites.Bridge)
    var before_cash:int=w.life.cash
    w.journey.relief_run()
    w.vehicle.position=w.ground(sites.Town)
    w.journey.relief_run()
    check(w.life.cash==before_cash+3200 and w.journey.relief=="","no double relief")
    w.journey.completed_runs=4
    w.household.s.paint=4
    w.household.act("Paint")
    check(w.household.s.paint==5,"taiga paint at level two")
    w.household.act("Paint")
    check(w.household.s.paint==0,"level three finish remains locked")
    w.journey.completed_runs=8
    w.household.s.paint=5
    w.household.act("Paint")
    check(w.household.s.paint==6,"Gobi finish at level three")
    w.vehicle.motor.stop_engine()
    w.vehicle.linear_velocity=Vector3.ZERO
    w.vehicle.position=w.ground(sites.Plot)
    w.household.act("Garage+")
    check(w.household.s["Garage+"],"construct private workshop")
    w.vehicle.condition.health=65
    var stock:int=w.life.cash
    w.household.act("Workshop")
    check(w.vehicle.condition.health==65 and w.life.cash==stock,"workshop requires parking inside")
    w.vehicle.position=w.buildings["Garage+"].position+Vector3.UP
    w.drive_hud.perform("Workshop")
    w.household.act("Workshop")
    check(w.vehicle.condition.health==100 and w.life.cash==stock-500,"workshop charges once")
    w.life.clock=240*10
    check(w.journey.relief_site()=="Plot","blizzard delivery")
    w.life.cash=7000
    w.vehicle.linear_velocity=Vector3.ZERO
    w.vehicle.position=w.ground(w.career.SITES.Plot)
    w.household.act("Winter pen")
    w.household.act("Winter pen")
    check(w.household.s["Winter pen"] and w.life.cash==5200,"winter pen built once")
    var depot:String=w.journey.cargo_target()
    w.vehicle.position=w.ground(w.career.SITES[depot])
    w.drive_hud.perform("Freight")
    w.journey.update()
    check(w.journey.cargo and w.vehicle.mass>=w.journey.base_mass+120,"load inter-soum freight")
    var snapshot10:=ConfigFile.new()
    w.journey.save(snapshot10)
    w.journey.cargo=false
    w.journey.restore(snapshot10)
    check(w.journey.cargo and w.career.target.ends_with("Их тамир"),"restore active freight GPS")
    w.vehicle.position=w.ground(w.career.SITES[w.career.target])
    w.journey.freight()
    w.journey.freight()
    check(not w.journey.cargo and w.life.cash==9700,"inter-soum delivery paid once")
    w.queue_free()
    await get_tree().process_frame
    w=spawn("free")
    check(w.career.data.model==6 and w.journey.litres==[0.0,0.0],"free slot isolated")
    check(w.career.SITES.Plot==Vector2(85,-160),"map coordinates isolated per slot")
    Settings.values.performance_mode=true
    w.terrain.update_chunks(w.vehicle.position)
    check(w.terrain.chunks.size()==9,"potato terrain budget")
    Settings.values.performance_mode=false
    var cfg:=ConfigFile.new()
    var path:String="user://nomad_career.cfg"
    cfg.load(path)
    cfg.erase_section_key("journey","valley")
    cfg.set_value("journey","location",Vector2(85,-153))
    cfg.save(path)
    w.queue_free()
    await get_tree().process_frame
    w=spawn("career")
    check(w.career.SITES.Plot==Vector2(85,-160) and w.household.near("Plot"),"pre-valley career keeps old homestead")
    w.queue_free()
    for i in 3: await get_tree().process_frame
    for kind in ["ride","online"]:
        get_tree().set_meta("showroom_launch",{"kind":kind,"model":4,"place":"Gobi"})
        w=WORLD.instantiate()
        add_child(w)
        for i in 10: await get_tree().physics_frame
        check(w.career.data.model==4 and not w.vehicle.allow_save and not get_tree().has_meta("showroom_launch"),"showroom isolated "+kind)
        if kind=="online":
            check(w.online.is_visible_in_tree(),"online opens room browser")
        else:
            check(w.terrain.chunks.has(w.terrain.get_chunk_position(w.vehicle.position)) and absf(w.vehicle.position.z-3800)<4,"Gobi test drive")
        w.queue_free()
        await get_tree().process_frame
    get_tree().quit(failures)
