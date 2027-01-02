extends SceneTree
const Scene=preload("res://immersion.tscn")
const Economy=preload("res://nomad_economy.gd")
const Surfaces=preload("res://drive_surfaces.gd")
var world: Node3D
var ui: Control
var checks:=0
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
    checks+=1
    if not ok:
        failures+=1
        push_error(label)
func tap(key: String) -> void:
    var r: Rect2=ui.phone_button(key)
    check(r.has_area(),"Visible button "+key)
    var pos: Vector2=ui.scaled_rect(r).get_center()
    ui.route_touch(77,true,pos)
    ui.route_touch(77,false,pos)
func geometry(page: String,keys: Array) -> void:
    ui.open_phone(page)
    var all: Array=keys+ui.PHONE_TABS+["CLOSE"]
    for i in range(all.size()):
        var rect: Rect2=ui.phone_button(all[i])
        check(rect.has_area() and ui.phone_panel().encloses(rect),"Bounds "+page+" "+all[i])
        for j in range(i+1,all.size()):
            if rect.intersects(ui.phone_button(all[j])): check(false,"Overlap "+str(all[i])+" "+str(all[j]))
func run() -> void:
    world=Scene.instantiate()
    root.add_child(world)
    world.clock_running=false
    world.set_touch(true)
    ui=world.touch_ui
    var e: RefCounted=world.economy
    var p: Node3D=world.field_phone
    var car: RigidBody3D=world.vehicle
    car.override_controls=true
    car.test_controls=Vector3(0,0,1)
    for i in range(80): await physics_frame
    geometry("home",["APP_MAP","APP_VEHICLE","APP_BANK","APP_MARKET","APP_WORK","APP_PROFILE","APP_CAMP","APP_SERVICE","APP_STYLE","APP_POWER","APP_NETWORK","APP_CAMERA"])
    geometry("power",["CHARGE"])
    geometry("network",["SAT_CAR","SAT_HOME","NET_AUTO","NET_CELL","NET_SAT"])
    geometry("camera",["PHOTO_CAPTURE","PHOTO_NEXT","PHOTO_DELETE"])
    tap("HOME")
    p.tick(.5,true)
    check(p.handheld.visible and p.handheld.progress>.99,"Real held mesh animates in")
    tap("APP_STYLE")
    tap("STYLE_SLATE")
    p.tick(.5,true)
    check(p.handheld.theme_index==1,"3D style changes with UI")
    tap("HOME")
    tap("APP_POWER")
    e.phone_charge=5000
    p.tick(30.0,true)
    check(e.phone_charge<5000,"Open phone drains")
    car.engine_running=false
    tap("CHARGE")
    check(not p.charging,"Cannot charge with ignition off")
    car.engine_running=true
    tap("CHARGE")
    var low: int=e.phone_charge
    p.tick(30.0,true)
    check(p.charging and e.phone_charge>low,"Vehicle USB charges")
    car.engine_running=false
    p.tick(.1,true)
    check(not p.charging,"Stopped engine disconnects charger")
    e.phone_charge=0
    ui.open_phone("bank")
    check(ui.phone_page=="power","Empty phone opens power")
    tap("HOME")
    check(ui.phone_page=="power","Empty battery blocks launcher")
    tap("CLOSE")
    check(ui.menu=="","Dead phone does not trap player")
    p.tick(.5,false)
    check(not p.handheld.visible,"Handset lowered")
    e.phone_charge=7500
    var top: Vector3=world.settlement.tower_tip()
    var ground:=Vector3(top.x,world.surface_height(top.x,top.z),top.z)
    check(p.tower_bars_at(ground)>=3,"Tower strong signal")
    check(p.tower_bars_at(ground+Vector3(1000,0,1000))==0,"Far away no coverage")
    ui.open_phone("network")
    var wallet: int=e.wallet
    tap("SAT_CAR")
    check(e.satellite_car and e.wallet==wallet-e.SAT_CAR_PRICE,"Car terminal purchased through UI")
    tap("SAT_CAR")
    check(e.wallet==wallet-e.SAT_CAR_PRICE,"Duplicate terminal charge blocked")
    tap("SAT_HOME")
    check(e.satellite_home and e.wallet==wallet-e.SAT_CAR_PRICE-e.SAT_HOME_PRICE,"Home terminal purchased")
    tap("NET_SAT")
    check(p.network=="SAT" and p.satellite_available(),"Car simulation switches satellite")
    tap("NET_CELL")
    check(p.network!="SAT","Cellular mode excludes satellite")
    world.settlement.refresh()
    check(world.settlement.vehicle_dish.visible and world.settlement.home_dish.visible,"Purchased devices visible in world")
    var snap: Dictionary=e.snapshot()
    check(e.valid_data(snap),"New save state valid")
    snap.phone_charge=-1
    check(not e.valid_data(snap),"Invalid charge rejected")
    var path: String="user://reborn-field-migration.cfg"
    var cfg:=ConfigFile.new()
    var old: Dictionary=e.snapshot()
    for k in ["phone_charge","satellite_home","satellite_car"]: old.erase(k)
    cfg.set_value("profile","schema",1)
    cfg.set_value("profile","state",old)
    cfg.save(path)
    var fresh: RefCounted=Economy.new()
    fresh.initialize(path)
    check(fresh.wallet==e.wallet and fresh.phone_charge==10000 and not fresh.satellite_home and not fresh.satellite_car,"3.0 save migrates with safe defaults")
    e.save_path=path
    e.persist()
    fresh.initialize(path)
    check(fresh.phone_charge==e.phone_charge and fresh.satellite_home and fresh.satellite_car,"New state persisted")
    e.save_path=""
    DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    tap("HOME")
    tap("APP_CAMERA")
    tap("PHOTO_CAPTURE")
    check(not p.photo_busy and p.photo_message=="Photo requires graphics renderer","Headless camera never invents photo")
    tap("CLOSE")
    check(world.settlement.buildings.size()==4 and world.settlement.neighbors.size()==2 and world.settlement.ambient_sheep.size()==8,"Settlement additions")
    var animal: Node3D=world.settlement.ambient_sheep[0]
    var before: Vector3=animal.global_position
    world.settlement.tick(10.0)
    check(animal.global_position.distance_to(before)>.1,"Grazing animals move")
    world.ground_wetness=0
    world.snow_cover=0
    var asphalt:=Vector3(world.road_x(-185),0,-185)
    var gravel:=Vector3(world.road_x(95),0,95)
    var a:=Surfaces.sample(world,asphalt)
    var g:=Surfaces.sample(world,gravel)
    check(a.label=="Asphalt" and a.grip>g.grip and a.drag<g.drag,"Asphalt real grip and rolling drag")
    check(world.town_access(asphalt.x+8,asphalt.z),"Dirt access lane")
    check(car.improved_suspension and absf(car.ackermann_angle(.35,0))>absf(car.ackermann_angle(.35,1)),"Inner wheel steers sharper")
    check(absf(car.ackermann_angle(-.35,1))>absf(car.ackermann_angle(-.35,0)),"Opposite turn geometry")
    check(car.bump_stop(0)==0 and car.bump_stop(1)>0 and car.bump_stop(1)<=3000,"Bounded bump stop")
    car.engine_running=false
    car.engine_audio.update_engine(.1,0,0,false,false)
    await process_frame
    world.queue_free()
    await process_frame
    print("REBORN 3.1 Field immersion checks: ","PASS" if failures==0 else "FAIL"," (",checks," checks)")
    quit(0 if failures==0 else 1)
