extends Node
var failures:=0
func check(ok:bool,label:String) -> void:
    print("PASS: " if ok else "FAIL: ",label)
    if not ok: failures+=1

func _ready() -> void:
    if OS.get_environment("NOMAD_TEST")!="1":
        get_tree().quit(1)
        return
    var w=preload("res://scenes/world/open_world_v7.tscn").instantiate()
    add_child(w)
    var v=w.vehicle
    var tx=v.transmission
    var c=v.condition
    var s=w.household.s
    var ui=w.drive_hud
    v.motor.stop_engine()
    v.linear_velocity=Vector3.ZERO
    v.parking_brake=true
    v.position=w.ground(Vector2(80,100))
    w.life.cash=5000
    tx.rock_strike(8,10)
    check(tx.flat<0,"slow rock contact")
    tx.rock_strike(8,24)
    check(tx.flat==3,"rock punctures contacting rear right")
    ui.perform("Spare")
    check(tx.flat<0 and not tx.spare,"parked spare replacement")
    c.select_model(0)
    c.tick(120.,true,1.,3500.,60.)
    check(c.oil()<95.,"oil deteriorates under load")
    c.select_model(1)
    check(c.oil()==100.,"independent oil life")
    c.select_model(0)
    c.oil_by_model[0]=0.
    c.temperature=117.
    c.tick(5.,true,1.,3500.,0.)
    check(c.overheated and not c.can_run(),"depleted oil increases heat and trips cutoff")
    ui.perform("Oil")
    check(s.oil_stock==1 and c.oil()==0.,"hot engine blocks service")
    c.tick(40.,false,0.,0.,0.)
    check(not c.overheated and c.can_run(),"cooldown allows restart")
    v.parking_brake=false
    ui.perform("Oil")
    check(s.oil_stock==1,"parking brake required")
    v.parking_brake=true
    ui.perform("Oil")
    check(c.oil()==100. and s.oil_stock==0,"field oil consumed")
    c.health=45.
    ui.perform("Field repair")
    check(c.health==65. and s.repair_stock==0,"field repair capped")
    ui.perform("Buy kit")
    check(w.life.cash==5000,"no remote supply purchase")
    v.position=w.ground(w.career.SITES.Garage)
    ui.perform("Buy oil")
    ui.perform("Buy kit")
    check(w.life.cash==4050 and s.oil_stock==1 and s.repair_stock==1,"garage restock")
    s.auto_power=0.
    tx.switch(v,true)
    v.vehicle_action("START")
    check(not v.motor.running,"battery blocks start")
    ui.perform("Jump start")
    v.vehicle_action("START")
    check(v.motor.running and s.auto_power<35 and w.life.cash==3750,"jump start then starter draw")
    v.motor.stop_engine()
    var cfg:=ConfigFile.new()
    cfg.set_value("vehicle","oil",{0:24.,1:155.})
    c.restore_service(cfg)
    check(c.oil()==24. and c.oil_by_model[1]==100.,"restore bounded oil")
    c.restore_service(ConfigFile.new())
    check(c.oil()==100.,"legacy profile default")
    var path:="user://maintenance_test.cfg"
    v.allow_save=true
    v.allow_load=true
    c.select_model(w.career.data.model)
    c.oil_by_model[c.trip_model]=42.
    s.auto_power=17.
    s.repair_stock=2
    s.oil_stock=0
    v.save_vehicle(path)
    c.change_oil()
    s.auto_power=100.
    s.repair_stock=0
    s.oil_stock=1
    v.load_vehicle(path)
    check(c.oil()==42. and s.auto_power==17. and not s.kit,"oil and battery persist without satellite kit")
    check(s.oil_stock==0 and s.repair_stock==2,"field supplies persist")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    get_tree().quit(failures)
