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
    await get_tree().process_frame
    get_tree().root.add_child(w)
    get_tree().current_scene=w
    for i in 60: await get_tree().physics_frame
    var r=w.ikhtamir
    check(w.pasture.has_node("IkhtamirFord") and w.terrain.material.get_shader_parameter("autumn_trip"),"Ikhtamir camp and autumn terrain")
    check(w.terrain.ford_water.get_shader_parameter("grain_map")==w.terrain.material.get_shader_parameter("grain_map"),"river and steppe share grain tile")
    check(w.pasture.f.meshes.has("shore1") and w.pasture.f.meshes.has("shore-1"),"two batched banks")
    var v=w.vehicle
    var controls=v.mobile_controls
    controls.set_physics_process(false)
    controls.set_process(false)
    v.transmission.switch(v,true)
    v.motor.start_engine()
    v.transmission.select_range(v,"D")
    var touched:=0
    var partial:=false
    var muddy:=false
    var checked_dust:=false
    for frame in 9000:
        await get_tree().physics_frame
        var mask:int=w.effects.wet_mask
        touched|=mask
        if mask!=0 and mask!=15: partial=true
        if w.effects.rut_mask!=0: muddy=true
        if not checked_dust and v.position.x< -85 and v.position.x> -220 and v.rear_left.is_in_contact() and v.rear_right.is_in_contact() and v.linear_velocity.length()>5 and not w.terrain.SurfaceProfile.paved(v.position.x,v.position.z) and absf(v.position.z-w.terrain.trip_center(v.position.x))<2:
            var previous_wet:float=v.road_wet
            var previous_ice:float=v.road_ice
            v.road_wet=0.
            v.road_ice=1.
            w.effects.update(w,true)
            check(not w.effects.plumes[0].emitting and not w.effects.plumes[1].emitting,"ice suppresses dust")
            v.road_ice=0.
            w.effects.update(w,true)
            var clouds=w.effects.plumes
            check(clouds[0].emitting and clouds[1].emitting and clouds[0].global_position.distance_to(clouds[1].global_position)>1.,"dust from separate rear contacts")
            v.road_wet=.8
            w.effects.update(w,true)
            check(not clouds[0].emitting and not clouds[1].emitting,"wet track suppresses dust")
            v.road_wet=previous_wet
            v.road_ice=previous_ice
            checked_dust=true
        var offset:Vector2=w.map.destination-r.position()
        if r.stage==r.Stage.EAST and r.position().x> -315:
            var ahead:float=minf(-26,r.position().x-12)
            offset=Vector2(ahead,w.terrain.trip_center(ahead))-r.position()
        var speed:float=v.linear_velocity.length()
        var angle:=wrapf(atan2(offset.x,offset.y)-v.rotation.y,-PI,PI)
        controls.steering_input=clampf(angle*2,-1,1)
        var stopping:bool=r.stage in [r.Stage.PUMP,r.Stage.HOME] and offset.length()<7
        var limit:=5.0 if absf(angle)>0.4 or w.map.destination.distance_to(r.position())<25 else 10.0
        controls.gas=1 if speed<limit and not stopping else 0
        controls.braking=1 if stopping or speed>limit+2 else 0
        if frame%600==0: print("Trip ",frame," ",r.stage," ",v.position)
        if stopping and speed<0.3 and r.stage==r.Stage.PUMP:
            v.motor.stop_engine()
            w.drive_hud.perform("Context")
            v.motor.start_engine()
            v.transmission.select_range(v,"D")
        if r.stage==r.Stage.DONE: break
    check(touched==15 and partial,"individual wheels enter and leave water")
    check(w.effects.wet_mask==0 and not w.terrain.ford_water.get_shader_parameter("active_wake"),"wake stops on shore")
    check(checked_dust,"tested dry and wet road")
    check(muddy,"wet approach throws mud")
    print("Trip distance ",r.driven," m")
    check(r.stage==r.Stage.DONE,"LC80 drives to camp using pedals and steering")
    check(r.driven>480 and r.driven<650,"LC80 trip within expected distance")
    if failures:
        get_tree().quit(failures)
        return
    check(w.pasture.crossing_time>0 and w.pasture.crossing.size()==4,"sheep cross approach road")
    check(w.sun_time>0.75 and v.headlights and w.porch.visible and w.pasture.beacon.visible and w.household.s.heat>0,"night arrival with headlights and lit camp")
    var hud=w.drive_hud
    check(hud.sheet.visible and hud.sheet_title.text==r.summary and controls.blocked,"trip summary blocks pedals")
    hud.perform("Continue")
    hud.refresh()
    check(not hud.sheet.visible and not controls.blocked,"free driving after arrival")
    hud.perform("Trip")
    check(hud.sheet_title.text==r.summary,"reopen trip receipt")
    var tree:=get_tree()
    hud.perform("Replay")
    await tree.scene_changed
    var second=tree.current_scene
    check(second.ikhtamir.stage==0 and second.life.cash==10000 and second.vehicle.condition.fuel>11.9,"clean replay")
    check(not second.vehicle.allow_save and not second.vehicle.allow_load,"isolated replay")
    second.gps=false
    second.drive_hud.perform("Route")
    check(second.gps and second.career.target=="Fuel","restore trip guidance")
    second.drive_hud.perform("Main menu")
    await tree.scene_changed
    check(tree.current_scene.scene_file_path=="res://scenes/start.tscn" and not tree.has_meta("showroom_launch"),"return to showroom")
    tree.quit(failures)
