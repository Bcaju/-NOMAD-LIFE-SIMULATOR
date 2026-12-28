extends Node

var failures := 0

func check(ok: bool, label: String) -> void:
    print("PASS: " if ok else "FAIL: ",label)
    if not ok: failures += 1

func _ready() -> void:
    var w = preload("res://scenes/world/open_world_v7.tscn").instantiate()
    add_child(w)
    for title in ["Сургууль","Эмнэлэг","Банк"]:
        check(w.get_node("District").get_node(title) is StaticBody3D, title+" town building")
    var fx = w.effects
    # Use bare ground outside the atlas so a new paved route cannot clear marks.
    for i in 170:
        fx.mark_tyre(0,Vector3(8200+i,0,0),Vector3.UP)
    check(fx.tracks.multimesh.visible_instance_count==160 and fx.next_mark==9,"bounded tire tracks")
    fx.mark_tyre(0,Vector3(9200,0,0),Vector3.UP)
    check(fx.next_mark==9,"no tire trail across teleport")
    var v = w.vehicle
    fx.mark_tyre(0,Vector3(9201,0,0),Vector3.UP,true)
    check(fx.next_mark==10 and fx.tracks.multimesh.use_colors,"snow strip in shared pool")
    var tread:Image=fx.tracks.multimesh.mesh.material.albedo_texture.get_image()
    check(tread.has_mipmaps() and tread.get_pixel(15,2).a<tread.get_pixel(15,9).a,"grooves in mud and snow tracks")
    v.water_depth=.24
    fx.update(w,true)
    check(fx.spray.mesh==fx.water_drop and fx.water_drop is SphereMesh,"ford uses round droplets")
    v.water_depth=0
    fx.update(w,true)
    check(fx.spray.mesh==fx.dry_drop,"dry particles restored after ford")
    var river:=Vector2(-5446,-694)
    v.road_ice=0.55
    v.condition.select_model(4)
    v.ice_step(5,river,true,0)
    check(v.ice_support and v.ice_stress==0,"light vehicle supported on ice")
    v.condition.select_model(1)
    v.ice_step(1,river,true,0)
    check(v.ice_support and v.ice_stress>0,"heavy vehicle stresses thin ice")
    v.ice_step(3,river,true,0)
    check(not v.ice_support and v.ice_hole==river,"fracture exposes water")
    v.ice_step(1,river+Vector2.RIGHT*9,true,0)
    check(v.ice_support,"fracture remains local")
    v.ice_step(1,river,true,0)
    check(not v.ice_support,"returning to hole exposes water")
    v.road_ice=1
    v.ice_step(46,river,true,0)
    check(v.ice_support and not v.ice_hole.is_finite(),"hole refreezes")
    v.road_ice=0
    v.ice_step(1,river,true,0)
    check(not v.ice_support,"thaw restores water")
    v.condition.select_model(0)
    var drive=v.transmission
    drive.impact(6)
    check(drive.damage==0 and drive.rack_response()==1,"small bump spares steering")
    drive.impact(35)
    check(drive.wear>0 and drive.rack_response()<1,"impact wears tyres and slows steering")
    drive.impact(22,3)
    check(drive.flat==3 and drive.tyre_factor(3)<drive.tyre_factor(2),"puncture only hit corner")
    check(not drive.change_tyre(2,true,false) and not drive.change_tyre(0,false,false) and not drive.change_tyre(0,true,true),"spare requires stationary parked engine off")
    var snapshot:=ConfigFile.new()
    drive.save(snapshot)
    drive.service()
    drive.restore(snapshot)
    check(drive.flat==3 and drive.change_tyre(0,true,false) and not drive.spare,"saved puncture accepts spare")
    drive.impact(25,0)
    check(not drive.change_tyre(0,true,false),"single spare consumed")
    drive.service()
    check(drive.flat==-1 and drive.spare,"service replaces spare")
    check(drive.wear==0 and drive.rack_response()==1,"service restores steering")
    v.freeze = true
    v.linear_velocity = Vector3.ZERO
    w.terrain.vehicle = v
    var p = w.progress
    var tx = v.transmission
    w.toggle()
    w.use("Automatic")
    w.use("Lock")
    w.use("Pressure -")
    check(tx.automatic and tx.locked and tx.select_gear(24,1)==2 and tx.select_gear(12,2)==1 and tx.select_gear(12,-1)==-1,"auto up/down and reverse")
    var base: float = tx.grip(1)
    tx.wear = 80
    check(tx.grip(1)<base and tx.pressure<2.2,"tyre wear and pressure")
    w.career.data.land = true
    var plot: Vector2 = w.career.SITES.Plot
    p.d.stock = 10
    check(p.build("Well",plot) and not p.build("Wall",plot) and not p.build("Table",Vector2.ZERO),"placement and overlap")
    check(p.build("Grid",plot+Vector2(8,0)) and p.build("Farm",plot+Vector2(16,0)),"utilities")
    v.position = w.ground(plot)
    for action in ["Pump","Charge","Tractor","Plough","Sow","Combine","Harvest"]: w.use(action)
    check(p.d.grain==0 and p.d.field==2,"early harvest blocked")
    w.life.clock += 121
    for action in ["Harvest","Mill","Mill"]: w.use(action)
    check(p.d.grain==6 and p.d.flour==2 and p.d.power==2,"harvest and mill")
    v.position = w.ground(w.career.SITES.Market)
    var cash: int = w.life.cash
    w.use("Sell")
    w.use("Sell")
    check(w.life.cash==cash+3200,"single sale payout")
    w.use("Mode")
    cash = w.life.cash
    var routes := {}
    for i in range(60):
        var origin: String = p.stop()
        v.position = w.ground(w.career.SITES[origin])
        p.mission()
        routes[origin+"-"+p.stop()] = true
        v.position = w.ground(w.career.SITES[p.stop()])
        p.mission()
    p.mission()
    check(p.d.quest==60 and routes.size()==60 and w.life.cash==cash+237000,"60 unique routes and final reward cap")
    var cfg := ConfigFile.new()
    p.save(cfg)
    p.d.quest = 1
    p.structures.clear()
    p.restore(cfg)
    check(p.d.quest==60 and p.has("Farm"),"mission and farm restore")
    w.household.s.water = 0
    p.tick(1)
    check(p.d.sick and p.d.health<100,"dehydration")
    w.life.clock = 2160
    p.tick(10)
    check(p.d.snow>0,"snow cover")
    w.life.clock = 0
    p.tick(100)
    check(p.d.snow==0,"snow melts")
    w.rider.set_walking(true)
    w.rider.velocity=Vector3.ZERO
    w.rider.position=w.villagers[0].position
    var before_delivery:int=w.life.cash
    w.drive_hud.perform("Parcel")
    check(p.d.parcel and w.career.target=="Market","collect NPC parcel")
    w.rider.position=w.ground(w.career.SITES.Market)
    w.drive_hud.perform("Parcel")
    w.drive_hud.perform("Parcel")
    check(not p.d.parcel and w.life.cash==before_delivery+1800,"daily parcel paid once")
    w.rider.set_walking(false)
    w.use("Map")
    check(w.menu.visible and not w.screen.visible,"phone routes")
    for i in range(8): await get_tree().process_frame
    get_tree().quit(failures)
