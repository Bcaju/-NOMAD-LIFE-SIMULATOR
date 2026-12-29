extends Node
var failures:=0
func check(ok:bool,label:String) -> void:
    print("PASS: " if ok else "FAIL: ",label)
    if not ok: failures+=1

func _ready() -> void:
    if OS.get_environment("NOMAD_TEST")!="1":
        get_tree().quit(1)
        return
    get_tree().set_meta("showroom_launch",{"kind":"ikhtamir","model":4,"place":"Town"})
    var w=preload("res://scenes/world/open_world_v7.tscn").instantiate()
    add_child(w)
    for i in 12: await get_tree().physics_frame
    var road=w.terrain
    check(road.trail_relief(-348.,0.)==0. and road.trail_relief(-26.,0.)==0. and road.trail_relief(-99.,12.)==0.,"flat ford, turnoff and unmodified fields")
    var peak:=0.
    var separate:=false
    for x in range(-300,-60):
        peak=maxf(peak,absf(road.trail_relief(x,0.)))
        var z:float=road.trip_center(x)
        if road.rut_water(x,z-.81)>.7 and road.rut_water(x,z+.81)<.1: separate=true
        if road.rut_water(x,z)>0: check(false,"wet center strip")
    check(peak>.09 and peak<=.121,"bounded track relief")
    check(separate,"independent left and right pools")
    check(w.effects.plumes.size()==2 and not w.effects.plumes[0].emitting,"two idle dust emitters")
    var r=w.ikhtamir
    var v=w.vehicle
    check(w.career.data.model==1 and not v.allow_save and r.position().distance_to(w.career.SITES.Town)<1,"isolated LC80 start")
    check(w.career.target=="Fuel" and w.career.SITES.Plot==r.CAMP,"demo homestead and GPS")
    var terrain=w.terrain
    check(absf(terrain.trip_center(-26)+76)<.01 and absf(terrain.trip_center(-457)-110)<1,"track meets pavement and camp")
    check(terrain.valley_rise(-220,210)>10 and terrain.valley_rise(-348,90)==0 and terrain.valley_rise(-120,220)==0,"ridge respects ford and lake")
    check(terrain.tuft.get_faces().size()==36,"shared twelve-blade tuft")
    check(not terrain.show_waypost(Vector2(-348,90)) and terrain.show_waypost(Vector2(1800,2100)),"only hide national labels near isolated valley")
    var flora=terrain.khangai
    check(flora.meshes.size()==5 and flora.habitat(terrain,-340,90)==-1,"shared flora and clear ford")
    check(flora.habitat(terrain,-215,terrain.trip_center(-215)+6)==4,"verge wildflowers")
    check(flora.habitat(terrain,-457,110)==-1 and flora.habitat(terrain,-120,220)==-1,"camp and lake exclusions")
    check(flora.meshes[3].get_surface_count()==1 and flora.meshes[3].get_faces().size()>4*9*9,"granite and talus share a single mesh")
    var full:=StaticBody3D.new()
    var lite:=StaticBody3D.new()
    var repeat:=StaticBody3D.new()
    for tile in [full,lite,repeat]:
        tile.position=Vector3(-200,0,100)
        flora.scatter(terrain,tile,73,tile==lite)
    var forest_count:=0
    var stable:=true
    var clear:=true
    for batch in full.get_children():
        if batch.name not in ["Pines","Larches"]: continue
        var clone=repeat.get_node(NodePath(str(batch.name)))
        for j in batch.multimesh.instance_count:
            var item:Transform3D=batch.multimesh.get_instance_transform(j)
            stable=stable and item==clone.multimesh.get_instance_transform(j)
            var point:=item.origin+full.position
            clear=clear and flora.habitat(terrain,point.x,point.z) in [0,1]
            forest_count+=1
    check(forest_count>0 and stable and clear,"repeatable forest placement outside exclusions")
    var budget:=0
    for batch in lite.get_children(): budget+=batch.multimesh.instance_count
    check(budget<=38,"light terrain stays within scatter budget")
    for tile in [full,lite,repeat]: tile.free()
    var wildlife=w.pasture.get_node("ValleyLife")
    var water=wildlife.sound(false)
    var chirp=wildlife.sound(true)
    check(water.loop_end==36000 and water.data.size()==72000 and water.data.decode_s16(500)!=0,"looped river PCM")
    check(chirp.loop_mode==AudioStreamWAV.LOOP_DISABLED and chirp.data.size()==12000 and chirp.data.decode_s16(3000)!=0,"one shot bird call")
    var hour:float=w.sun_time
    var parked_before:Vector3=v.position
    v.position=wildlife.position
    w.sun_time=.5
    wildlife._process(.1)
    var point_before:Vector3=wildlife.flock[0].position
    wildlife._process(.2)
    check(wildlife.visible and wildlife.flock[0].position!=point_before,"daylight flight")
    w.sun_time=.9
    wildlife._process(.1)
    check(not wildlife.visible,"flock rests at night")
    w.sun_time=hour
    v.position=parked_before
    var contained:=true
    for step in 60:
        w.pasture.forage(.5)
        for horse in w.pasture.paddock:
            if horse.position.z<=85 or horse.position.z>=97: contained=false
    check(contained and w.pasture.paddock.size()==3,"horses remain in paddock")
    var old_time:float=w.life.clock
    var old_low:bool=Settings.values.performance_mode
    Settings.values.performance_mode=false
    w.life.clock=70.
    w.climate()
    w.update_storm(9.)
    check(w.flash==1. and w.thunder_delay>1.,"lightning precedes thunder")
    w.update_storm(.7)
    check(w.flash==0 and w.thunder_delay>0,"single brief flash")
    w.update_storm(1.2)
    check(w.thunder_delay<0 and w.rumble().data.size()==72000,"delayed thunder PCM")
    w.life.clock=180.
    w.climate()
    check(w.get_node("World/WorldEnvironment").environment.fog_density>=.009,"valley mist")
    w.life.clock=2580.
    w.climate()
    check(w.storm and w.precipitation.gravity.x>3 and w.precipitation.gravity.z!=0,"gusting blizzard")
    Settings.values.performance_mode=true
    w.life.clock=70.
    w.climate()
    w.update_storm(9.)
    check(not w.precipitation.emitting and w.flash==0,"light mode avoids storm effects")
    Settings.values.performance_mode=old_low
    w.life.clock=old_time
    w.climate()
    var c=w.career
    var original_coat:Dictionary=c.data.duplicate(true)
    c.deposits(10.,12.,0,true,false)
    check(c.data.dirt>65 and c.data.tyre_mud==1.,"mud collects faster on rubber")
    var dirt_before:float=c.data.dirt
    c.deposits(5.,0.,1,false,false)
    check(c.data.dirt<dirt_before and c.data.tyre_mud<1.,"rain rinses parked vehicle")
    c.deposits(12.,0.,3,false,false)
    check(c.data.coat_snow>.5,"snow accumulates on parked roof")
    c.select_vehicle(6)
    check(c.data.dirt==0 and c.data.tyre_mud==0 and c.data.coat_snow==0,"Porter starts clean after muddy LC80")
    var parked_save:=ConfigFile.new()
    c.save(parked_save)
    c.parked_coats.clear()
    c.restore(parked_save)
    c.select_vehicle(1)
    check(c.data.dirt>60 and c.data.tyre_mud>.5 and c.data.coat_snow>.5,"parked LC80 deposits survive reload")
    var road_before:float=v.road_snow
    v.motor.stop_engine()
    c.perform("Wash",c.SITES.Wash,0.,false)
    c.perform("Wash",c.SITES.Wash,0.,false)
    c.deposits(1.,0.,3,false,false)
    check(w.life.cash==9800 and c.data.dirt==0 and c.data.tyre_mud==0 and c.data.coat_snow==0 and v.road_snow==road_before,"one wash clears vehicle only and charges once")
    c.parked_coats.clear()
    c.data=original_coat
    c.rinse_time=0.
    c.target="Fuel"
    w.life.cash=10000
    var street=w.get_node("District/SoumStreet")
    check(street.lights.size()==2 and w.get_node("District/Сургууль").get_child(0).shape.size.y>7,"school and street lighting")
    street.set_night(true)
    check(street.lights[0].visible==(not Settings.values.performance_mode),"street light at night")
    street.set_night(false)
    check(not street.lights[0].visible,"street light off by day")
    var level:=true
    for rect:Rect2 in terrain.SurfaceProfile.STREETS:
        for i in 20:
            var point:=rect.position+rect.size*Vector2((i+.5)/20.,(i+.5)/20.)
            if not terrain.SurfaceProfile.paved(point.x,point.y) or absf(terrain.terrain_height(point.x,point.y)-street.position.y)>.01: level=false
    check(level,"level paved town streets")
    var open_link:=true
    for part in w.get_node("District").get_children():
        if part is MeshInstance3D and part.mesh is CylinderMesh:
            var radius:float=maxf(part.mesh.top_radius,part.mesh.bottom_radius)
            if absf(part.position.z+76)<radius+4.5: open_link=false
        if part is MeshInstance3D and part.mesh is BoxMesh:
            if part.position.x>46 and part.position.x<62 and absf(part.position.z+76)<5: open_link=false
    check(open_link,"ger fences clear the link to the residential street")
    var clear_deck:=true
    for x in range(-374,-345):
        var h:float=terrain.terrain_height(x,0)
        if absf(h+2.49)>.001 or not terrain.SurfaceProfile.paved(x,0) or terrain.SurfaceProfile.water_depth(Vector3(x,h,0))>0:
            clear_deck=false
    check(clear_deck and w.has_node("ValleyBridge"),"dry paved bridge deck across channel")
    var rails:=0
    for part in w.get_node("ValleyBridge").get_children():
        if part is CollisionShape3D and absf(part.position.z)-part.shape.size.z*.5>3.: rails+=1
    check(rails==2,"bridge rails leave two lanes open")
    var pass_z:=-3590.
    var pass_pos:=Vector3(terrain.road_center(pass_z),0,pass_z)
    terrain.update_chunks(pass_pos)
    var posts:=false
    for chunk in terrain.chunks.values():
        if chunk.has_node("RoadPosts"): posts=true
    check(posts,"pass markers load with terrain")
    terrain.update_chunks(v.position)
    var continuous:=true
    var grade_ok:=true
    for x in range(-230,0):
        var h:float=terrain.terrain_height(x,terrain.trip_center(x))
        if absf(h-terrain.terrain_height(x+1,terrain.trip_center(x+1)))>.15: grade_ok=false
    check(grade_ok,"gentle grade from station onto dirt track")
    for x in range(-457,-25):
        var z:float=terrain.trip_center(x)
        if flora.habitat(terrain,x,z)!=-1 or terrain.valley_rise(x,z)>0 or terrain.surface_at(x,z)!=0 or absf(z-terrain.trip_center(x-1))>1.1: continuous=false
    check(continuous,"continuous dirt grip from junction through ford")
    w.climate()
    check(w.valley_sky.get_shader_parameter("overcast")>0 and w.valley_sky.get_shader_parameter("grain_map")==terrain.material.get_shader_parameter("grain_map"),"shared rain cloud field")
    var low:bool=Settings.values.performance_mode
    Settings.values.performance_mode=true
    w.climate()
    check(not w.valley_sky.get_shader_parameter("detailed") and terrain.material.get_shader_parameter("sky_light")==0.,"performance mode disables cloud sampling")
    var pos:=Vector3(r.FORD.x,-3.8,r.FORD.y)
    w.terrain.update_chunks(pos)
    var tile=w.terrain.chunks[w.terrain.get_chunk_position(pos)]
    check(tile.has_node("RiverSurface") and tile.get_node("RiverSurface").material_override==w.terrain.ford_water,"ford visible in low detail")
    var channel_open:=false
    for vertex in tile.get_node("TerrainVisual").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
        var q:Vector3=tile.position+vertex
        if absf(q.x+360)<.01 and absf(q.z)<.01 and q.y< -3.8: channel_open=true
    check(channel_open and w.has_node("ValleyBridge/Deck"),"open water below separate bridge collider")
    var submerged:=0
    for k in [Vector2i(96,100),Vector2i(96,101)]:
        var body=terrain.chunks[k]
        for vertex in body.get_node("TerrainVisual").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
            var point:Vector3=body.position+vertex
            if is_equal_approx(point.z,100.) and absf(point.x+348.)<=4. and point.y< -3.8:
                submerged+=1
    check(submerged>=6,"both chunk edges preserve submerged channel")
    Settings.values.performance_mode=low
    w.terrain.update_chunks(v.position)
    r.buy()
    check(w.life.cash==10000,"no remote purchase")
    v.position=w.ground(w.career.SITES.Fuel)
    v.linear_velocity=Vector3.RIGHT
    r.buy()
    check(w.life.cash==10000,"no moving purchase")
    v.linear_velocity=Vector3.ZERO
    v.motor.stop_engine()
    var initial_fuel:float=v.condition.fuel
    var food_before:int=w.career.data.food
    w.rider.set_walking(true)
    w.rider.velocity=Vector3.ZERO
    w.rider.position=w.ground(Vector2(24,-105))
    r.serve("Groceries")
    check(w.life.cash==10000,"shop rejects purchase outside")
    w.rider.position=w.ground(Vector2(24,-108))
    r.tick()
    w.drive_hud.perform("Context")
    check(w.rider.first_person and w.career.data.food==food_before+1 and w.life.cash==9500 and w.career.target=="Fuel","shop food and route")
    check(w.drive_hud.food_pack.visible,"pack available at shop")
    w.drive_hud.perform("FoodPack")
    check(w.life.cash==8000 and w.career.data.food==food_before+4 and w.career.target=="Fuel","pack purchase")
    w.career.data.food=48
    w.drive_hud.perform("FoodPack")
    check(w.life.cash==8000 and w.career.data.food==48,"pack capacity atomic")
    w.career.data.food=food_before
    w.rider.position=w.ground(Vector2(58,-131.5))
    w.drive_hud.perform("FoodPack")
    check(not w.drive_hud.food_pack.visible and w.life.cash==8000,"reject remote pack")
    check(w.find_children("ParkedShell","Node3D",true,false).size()==2,"parked fleet")
    r.tick()
    w.progress.d.health=55.
    w.life.cash=500
    w.drive_hud.perform("Context")
    check(w.life.cash==500 and w.progress.d.health==55,"clinic reserves fuel money")
    w.life.cash=9500
    w.drive_hud.perform("Context")
    w.drive_hud.perform("Context")
    check(w.life.cash==9000 and w.progress.d.health==100 and not r.shop_view,"clinic charges once")
    w.rider.position=w.ground(Vector2(6,-64))
    var price:int=w.household.fuel_price()
    w.drive_hud.perform("Context")
    r.serve("HandPump")
    check(w.life.cash==9000-price and is_equal_approx(v.condition.fuel,initial_fuel+20) and r.stage==r.Stage.EAST,"foot pump charges once")
    w.rider.set_walking(false)
    v.condition.fuel=initial_fuel
    w.career.data.food=food_before
    w.life.cash=10000
    r.stage=r.Stage.PUMP
    r.guide()
    var sample:=ConfigFile.new()
    var path:="user://trip_isolation_test.cfg"
    sample.set_value("vehicle","fuel",2.0)
    check(sample.save(path)==OK,"create isolated test profile")
    var original:=FileAccess.get_sha256(path)
    v.load_vehicle(path)
    v.save_vehicle(path)
    check(is_equal_approx(v.condition.fuel,initial_fuel) and FileAccess.get_sha256(path)==original,"demo ignores load and save requests")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    v.motor.start_engine()
    r.buy()
    check(r.stage==r.Stage.PUMP and w.life.cash==10000,"engine must be stopped to pay")
    v.motor.stop_engine()
    var cost=w.household.fuel_price()
    w.drive_hud.perform("Context")
    r.buy()
    check(w.life.cash==10000-cost and is_equal_approx(v.condition.fuel,initial_fuel+20.0) and r.stage==r.Stage.EAST,"pay once via HUD")
    v.position=w.ground(r.CAMP)
    r.tick()
    check(r.stage==r.Stage.EAST,"camp shortcut rejected")
    v.position=w.ground(r.FORD+Vector2(12,0))
    r.tick()
    v.position=w.ground(r.FORD-Vector2(8,0))
    r.tick()
    check(r.stage==r.Stage.EAST,"jump across water rejected")
    for offset in [12,6,1,-2,-8]:
        v.position=w.ground(r.FORD+Vector2(offset,0))
        v.water_depth=v.SurfaceProfile.water_depth(v.position)
        r.tick()
    check(r.stage==r.Stage.HOME and w.career.target=="Plot","wet ford and west bank")
    v.position=w.ground(r.CAMP+Vector2(9,0))
    r.tick()
    check(r.stage==r.Stage.DONE and not w.gps,"park at camp")
    check(w.drive_hud.sheet.visible and r.summary.contains(str(w.life.cash)),"receipt includes remaining cash")
    get_tree().quit(failures)
