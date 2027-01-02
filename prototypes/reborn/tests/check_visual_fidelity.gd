extends SceneTree
const Scene=preload("res://immersion.tscn")
var world: Node3D
var ui: Control
var checks:=0
var fails:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
    checks+=1
    if not ok:
        fails+=1
        push_error(label)
func tap_at(p: Vector2) -> void:
    ui.route_touch(81,true,p)
    ui.route_touch(81,false,p)
func physical_tap(key: String) -> void:
    world.field_phone.tick(.5,true)
    var logical: Vector2=ui.phone_button(key).get_center()
    var pixel: Vector2=world.field_phone.screen_pixel(logical)
    var hit: Vector2=world.field_phone.screen_hit(pixel)
    check(hit.distance_to(logical)<.2,"Physical screen hit projects same control "+key)
    tap_at(pixel)
func children_named(parent: Node,name2: String) -> int:
    var count:=int(str(parent.name).begins_with(name2))
    for child in parent.get_children(): count+=children_named(child,name2)
    return count
func run() -> void:
    world=Scene.instantiate()
    root.add_child(world)
    world.set_touch(true)
    world.clock_running=false
    ui=world.touch_ui
    var car: RigidBody3D=world.vehicle
    car.override_controls=true
    car.test_controls=Vector3(0,0,1)
    for i in range(70): await physics_frame
    ui.open_phone()
    tap_at(ui.scaled_rect(ui.phone_mode_rect()).get_center())
    check(ui.phone_3d_mode,"3D control toggle")
    physical_tap("APP_BANK")
    check(ui.phone_page=="bank","Physical screen opens real bank")
    var before: int=world.economy.wallet
    physical_tap("AMOUNT_500")
    physical_tap("TRANSFER")
    check(world.economy.wallet==before-500 and world.economy.savings==500,"3D touch transfers same virtual money")
    physical_tap("HOME")
    physical_tap("APP_MAP")
    check(ui.phone_page=="map","3D touch navigates to actual map")
    var m: Rect2=ui.phone_area()
    var location: Vector2=ui.phone_map.to_world(m.get_center(),m)
    tap_at(world.field_phone.screen_pixel(m.get_center()))
    check(ui.phone_map.has_waypoint and ui.phone_map.waypoint.distance_to(location)<.2,"3D map tap creates real waypoint")
    physical_tap("CLEAR")
    check(not ui.phone_map.has_waypoint,"3D map clear")
    check(world.field_phone.screen_hit(Vector2(-1000,-1000)).x<0,"Outside screen rejected")
    physical_tap("CLOSE")
    check(ui.menu=="" and not ui.phone_3d_mode,"Physical close restores control")
    for b in world.settlement.buildings+[world.camp.store,world.camp.workshop]:
        check(children_named(b,"PlasterMasonry")==1,"One continuous exterior "+str(b.name))
        check(children_named(b,"CorrugatedRoof")==2 and children_named(b,"ClosedGables")==1,"Closed roof "+str(b.name))
        check(children_named(b,"GlazedWindow")>=9,"Windows on all facades "+str(b.name))
        var wall: MeshInstance3D=b.get_node("PlasterMasonry")
        check(wall.material_override.albedo_texture!=null and wall.material_override.normal_enabled,"Textured wall "+str(b.name))
        check(children_named(b,"EntryCanopy")==1,"Entry detailing "+str(b.name))
        var solids:=0
        for child in b.get_children():
            if child is StaticBody3D: solids+=1
        check(solids==1,"Existing building hull retained "+str(b.name))
    check(world.camp.architecture.wall_texture.get_width()==128,"Shared small texture")
    var model: Node3D=car.model
    check(model.telemetry!=null and model.detail_kind=="trail","Live telemetry on original trail")
    check(model.dust_parts.size()==4,"Four hinge-bound patina parts")
    for strip in model.dust_parts:
        check(str(strip.get_parent().name).begins_with("Hinge"),"Patina follows moving door")
    model.update_field_finish(10.0,40.0,"Mud",.3,0)
    check(model.dirt_amount>0 and model.dust_mat.albedo_color.a>0,"Road finish responds to driving")
    check(world.field_phone.handheld.live_display.mesh.size==Vector2(.069,.150),"Physical display geometry")
    check(model.steering_badge.text=="TRAIL","Trail-specific steering badge")
    check(world.economy.buy_model("steppe") and world.select_fleet("steppe") and car.model.steering_badge.text=="STEPPE","Compact gets its own steering badge")
    for i in range(90): await physics_frame
    world.economy.reward("delivery")
    world.economy.reward("delivery")
    check(world.economy.buy_model("khangai") and world.select_fleet("khangai") and car.model.steering_badge.text=="KHANGAI","Heavy SUV gets its own steering badge")
    car.engine_running=false
    car.engine_audio.update_engine(.1,0,0,false,false)
    await process_frame
    world.queue_free()
    await process_frame
    print("REBORN 3.2 Visual fidelity checks: ","PASS" if fails==0 else "FAIL"," (",checks," checks)")
    quit(0 if fails==0 else 1)
