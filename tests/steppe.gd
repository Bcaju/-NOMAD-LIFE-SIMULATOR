extends Node

var failures := 0

func check(ok: bool, label: String) -> void:
    print("PASS: " if ok else "FAIL: ",label)
    if not ok: failures += 1

func _ready() -> void:
    if OS.get_environment("NOMAD_TEST") != "1":
        get_tree().quit(1)
        return
    var w = preload("res://scenes/world/open_world_v6.tscn").instantiate()
    add_child(w)
    w.terrain.vehicle = w.vehicle
    for i in range(5): await get_tree().physics_frame
    var h = w.household
    var v = w.vehicle
    v.freeze = true
    v.linear_velocity = Vector3.ZERO
    v.motor.stop_engine()
    w.choose("Door")
    w.choose("Trailer")
    w.choose("Plate")
    w.choose("Suspension")
    w.garage.update(1.0,h.s)
    check(w.garage.panels.Door.rotation.y < -1 and w.garage.trailer.visible and h.s.plate == 2027 and v.front_left.suspension_stiffness == 38,"garage actions")
    w.choose("Paint")
    var snapshot := ConfigFile.new()
    h.save(snapshot)
    w.career.data.model = 6
    h.sync_fittings()
    check(h.s.paint==0 and h.s.plate==2026 and not h.s.trailer and v.front_left.suspension_stiffness==28,"Porter starts with stock equipment")
    w.choose("Plate")
    w.choose("Plate")
    h.save(snapshot)
    w.career.data.model = 0
    h.restore(snapshot)
    check(h.s.paint==1 and h.s.plate==2027 and h.s.trailer and v.rear_right.suspension_stiffness==38,"UAZ equipment restored")
    w.career.data.model = 6
    h.sync_fittings()
    check(h.s.plate==2028 and not h.firm,"Porter equipment isolated")
    w.career.data.model = 0
    h.sync_fittings()
    w.life.cash = 30000
    v.position = w.ground(w.career.SITES.Town)
    w.choose("Deel")
    w.choose("Bankhar")
    w.choose("Job offer")
    w.choose("Work")
    w.choose("Work")
    check(h.s.Deel and h.s.Bankhar and w.life.cash == 30500,"clothes, dog, once daily wage")
    v.position = w.ground(w.career.SITES.Ger)
    w.choose("Wool")
    w.choose("Wool")
    w.choose("Feed")
    w.choose("Daily")
    w.choose("Daily")
    check(h.s.wool == 3 and h.s.badge == 1,"wool and daily reward")
    v.position = w.ground(w.career.SITES.Plot)
    w.choose("Buy plot")
    w.choose("Build ger")
    w.choose("Chair")
    w.choose("Solar")
    w.rider.set_walking(true)
    w.rider.position = v.position
    w.choose("Enter ger")
    w.choose("Stove")
    w.choose("Move chair")
    check(h.inside and w.interior.visible and h.s.heat > 0 and w.chair.position.x < 0,"interior, stove and furniture")
    w.choose("Enter ger")
    check(not h.inside and w.rider.position.distance_to(v.position) < 3,"leave ger")
    w.rider.set_walking(false)
    v.freeze = true
    v.linear_velocity = Vector3.ZERO
    w.life.clock = 2400
    h.tick(10)
    check(h.s.warmth < 100 and h.s.hunger < 100 and h.s.water < 100,"cold and hunger")
    w.countdown = 0
    await get_tree().process_frame
    await get_tree().process_frame
    h.s.wool = 0
    w.choose("Restore auto")
    check(h.s.wool == 3 and h.s.Solar and h.s.Deel,"separate autosave restore")
    w.choose("MN / EN")
    check(w.language=="en" and Settings.values.language=="en","language setting")
    w.choose("Trailer")
    w.traffic[0].position = v.position + Vector3.RIGHT*4
    w.choose("Tow")
    check(w.tow_target==0, "attach nearby traffic")
    w.choose("Tow")
    check(w.tow_target==-1,"release tow")
    w.life.clock = 260
    await get_tree().process_frame
    await get_tree().process_frame
    check(w.flood.visible,"seasonal flooding")
    v.position = w.ground(w.career.SITES.Plot)
    w.career.data.food=2
    w.choose("Name dog")
    w.choose("Feed dog")
    w.choose("Feed dog")
    check(h.s.dog_name==1 and h.s.dog_meal==h.day() and w.career.data.food==1,"name and feed dog once daily")
    h.s.power=0.1
    w.choose("Lamp")
    check(h.s.lamp,"switch on battery light")
    h.s.Solar=false
    h.tick(1)
    check(not h.s.lamp and h.s.power==0,"battery cutoff")
    w.life.clock=13*240
    w.life.stage=0
    w.life.herd=3
    check(not h.spring_lamb(),"unfed winter gives no bonus")
    w.life.clock=10*240
    v.position=w.ground(w.career.SITES.Ger)
    h.s.hay=3
    h.act("Feed")
    w.life.clock=13*240
    check(h.spring_lamb() and w.life.herd==4 and h.s.lamb==3,"winter feed earns one spring lamb")
    h.save(snapshot)
    h.restore(snapshot)
    w.life.clock=14*240
    check(not h.spring_lamb() and w.life.herd==4,"spring guard survives reload")
    get_tree().quit(failures)
