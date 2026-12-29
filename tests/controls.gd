extends Node

var failures := 0
var gallery := false
var w
var v
var ui
var pad
var tx

func check(ok:bool,name_:String) -> void:
    print("PASS: " if ok else "FAIL: ",name_)
    if not ok: failures += 1

func capture(key:String) -> void:
    if not gallery: return
    for i in range(3): await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var shot := get_viewport().get_texture().get_image()
    check(shot.save_png("res://build/"+key+".png")==OK,"capture "+key)

func touch(id:int, p:Vector2, pressed:bool) -> void:
    var e := InputEventScreenTouch.new()
    e.index=id
    e.position=p
    e.pressed=pressed
    get_viewport().push_input(e,true)

func _ready() -> void:
    check(is_equal_approx(Settings.adjust_scale(0.75,0.75,20,30),0.65),"adaptive resolution drops under load")
    for j in 3: check(is_equal_approx(Settings.adjust_scale(0.65,0.75,30,30),0.65),"wait for stable frame rate")
    check(is_equal_approx(Settings.adjust_scale(0.65,0.75,30,30),0.70),"adaptive resolution recovers gradually")
    check(is_equal_approx(Settings.adjust_scale(0.25,0.25,10,30),0.25),"respect manual resolution ceiling")
    gallery = "--gallery" in OS.get_cmdline_user_args()
    var home = preload("res://scripts/steppe/start.gd").new()
    add_child(home)
    home.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for language in ["mn","en"]:
        home.language = language
        home.translate_menu()
        await get_tree().process_frame
        await get_tree().process_frame
        check(get_viewport().get_visible_rect().encloses(home.column.get_global_rect()),"home fits "+language)
        if language=="mn":
            await get_tree().create_timer(0.2).timeout
            await capture("00-home")
    home.language = "mn"
    var sleeve = home.showroom.builder.f.meshes["sleeve"]
    check(sleeve.get_aabb().size.y < 0.85,"sleeve excludes cached leg vertices")
    for page in ["garage","driver","mode","jobs","spawn"]:
        home.navigate(page)
        await get_tree().create_timer(0.21).timeout
        check(get_viewport().get_visible_rect().encloses(home.column.get_global_rect()),"layout "+page)
        await capture("showroom-"+page)
    home.navigate("garage")
    home.select_car(1)
    check(home.page=="lc80","LC80 opens trim selector")
    for grade in [1,2,0]:
        home.column.get_child(3+grade).pressed.emit()
        check(home.showroom.preview_grade==grade and home.lc_grade==grade,"showroom preview "+str(grade))
    home.column.get_child(6).pressed.emit()
    for style in [1,2,0]:
        home.column.get_child(3+style).pressed.emit()
        check(home.lc_cabin==style and home.showroom.interior.style==style and home.lc_grade==0,"independent showroom interior "+str(style))
        await get_tree().create_timer(.25).timeout
        var cabin=home.showroom.interior
        var finish=cabin.material([Color("#806047"),Color("#211f22"),Color("#363c40")][style])
        check(finish.albedo_texture!=null and finish.uv1_triplanar and is_equal_approx(finish.roughness,[.68,.46,.84][style]),"LC80 textured dash "+str(style))
        await capture("v17-preview-"+str(style))
    home.navigate("garage")
    check(home.showroom.pivot.visible and home.showroom.interior==null,"restore showroom exterior")
    for model in home.CARS:
        home.select_car(model)
        await get_tree().process_frame
        check(home.showroom.vehicle.is_visible_in_tree() and home.model==model,"display vehicle "+str(model))
    home.free()
    # Range taps below assume the exterior camera, even after a previous test saved cockpit mode.
    Settings.values.camera_mode=0
    w = preload("res://scenes/world/open_world_v7.tscn").instantiate()
    add_child(w)
    if gallery:
        Settings.values.resolution = 2
        Settings.values.render_scale = 100
        Settings.apply_settings()
    v = w.vehicle
    ui = w.drive_hud
    pad = v.mobile_controls
    tx = v.transmission
    w.terrain.vehicle = v
    for i in range(5): await get_tree().physics_frame
    v.freeze = true
    v.linear_velocity = Vector3.ZERO
    ui.refresh()
    var garage_height: float = w.terrain.terrain_height(12,-95)
    check(is_equal_approx(garage_height,w.terrain.terrain_height(8,-65)) and w.terrain.surface_at(20,-80)==0,"flat service area")
    check(not v.actions.visible and not v.get_node("HUD").visible and not w.get_node("ContractHUD").visible,"collapsed HUD")
    Settings.values.small_hud=true
    ui.refresh()
    check(ui.gauge.custom_minimum_size.x==116 and not ui.gauge.text.contains("rpm"),"compact readout")
    Settings.values.small_hud=false
    ui.refresh()
    var icons=ui.shortcuts
    check(icons.buttons.size()==28 and icons.is_visible_in_tree(),"driving shortcut bank")
    for k in ["Left","Right","Hazard"]:
        icons.buttons[k].pressed.emit()
        check(v.indicator==icons.FLASH[k],"direct signal "+k)
        icons.buttons[k].pressed.emit()
    check(v.indicator==0,"cancel indicator")
    check(not icons.buttons["Trailer"].visible and icons.buttons["Hazard"].visible,"collapsed shortcuts")
    icons.more.pressed.emit()
    check(icons.buttons.values().all(func(b):return b.visible),"all shortcuts accessible")
    check(icons.buttons["Left"].position.y>=pad.wheel_area.end.y,"signals below wheel")
    await capture("01-shortcuts")
    icons.more.pressed.emit()
    check(not icons.buttons["Trailer"].visible,"collapse secondary icons")
    var clean:=true
    for key in icons.buttons:
        var rect:Rect2=icons.buttons[key].get_global_rect()
        for area in [pad.wheel_area,pad.gas_area,pad.clutch_area,pad.brake_area,pad.gear_area,pad.hand_area]:
            if rect.intersects(area): clean=false
    check(clean,"shortcuts clear pedals, gearbox and wheel")
    await capture("01-manual")
    ui.perform("Service")
    check(ui.sheet_title.text.contains("ACC") and ui.grid.get_child_count()==9,"field service panel")
    await capture("v105-service")
    ui.perform("Close")
    ui.perform("Menu")
    await get_tree().create_timer(0.2).timeout
    await capture("00-menu")
    ui.perform("Drive")
    ui.perform("Trail")
    check(ui.grid.get_child_count()==12 and ui.sheet_title.text.contains("bar"),"trail panel")
    var line=ui.recovery_line
    line.update_bog(4,true,true,true)
    check(line.bog>0 and line.bog<0.5,"low gear limits bogging")
    line.update_bog(4,true,true,false)
    check(line.bog==1,"prolonged spin digs into soft ground")
    line.update_bog(4,false,false,false)
    check(line.bog==0,"firm ground resets bogging")
    var prev_lock:bool=tx.locked
    ui.perform("Lock")
    check(tx.locked!=prev_lock,"trail diff lock")
    ui.perform("Lock")
    ui.perform("Panels")
    check(ui.grid.get_child_count()==11 and ui.sheet_title.text.contains("УБА"),"equipment menu and plate")
    await capture("equipment-59")
    ui.perform("Pack")
    ui.perform("Estate")
    check(ui.grid.get_child_count()==11 and ui.grid.get_child(3).text.begins_with(ui.title("Winter pen")) and ui.sheet.visible and ui.grid.get_child(2).text.begins_with(ui.title("Garage+")),"estate controls include workshop")
    await capture("estate-59")
    ui.perform("Close")
    ui.perform("Phone")
    check(ui.handset.visible and pad.blocked and not ui.compact.visible,"open phone blocks driving HUD")
    await capture("18-phone")
    for page in ["Банк","Зар","Цаг агаар"]:
        ui.handset.show_page(page)
        await capture("integrated-"+page)
    ui.handset.show_page("home")
    ui.handset.act("sat")
    await capture("19-starlink")
    ui.handset.close()
    check(not pad.blocked and ui.compact.visible,"phone restores driving controls")
    check(ui.models.models.keys()==[0],"defer unselected bodies")
    for title in ["Сургууль","Эмнэлэг","Банк"]:
        var site=w.get_node("District/"+title)
        check(site.get_child_count()==3 and site.get_child(0) is CollisionShape3D and site.get_child(1).mesh.get_surface_count()==1,"batched building "+title)
    check(w.get_node("District").people.size()==4 and w.career.SITES.has("Wash"),"district pedestrians and wash bay")
    check(v.road_audio.PAVED.loop and v.road_audio.GRAVEL.loop and v.road_audio.PAVED!=v.road_audio.GRAVEL,"separate rolling loops")
    check(v.road_audio.Surface.paved(20,-84) and not v.road_audio.Surface.paved(0,0),"yard and dirt surface audio")
    check(v.road_audio.START.get_length()>1 and v.road_audio.STOP.get_length()>1 and v.road_audio.DOOR.get_length()>1 and v.horn.stream.get_length()>0.5,"sound effects imported")
    var default_rect:Rect2=pad.wheel_area
    Settings.values.touch_size=80
    Settings.values.wheel_inset=40
    Settings.values.pedal_lift=30
    pad.layout_controls()
    check(pad.wheel_area.size.x<default_rect.size.x and pad.wheel_area.get_center().x>default_rect.get_center().x,"adjustable control size and position")
    check(not pad.hand_area.intersects(pad.clutch_area) and not pad.hand_area.intersects(pad.gear_area),"handbrake clearance")
    Settings.values.touch_size=100
    Settings.values.wheel_inset=0
    Settings.values.pedal_lift=0
    pad.layout_controls()
    touch(13,pad.hand_area.get_center(),true)
    check(pad.hand_held(),"hold handbrake")
    touch(13,pad.hand_area.get_center(),false)
    check(not pad.hand_held(),"release handbrake")
    ui.perform("High")
    var high_power:float=v.lamps[0].light_energy
    check(v.high_beam and v.lamps[0].spot_range>70 and v.lamps[0].visible,"high beam")
    ui.perform("High")
    check(v.lamps[0].light_energy>1 and high_power>v.lamps[0].light_energy and (-v.lamps[0].basis.z).y<0,"bright downward dipped lights")
    check(not v.high_beam and v.lamps[0].spot_range==35,"dipped beam")
    ui.perform("Light")
    check(not v.headlights,"headlights off")
    ui.perform("Drive")
    await capture("11-drive")
    ui.perform("Close")
    var c: Vector2 = pad.wheel_area.get_center()
    touch(3,c+Vector2.RIGHT*80,true)
    check(pad.fingers.has(3) and pad.steering_input==0,"wheel grabs without snapping")
    pad.move_touch(3,c+Vector2.DOWN*80)
    check(pad.steering_input < -0.6,"clockwise wheel turns right")
    pad.move_touch(3,c+Vector2.RIGHT*80)
    check(absf(pad.steering_input)<0.001,"wheel drag returns to start")
    touch(3,c,false)
    Settings.values.steering_mode=1
    pad._process(0.01)
    pad.begin_touch(1,c-Vector2.RIGHT*50)
    pad.begin_touch(2,pad.gas_area.get_center())
    check(pad.steering_input==1 and pad.gas>0,"arrow and pedal multitouch")
    pad.clear_controls()
    Settings.values.steering_mode=2
    pad._process(0.01)
    check(pad.tilt_axis(0.3)==0 and pad.tilt_axis(5)==-1 and pad.tilt_axis(-5)==1,"tilt dead zone and limit")
    Settings.values.steering_mode=0
    pad._process(0.01)
    var old_clutch: Vector2 = pad.clutch_area.get_center()
    ui.perform("Mode")
    pad.begin_touch(1,old_clutch)
    check(tx.automatic and pad.clutch_area.size==Vector2.ZERO and not pad.fingers.has(1),"AT removes clutch hitbox")
    for i in [1,2,3,4,5,0]:
        var center: Vector2 = pad.gear_area.position+pad.gear_area.size*Vector2((i+0.5)/6.0,0.5)
        touch(2,center,true)
        touch(2,center,false)
        check(tx.selector==tx.RANGES[i],"select "+tx.RANGES[i])
    check(v.parking_brake and v.motor.gear==0,"park holds")
    tx.select_range(v,"D")
    v.linear_velocity=Vector3.BACK*13
    check(not tx.select_range(v,"R") and not tx.select_range(v,"P") and not tx.select_range(v,"L-1"),"reject unsafe changes")
    check(tx.range_gear(70,3)==4,"D upshift")
    v.linear_velocity=Vector3.ZERO
    tx.select_range(v,"L-1")
    check(tx.range_gear(45,1)==1,"low 1 limit")
    tx.select_range(v,"L-2")
    check(tx.range_gear(45,2)==2,"low 2 limit")
    tx.select_range(v,"P")
    await capture("02-automatic")
    ui.perform("Garage")
    check(pad.blocked and ui.sheet.visible,"garage blocks driving")
    await capture("03-garage")
    var money: int = w.life.cash
    for model in [6,3,4]:
        ui.perform(w.career.FLEET[model])
        check(w.career.data.model==model and ui.models.models[model].visible and w.life.cash==money,"test drive "+w.career.FLEET[model])
        if model==3: check(ui.models.models[3].second_gen and ui.models.models[3].rims.size()==4,"Prius 20 contour and wheels")
        if model!=3: await capture("04-car"+str(model))
    var cfg := ConfigFile.new()
    w.career.save(cfg)
    ui.save_profile(cfg)
    check(cfg.get_value("frontier","career").model==0 and w.career.data.model==4,"loaner does not replace owned vehicle")
    ui.perform("Camera")
    await get_tree().process_frame
    await get_tree().process_frame
    check(v.get_node("Visual").cockpit and not v.get_node("Cockpit").gear_lever.visible,"AT cabin")
    check(ui.prius.active and not v.get_node("Cockpit").visible,"Prius cabin replaces generic cockpit")
    check(tx.hybrid and tx.ranges()==["P","R","N","D","B"] and not tx.select_range(v,"B"),"hybrid shift gate")
    check(pad.gear_area.size.y > 4*pad.gear_area.size.x,"vertical Prius automatic touch targets")
    for i in [3,4]:
        var p: Vector2 = pad.gear_area.position+pad.gear_area.size*Vector2(0.5,(i+0.5)/5.0)
        touch(7,p,true)
        touch(7,p,false)
        check(tx.selector==tx.ranges()[i],"select hybrid "+tx.ranges()[i])
    tx.select_range(v,"P")
    var mirror=ui.compact.get_node("RearMirror")
    mirror._process(0.2)
    check(mirror.visible and mirror.feed!=null and mirror.flip_h,"live cabin mirror")
    check(not mirror.get_global_rect().intersects(ui.route.get_global_rect()),"rear feed clears route")
    var eye=v.get_node("Camera")
    eye.yaw=1.1
    mirror._process(0.2)
    check(mirror.visible and v.to_local(mirror.lens.global_position).x< -1,"live side feed")
    eye.yaw=0
    mirror._process(0.2)
    ui.perform("Windows")
    ui.perform("Dome light")
    ui._process(1)
    check(ui.dome.visible and ui.panes.visible and ui.panes.position.y<1,"lower cabin windows and light")
    ui.perform("Windows")
    ui.perform("Dome light")
    ui._process(1)
    check(ui.panes.position.y>1.4 and not ui.dome.visible,"raise cabin windows")
    check(ui.prius.gloves.visible,"gloves on Prius wheel")
    var arm=ui.prius.forearms[0]
    var elbow=arm.position-arm.basis.y*0.5
    var fixed=arm.get_parent().to_global(elbow)
    ui.prius.wheel.rotation.z=0.65
    ui.prius.update_hands(0.01)
    check(arm.get_parent().to_global(arm.position-arm.basis.y*0.5).distance_to(fixed)<0.06,"elbow stays near driver while turning")
    ui.prius.wheel.rotation.z=0
    Settings.values.performance_mode=true
    mirror._process(0.2)
    check(not mirror.visible and mirror.feed==null,"release secondary render target")
    Settings.values.performance_mode=false
    mirror._process(0.2)
    var audio52=v.get_node("EngineAudio")
    tx.select_range(v,"D")
    v.motor.throttle=0
    audio52.mechanical(0.5,1)
    check(audio52.electric_mix==1,"quiet hybrid drive")
    v.motor.throttle=0.8
    audio52.mechanical(0.5,1)
    check(audio52.electric_mix==0,"hybrid petrol crossfade under load")
    v.motor.throttle=0
    tx.select_range(v,"P")
    await capture("05-cabin")
    Settings.values.small_hud=true
    ui.refresh()
    await capture("17-compact")
    Settings.values.small_hud=false
    ui.refresh()
    var old_clock:float=w.life.clock
    w.life.clock=65
    ui.windshield._process(0.2)
    check(ui.windshield.wet and ui.windshield.sweeping,"rain starts automatic wipers")
    var wet_screen=ui.windshield
    var pivot_point:=Vector2(wet_screen.size.x*.44,wet_screen.size.y*.565)
    check(wet_screen.blade_crosses(pivot_point+Vector2.LEFT.rotated(.6)*wet_screen.size.y*.3,.2,.5),"sweep reaches wet glass")
    check(not wet_screen.blade_crosses(Vector2.ZERO,.2,.5),"windshield corners stay wet")
    check(wet_screen.delay.has(0.) and wet_screen.delay.count(0.)<wet_screen.beads.size(),"sweep clears only crossed beads")
    await capture("11-wipers")
    Settings.values.wipers=1
    ui.windshield._process(2)
    check(not ui.windshield.sweeping and ui.windshield.phase==0,"wipers parked")
    Settings.values.wipers=0
    w.life.clock=old_clock
    var screen: Vector2 = ui.prius.project(ui.prius.screen_pos)
    check(not pad.hand_area.intersects(Rect2(screen-Vector2(66,36),Vector2(132,72))) and not pad.hand_area.intersects(pad.gear_area),"handbrake clear of Prius display")
    var old_page:int=ui.prius.page
    touch(14,pad.hand_area.get_center(),true)
    touch(14,pad.hand_area.get_center(),false)
    check(ui.prius.page==old_page,"handbrake independent of console")
    touch(8,screen,true)
    touch(8,screen,false)
    check(ui.prius.page==1,"touch console GPS")
    await capture("05-gps")
    touch(8,screen,true)
    touch(8,screen,false)
    check(ui.prius.page==2,"touch console energy")
    touch(8,screen,true)
    touch(8,screen,false)
    check(ui.prius.page==3,"touch console consumption")
    var power: Vector2 = ui.prius.project(ui.prius.power_pos)
    touch(9,power,true)
    touch(9,power,false)
    check(not v.motor.running,"POWER stops engine")
    touch(9,power,true)
    touch(9,power,false)
    check(v.motor.running,"POWER restarts in P")
    v.linear_velocity = Vector3.BACK*5
    touch(9,power,true)
    touch(9,power,false)
    check(v.motor.running,"POWER blocked in motion")
    v.linear_velocity = Vector3.ZERO
    v.steering = 0.2
    ui.prius._process(0.06)
    check(ui.prius.wheel.rotation.z>0 and absf(ui.prius.tree.rotation.z)<0.45,"wheel and damped ornament")
    v.steering = 0
    ui.perform("UAZ-469")
    await get_tree().process_frame
    await get_tree().process_frame
    check(not ui.prius.visible and ui.fleet.active and ui.fleet.model==0 and not tx.hybrid and tx.ranges().size()==6,"UAZ cabin and original ranges")
    ui.perform("Mode")
    check(not tx.automatic and pad.clutch_area.size.x>0,"manual restores clutch")
    ui.perform("Exit")
    var joy = w.rider.joystick
    var center: Vector2 = joy.global_position+joy.size/2
    touch(4,center+Vector2(58,-58),true)
    check(w.rider.walking and joy.axis.x>0.6 and joy.axis.y< -0.6,"analog diagonal joystick")
    await capture("06-walk")
    check(joy.axis.length()>0.5,"joystick remains held")
    touch(4,center,false)
    check(joy.axis==Vector2.ZERO,"release resets movement")
    ui.perform("Camera")
    check(w.rider.first_person and not w.rider.body.visible and w.rider.camera.position.z<0,"walking eye view")
    ui.perform("Camera")
    check(not w.rider.first_person and w.rider.body.visible,"walking chase view")
    w.household.s.Deel=true
    ui.perform("Deel")
    check(not Settings.values.wear_Deel and w.household.s.Deel,"wardrobe retains purchase")
    ui.perform("Deel")
    w.rider.global_position=v.global_position+Vector3.RIGHT*2
    ui.perform("Exit")
    ui.perform("Mode")
    ui.perform("Porter")
    v.global_position = Vector3(12,garage_height+1,-95)
    v.angular_velocity=Vector3.ZERO
    v.linear_velocity=Vector3.ZERO
    v.freeze=false
    for j in 100: await get_tree().physics_frame
    var cam = v.get_node("Camera")
    Settings.set_value("camera_mode",0)
    cam.sync_mode()
    for i in 3:
        v.linear_velocity = Vector3.ZERO
        ui.perform("Exit")
        check(w.rider.walking and w.rider.camera.current,"Porter exit")
        check(is_instance_valid(w.garage.passenger) and w.garage.knees.size()==2,"Porter transfer pose")
        for j in 8: await get_tree().physics_frame
        cam.dragging=true
        cam.touches[7]=Vector2.ONE
        cam.global_position=Vector3.UP*500
        ui.perform("Exit")
        check(cam.touches.is_empty() and not cam.dragging and cam.global_position.distance_to(v.global_position)<20,"immediate camera restore")
        for j in 12: await get_tree().physics_frame
        check(v.global_transform.is_finite() and v.angular_velocity.is_finite() and is_finite(v.rear_left.get_rpm()),"finite wheel speed after entry")
        check(not w.rider.walking and cam.current and cam.is_position_in_frustum(v.global_position+Vector3.UP) and w.terrain.vehicle==v,"Porter re-entry camera")
    var wall = w.get_node("GarageWall")
    check(wall.position.z+3.2<cam.global_position.z and cam.global_position.z<v.global_position.z,"garage forecourt clear of buildings")
    await capture("07-return")
    var parked_at:Vector3=v.global_position
    ui.perform("Exit")
    for frame in 60: await get_tree().physics_frame
    check(not is_instance_valid(w.garage.passenger) and w.rider.body.visible,"exit restores player mesh")
    check(w.rider.walking and v.parked and v.global_position.distance_to(parked_at)<0.05,"park remains stationary")
    ui.perform("Exit")
    check(not w.rider.walking and not v.parked,"resume from walking")
    for frame in 18: await get_tree().physics_frame
    check(v.global_transform.is_finite() and v.angular_velocity.is_finite() and is_finite(v.front_left.get_rpm()),"resume after sustained park")
    v.parking_brake=true
    v.linear_velocity=Vector3.ZERO
    var nav = w.map
    ui.perform("Porter")
    ui.perform("Garage")
    ui.grid.get_child(4).pressed.emit()
    check(w.career.data.model==6 and ui.grid.get_child_count()==4,"trim menu before vehicle switch")
    ui.grid.get_child(2).pressed.emit()
    check(w.career.data.model==1 and w.household.s.lc_grade==2,"direct LC80 Premium selection from Porter")
    ui.perform(ui.LC_GRADES[0])
    for idx in [0,1,2,3,4,6]:
        ui.perform(w.career.FLEET[idx])
        if idx in [0,2,6]:
            var shell=ui.models.models[idx].get_node("Coachwork").mesh
            var glass=ui.models.models[idx].get_node("Glazing")
            check(glass.material_override.albedo_color.a<1 and glass.mesh.get_surface_count()==1,"batched transparent panes "+str(idx))
            check(shell.get_surface_count()==1 and shell.get_aabb().size.z>4.3,"batched coachwork "+str(idx))
        if idx==1:
            var lc=ui.models.models[1]
            var grade_save:=ConfigFile.new()
            ui.perform("Garage")
            ui.grid.get_child(5).pressed.emit()
            ui.grid.get_child(1).pressed.emit()
            check(w.household.s.lc_cabin==1,"Luxury from garage")
            ui.perform("Garage")
            check(ui.grid.get_child(4).text.contains("A / B / C"),"LC80 trims accessible from garage")
            ui.grid.get_child(4).pressed.emit()
            check(ui.grid.get_child_count()==4,"three grades plus garage")
            var hub_count:int=v.front_left.get_child_count()
            var colors:=[]
            for option in [1,2,0]:
                ui.perform(ui.LC_GRADES[option])
                check(lc.get_node("Shell").mesh.get_aabb().position.z < -2.35,"rear retained on grade switch "+str(option))
                colors.append(lc.shader.get_shader_parameter("paint"))
                check(lc.grade==option and lc.wheels[0].mesh==lc.wheels[3].mesh and v.front_left.get_child_count()==hub_count,"shared LC80 rims "+str(option))
                if option==2: w.household.save(grade_save)
            check(colors[0]!=colors[1] and colors[1]!=colors[2] and colors[0]!=colors[2],"distinct factory paints")
            ui.perform(ui.LC_STYLES[2])
            w.household.restore(grade_save)
            check(w.household.s.lc_cabin==1,"saved luxury independent of premium exterior")
            ui.perform(ui.LC_STYLES[0])
            ui.models.update()
            check(lc.grade==2,"premium survives house save")
            ui.perform(ui.LC_GRADES[0])
            v.linear_velocity=Vector3.FORWARD*3
            ui.perform(ui.LC_GRADES[1])
            check(lc.grade==0,"moving blocks trim change")
            ui.perform(ui.LC_STYLES[2])
            check(w.household.s.lc_cabin==0,"moving blocks interior change")
            v.linear_velocity=Vector3.ZERO
            check(lc.wheels.size()==4 and lc.wheels.all(func(wheel):return wheel.visible and wheel.mesh==lc.wheels[0].mesh),"LC80 linked axle meshes")
            check(lc.get_node("Shell").mesh.get_aabb().size.y>1.5 and lc.get_node("Shell").mesh.get_aabb().end.y<1.6 and lc.get_node("Shell").mesh.get_surface_count()==1,"LC80 batched body and factory roof")
            var roof:PackedVector3Array=lc.get_node("Shell").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
            var wrapped:=[false,false]
            var flares:=[false,false]
            var crest:=0.0
            var shoulder:=0.0
            for point in roof:
                var wing:=int(point.x>0)
                if absf(point.x)>1.02 and absf(point.z-1.943)<.002 and point.y>.21:
                    wrapped[wing]=true
                if absf(point.x)>1.08 and absf(point.z-1.35)<.002 and point.y>.335:
                    flares[wing]=true
                if absf(point.z+.64)>.005: continue
                if absf(point.x)<.01: crest=maxf(crest,point.y)
                if absf(absf(point.x)-.762)<.01: shoulder=maxf(shoulder,point.y)
            check(wrapped==[true,true] and flares==[true,true],"LC80 bumper returns and flared arches on both wings")
            check(shoulder>1.38 and crest>shoulder+.02,"LC80 roof slopes from spine to gutter")
            check(lc.get_node("Glazing").material_override.albedo_color.a<1.0 and lc.panels.Door.has_node("Glazing") and lc.panels.Passenger.has_node("Glazing") and lc.panels.Boot.has_node("Glazing"),"LC80 glass follows panel hinges")
            check(lc.axles.size()==2 and lc.shocks.size()==4 and lc.shocks[0].mesh==lc.shocks[3].mesh,"LC80 front and rear axle assemblies")
            lc.update_suspension()
            for axle_index in 2:
                var beam=lc.axles[axle_index]
                var expected_z:=1.35 if axle_index==0 else -1.35
                check(absf(beam.position.x)<.01 and absf(beam.position.z-expected_z)<.01,"LC80 axle centered on wheel pair "+str(axle_index))
                for side in [-1,1]:
                    var hub=v.get_node(("Front" if axle_index==0 else "Rear")+("Left" if side>0 else "Right"))
                    check(beam.to_global(Vector3.RIGHT*side*.98).distance_to(hub.global_position)<.04,"axle reaches "+str(hub.name))
            var pivot_hub=lc.wheels[0].get_parent()
            var saved_hub:Vector3=pivot_hub.position
            var travel:float=lc.shocks[0].scale.y
            pivot_hub.position.y+=.09
            lc.update_suspension()
            check(lc.shocks[0].scale.y<travel and lc.axles[0].rotation.z>0,"LC80 damper shortens on wheel compression")
            pivot_hub.position=saved_hub
            lc.update_suspension()
            check(lc.panels.Hood.get_node("Panel").mesh.get_aabb().size.x>1.9,"LC80 Blender hood reaches both wings")
            check(lc.panels.size()==4,"LC80 four panel pivots")
            ui.perform("Passenger")
            w.garage.update(0.5,w.household.s)
            lc._process(0.01)
            check(lc.panels.Passenger.rotation.y>1 and lc.panels.Door.rotation.is_zero_approx(),"independent passenger hinge")
            var prior_speed:Vector3=v.linear_velocity
            v.linear_velocity=Vector3.FORWARD
            w.garage.update(0.5,w.household.s)
            lc._process(0.01)
            check(lc.panels.Passenger.rotation.is_zero_approx(),"moving closes passenger door")
            v.linear_velocity=prior_speed
            ui.perform("Light")
            lc._process(0.01)
            check(lc.shader.get_shader_parameter("lamps")>0.5,"LC80 illuminated lamps")
        elif idx==2:
            check(ui.models.models[1].wheels.all(func(wheel):return not wheel.visible),"LC100 excludes LC80 wheels")
        w.career.data.tyre_mud=.8
        w.career.data.dirt=50
        v.brake=8
        ui.models.update()
        var stained:=true
        if idx==1:
            stained=is_equal_approx(ui.models.models[idx].tires.get_shader_parameter("dirt"),.8)
        elif idx in [3,4]:
            for rim in ui.models.models[idx].rims:
                var found:=false
                var wheel_mesh=rim.get_child(0)
                for slot in wheel_mesh.mesh.get_surface_count():
                    if wheel_mesh.get_surface_override_material(slot)==ui.models.rubber: found=true
                stained=stained and found
        else:
            stained=v.rear_left.get_node("Mesh").material_override==ui.models.rubber and ui.models.rubber.albedo_color.r>.3
        check(stained,"tyre deposits "+str(idx))
        w.career.data.tyre_mud=0.
        check(ui.models.stop_lights[0].visible and ui.models.mud_marks[0].visible,"brake and dirt "+str(idx))
        w.career.data.dirt=0
        v.brake=0
        ui.models.update()
        check(not ui.models.mud_marks[0].visible,"clean finish "+str(idx))
        if idx in [3,4]:
            var body=ui.models.models[idx]
            for window_panel in [body.panels.Door,body.panels.Passenger,body.hatch]:
                var found_glass:=false
                for slot in window_panel.mesh.get_surface_count():
                    var pane=window_panel.mesh.surface_get_material(slot)
                    if pane.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and pane.albedo_color.a<1: found_glass=true
                check(found_glass,"Prius hinged glass "+str(idx)+window_panel.name)
            var snow_before:float=w.career.data.coat_snow
            w.career.data.coat_snow=0.7
            w.career.data.dirt=40
            ui.models.update()
            var paint=body.panels.Hood.get_surface_override_material(0)
            check(paint.next_pass==body.film and is_equal_approx(body.film.get_shader_parameter("dirt"),0.4) and is_equal_approx(body.film.get_shader_parameter("snow"),0.7),"Prius road deposits "+str(idx))
            w.career.data.coat_snow=0
            w.career.data.dirt=0
            ui.models.update()
            check(paint.next_pass==null,"clean Prius skips overlay "+str(idx))
            w.career.data.coat_snow=snow_before
            for panel_name in ["Door","Passenger","Hood"]:
                ui.perform(panel_name)
                w.garage.update(0.5,w.household.s)
                ui.models.update()
                var moving=body.panels[panel_name]
                var hinge=body.hinges[panel_name]
                check(moving.rotation.length()>1 and (moving.transform*hinge).distance_to(hinge)<0.001,"Prius pivot "+panel_name+str(idx))
                check(not moving.mesh.get_aabb().size.is_zero_approx() and moving.mesh.get_surface_count()>0,"Prius geometry "+panel_name+str(idx))
                ui.perform(panel_name)
                w.garage.update(0.5,w.household.s)
                ui.models.update()
                check(moving.transform.is_equal_approx(Transform3D.IDENTITY),"Prius closed "+panel_name+str(idx))
        for key in ["Door","Hood","Boot"]:
            ui.perform(key)
            w.garage.update(0.5,w.household.s)
            if idx==1:
                ui.models.models[1]._process(0.01)
                check(ui.models.models[1].panels[key].rotation.length()>1,"LC80 animated "+key)
            if idx in [3,4] and key=="Boot":
                ui.models.update()
                var hybrid=ui.models.models[idx]
                check(hybrid.hatch.rotation.x>1 and (hybrid.hatch.transform*hybrid.pivot).distance_to(hybrid.pivot)<0.001,"Prius liftgate pivot "+str(idx))
                check(not w.garage.panels.Boot.get_child(0).visible,"no second Prius hatch "+str(idx))
            if (idx in [0,2] and key=="Hood") or (idx==6 and key=="Boot"):
                var coach=ui.models.models[idx]
                coach._process(0.01)
                var pivot=coach.panels[key]
                check(pivot.rotation.x < -1 and pivot.get_node("Panel").mesh.get_aabb().size.x>1.4,"integrated hinge "+str(idx))
                check(not w.garage.panels[key].get_child(0).visible,"no duplicate panel "+str(idx))
            check(w.garage.panels[key].visible and w.garage.panels[key].rotation.length()>1,"panel "+key+" "+str(idx))
            ui.perform(key)
            w.garage.update(0.5,w.household.s)
        await capture("12-fleet"+str(idx))
        if gallery and idx in [0,1,2,3,4,6]:
            var lens := Camera3D.new()
            v.add_child(lens)
            lens.position=Vector3(5.5,2.58,7.6)
            lens.fov=27
            lens.look_at(v.to_global(Vector3.UP*0.53))
            lens.make_current()
            var layers:=get_viewport().canvas_cull_mask
            get_viewport().canvas_cull_mask=0
            await capture("13-detail"+str(idx))
            if idx==1:
                var views := [Vector3(-4.95,1.44,7.93),Vector3(-8.94,1.02,0.28),Vector3(5.2,1.96,-7.2),Vector3(-3.6,0.89,6.91)]
                for n in views.size():
                    lens.position=views[n]
                    lens.fov=[21.5,23,22.5,27][n]
                    lens.look_at(v.to_global(Vector3.UP*0.59))
                    if n==3:
                        w.career.data.dirt=80
                        ui.models.update()
                    await capture("15-lc80-"+str(n))
                    if n==0:
                        for option in [1,2,0]:
                            ui.perform(ui.LC_GRADES[option])
                            await capture("v16-"+str(option))
                            check(ui.models.models[1].grade==option,"gallery grade "+str(option))
                w.career.data.dirt=0
                ui.models.update()
                lens.position=Vector3(-3.45,3.2,5.32)
                lens.fov=34
                lens.look_at(v.to_global(Vector3.UP*.62))
                ui.perform("Hood")
                w.garage.update(.5,w.household.s)
                await capture("v14-engine")
                check(ui.models.models[1].panels.Hood.rotation.x < -1,"hood open throughout engine capture")
                ui.perform("Hood")
                w.garage.update(.5,w.household.s)
            if idx==6:
                lens.position=Vector3(35,22,35)
                lens.fov=58
                lens.look_at(v.to_global(Vector3(16,0,11)))
                await capture("14-district")
            get_viewport().canvas_cull_mask=layers
            cam.make_current()
            lens.queue_free()
        if idx==1: ui.perform("Light")
    ui.perform("Porter")
    ui.perform("Prius 30")
    var pearl = ui.models.models[4]
    var mesh: ArrayMesh = pearl.get_child(0).mesh
    check(mesh.get_surface_count()>=6 and mesh.get_aabb().size.z>4.5,"Prius pearl body and glazing")
    check(pearl.rims.size()==4 and pearl.rims.all(func(r):return r.visible),"four mounted Prius alloys")
    var saved_motion:Vector3=v.linear_velocity
    var saved_brake:float=v.brake
    v.linear_velocity=Vector3.ZERO
    check(ui.prius.drive_readout()=="STOP","Prius stopped display")
    v.linear_velocity=Vector3.FORWARD*4
    v.brake=2
    check(ui.prius.drive_readout()=="BRAKE","Prius braking display")
    v.linear_velocity=saved_motion
    v.brake=saved_brake
    var hood_mesh=pearl.panels.Hood.mesh
    pearl.set_crush(70)
    check(pearl.panels.Hood.mesh.get_aabb().end.z<hood_mesh.get_aabb().end.z,"hood follows impact")
    check(pearl.get_child(0).mesh.get_aabb().end.z<mesh.get_aabb().end.z,"hybrid nose compresses after impact")
    pearl.set_crush(0)
    check(pearl.panels.Hood.mesh==hood_mesh,"hood restored after repair")
    check(pearl.get_child(0).mesh==mesh,"service restores original shell")
    if gallery:
        for frame in 30: await get_tree().physics_frame
        check(v.global_transform.is_finite() and v.angular_velocity.is_finite() and is_finite(v.rear_left.get_rpm()),"stable chassis after fleet preview")
        var preview := Camera3D.new()
        v.add_child(preview)
        preview.fov=24
        preview.make_current()
        var mask := get_viewport().canvas_cull_mask
        get_viewport().canvas_cull_mask=0
        var poses := [Vector3(4.65,1.63,6.39),Vector3(7.5,0.82,0),Vector3(4.6,1.6,-6.3)]
        for i in 3:
            preview.position=poses[i]
            preview.look_at(v.to_global(Vector3.UP*0.26))
            await capture("10-pearl"+str(i))
        get_viewport().canvas_cull_mask=mask
        cam.make_current()
        preview.queue_free()
        var saved_pose=v.global_transform
        var saved_dirt=w.career.data.dirt
        var lights_before=v.headlights
        Settings.set_value("camera_mode",0)
        cam.sync_mode()
        v.linear_velocity=Vector3.ZERO
        ui.perform("LC 80")
        v.position=w.ground(Vector2(-13.5,-40))+Vector3.UP*1.15
        v.rotation=Vector3(0,PI*0.83,0)
        v.angular_velocity=Vector3.ZERO
        v.parking_brake=true
        w.career.data.dirt=48
        if not v.headlights: ui.perform("Light")
        for frame in 86: await get_tree().physics_frame
        var lc=ui.models.models[1]
        check(lc.wheels.all(func(wheel):return wheel.global_basis.x.dot(v.global_basis.x)*wheel.get_parent().position.x<0),"LC80 wheel faces point outward")
        var hero:=Camera3D.new()
        v.add_child(hero)
        hero.position=Vector3(-5.18,1.07,7.35)
        hero.fov=22.5
        hero.look_at(v.to_global(Vector3.UP*0.563))
        hero.make_current()
        var hud_layers:=get_viewport().canvas_cull_mask
        get_viewport().canvas_cull_mask=0
        await capture("16-expedition")
        var deposits_before:=Vector3(w.career.data.dirt,w.career.data.tyre_mud,w.career.data.coat_snow)
        w.career.data.dirt=95.
        w.career.data.tyre_mud=.95
        ui.models.update()
        await capture("v103-mud")
        w.career.data.coat_snow=.93
        ui.models.update()
        await capture("v103-snow")
        w.career.data.dirt=deposits_before.x
        w.career.data.tyre_mud=deposits_before.y
        w.career.data.coat_snow=deposits_before.z
        get_viewport().canvas_cull_mask=hud_layers
        cam.make_current()
        hero.queue_free()
        v.global_transform=saved_pose
        w.career.data.dirt=saved_dirt
        if v.headlights!=lights_before: ui.perform("Light")
        v.freeze=true
        v.linear_velocity=Vector3.ZERO
    ui.perform("Porter")
    check(pearl.rims.all(func(r):return not r.visible),"remove Prius alloys on vehicle switch")
    ui.perform("Map")
    check(nav.expanded and nav.atlas.visible and pad.blocked,"HUD map opens national atlas")
    nav.open_map(false)
    click(Vector2(84,65))
    check(nav.expanded and nav.atlas.visible and pad.blocked,"tap mini map opens Mongolia")
    await capture("08-navigation")
    nav.browse.pressed.emit()
    var atlas=nav.atlas
    atlas.prepare_border()
    check(Geometry2D.triangulate_polygon(atlas.border).size()==3*(atlas.border.size()-2) and atlas.relief_uv.size()==atlas.border.size(),"national relief uses triangulated country border")
    var inside_count:=0
    for province_key in atlas.DATA:
        for settlement in atlas.DATA[province_key][1]:
            if Geometry2D.is_point_in_polygon(atlas.locate(settlement),atlas.border): inside_count+=1
    check(inside_count==339 and not Geometry2D.is_point_in_polygon(Vector2(-8000,-3900),atlas.border),"country outline includes all settlements and excludes texture corners")
    var total:=0
    for i in atlas.province.item_count:
        atlas.change_region(i)
        total+=atlas.district.item_count
    var geo=preload("res://scripts/world/geography.gd")
    check(geo.layer(-5594,-694)==127 and w.terrain.surface_at(-5594,-694)==0,"western highway raster and physics agree")
    check(geo.layer(-5446,-694)==255 and v.SurfaceProfile.water_depth(Vector3(-5446,0,-694))>0,"river ford physics")
    check(geo.height(12,-95,10)==10 and geo.height(-5594,-694,0)!=0,"DEM outside protected yard")
    var indexed:=0
    for group in w.terrain.sites_by_chunk.values(): indexed+=group.size()
    check(indexed==339,"stream all atlas points")
    var demo=StaticBody3D.new()
    var demo_key=w.terrain.sites_by_chunk.keys()[0]
    demo.position=Vector3(demo_key.x*100-10000,0,demo_key.y*100-10000)
    w.terrain.add_wayposts(demo,demo_key)
    check(demo.get_child_count()>5 and demo.get_child(0) is Label3D,"settlement construction")
    demo.free()
    v.road_ice=1.0
    check(v.ice_factor(0)<v.ice_factor(1) and v.ice_factor(0)>0,"ice reduces grip")
    v.road_ice=0.0
    check(atlas.visible and atlas.province.item_count==22 and total==339,"atlas coverage")
    atlas.change_region(0)
    check(atlas.maps_url().begins_with("https://www.google.com/maps/search/?api=1"),"external Maps action")
    atlas.search.text=atlas.district.text.to_upper()
    atlas.list_places("Хайх")
    check(atlas.results.item_count>1 and atlas.results.get_item_metadata(0) is Array,"district search ignores case")
    atlas.choose_place(0)
    check(atlas.route.points.size()>=3 and atlas.route.points[-1]==atlas.locate(atlas.selected),"route ends at selected district")
    check(atlas.route.distance>=nav.actor_pos().distance_to(atlas.route.goal)-0.01,"network distance includes approach")
    var road_pos:Vector2=atlas.route.points[-2].lerp(atlas.route.goal,0.5)
    atlas.route.update(road_pos,atlas.route.goal)
    check(absf(atlas.route.distance-road_pos.distance_to(atlas.route.goal))<0.1,"recalculate from road midpoint")
    atlas.route.update(atlas.route.goal,atlas.route.goal)
    check(atlas.route.summary()=="Хүрлээ","district arrival")
    atlas.toggle_star()
    atlas.list_places("Хадгалсан")
    check(atlas.results.get_item_text(0)==atlas.key_name(),"favorite place")
    atlas.toggle_star()
    atlas.list_places("Сүүлд")
    check(atlas.results.get_item_text(0)==atlas.key_name(),"recent district")
    atlas.list_places("Ойр")
    check(atlas.results.get_item_metadata(0) is String,"nearby service list")
    atlas.panel.hide()
    atlas.search.clear()
    check("destination=" in atlas.external_url(1) and "pano" in atlas.external_url(2) and "satellite" in atlas.external_url(3) and "traffic" in atlas.external_url(4),"external map actions")
    atlas.overview()
    await capture("atlas-mn")
    await get_tree().process_frame
    var middle:Vector2=atlas.chart.size/2
    var anchor:=middle+Vector2(61,-28)
    var fixed_map:Vector2=atlas.center+(anchor-middle)/atlas.scale_factor()
    var map_wheel:=InputEventMouseButton.new()
    map_wheel.position=anchor
    map_wheel.pressed=true
    map_wheel.button_index=MOUSE_BUTTON_WHEEL_UP
    atlas.pick(map_wheel)
    check(atlas.magnification>1 and fixed_map.distance_to(atlas.center+(anchor-middle)/atlas.scale_factor())<0.01,"wheel zoom retains map anchor")
    atlas.overview()
    var origin:Vector2=atlas.chart.global_position+middle
    touch(0,origin-Vector2(60,0),true)
    touch(1,origin+Vector2(60,0),true)
    var pinch:=InputEventScreenDrag.new()
    pinch.index=1
    pinch.position=origin+Vector2(180,0)
    get_viewport().push_input(pinch,true)
    check(is_equal_approx(atlas.magnification,2),"two-finger atlas zoom")
    touch(1,pinch.position,false)
    var old_center:Vector2=atlas.center
    pinch.index=0
    pinch.position=origin-Vector2(120,0)
    get_viewport().push_input(pinch,true)
    touch(0,pinch.position,false)
    check(atlas.center.x>old_center.x and atlas.fingers.is_empty(),"pan after pinch")
    atlas.recenter()
    check(atlas.following and atlas.center==nav.actor_pos() and atlas.magnification>=16,"center on player")
    atlas.center+=Vector2.ONE
    atlas._process(0.1)
    check(atlas.center==nav.actor_pos(),"track player on atlas")
    await capture("atlas-player")
    atlas.overview()
    check(not atlas.following and atlas.center==Vector2.ZERO and atlas.magnification==1,"return to national view")
    atlas.navigate()
    check(w.gps and nav.destination==atlas.locate(atlas.selected) and not nav.expanded,"atlas GPS")
    nav.open_map(true)
    nav.atlas.hide()
    if nav.expanded:
        var z:float = nav.zoom
        click(Vector2(nav.size.x-46,107))
        check(nav.zoom>z,"map zoom")
        await get_tree().process_frame
        await get_tree().process_frame
        if gallery:
            await RenderingServer.frame_post_draw
            check(nav.pins.has("Fuel"),"fuel pin visible")
            if nav.pins.has("Fuel"):
                click(nav.pins["Fuel"].get_center())
                check(w.gps and w.career.target=="Fuel" and not nav.expanded,"select GPS pin")
        nav.open_map(false)
    Settings.set_value("camera_mode",1)
    cam.sync_mode()
    var audio = v.get_node("EngineAudio")
    var previous_fuel:float = v.condition.fuel
    v.condition.fuel = 1
    check("FUEL" in ui.prius.alerts() and "FUEL" in ui.fleet.alerts(),"shared low fuel warning")
    v.condition.fuel = previous_fuel
    var streams := {}
    for idx in w.career.FLEET.size():
        ui.perform(w.career.FLEET[idx])
        for j in 3: await get_tree().process_frame
        check(ui.prius.active if idx==4 else ui.fleet.active and ui.fleet.model==idx,"cabin "+str(idx))
        check(pad.vertical_gate,"cockpit controls avoid center console")
        check(audio.model==idx and audio.stream.loop and audio.stream.get_length()>1,"engine loop "+str(idx))
        check(v.condition.trip_model==idx,"trip meter linked to model "+str(idx))
        var original_running:bool=v.motor.running
        v.motor.running=true
        audio._process(0.5)
        check(is_equal_approx(audio.insulation,audio.CABIN_DB[idx]),"cabin attenuation "+str(idx))
        v.motor.running=original_running
        streams[audio.stream.resource_path]=true
        if idx!=4:
            var gauges:Array = ui.fleet.dial_values()
            check(gauges.size()==ui.fleet.dials.size() and gauges.size()==[4,2,2,0,0,2,2][idx],"cluster layout "+str(idx))
            if idx in [1,6]:
                var old_throttle:float=v.motor.throttle
                v.motor.throttle=1
                audio.revs=3200
                audio.mechanical(0.5,1)
                check(audio.spool>0.7,"diesel boost "+str(idx))
                v.motor.throttle=old_throttle
                check(ui.fleet.gloves.visible,"fleet driving gloves "+str(idx))
            if idx==0:
                check(is_equal_approx(gauges[1][0],v.condition.fuel/v.condition.CAPACITY*100) and gauges[2][0]==v.condition.temperature and gauges[3][0]==v.condition.health,"UAZ auxiliary instruments")
            if idx in [1,2,5,6]:
                var speed_index := 1 if idx in [1,2] else 0
                v.linear_velocity=Vector3.BACK*10
                gauges=ui.fleet.dial_values()
                check(is_equal_approx(gauges[speed_index][0],36) and gauges[1-speed_index][0]==v.motor.rpm,"speed and RPM "+str(idx))
                v.linear_velocity=Vector3.ZERO
        elif not v.motor.running:
            ui.perform("Start")
            check(v.motor.running,"Prius 30 display powered")
        await capture("09-model"+str(idx))
        var cabin=ui.prius if idx==4 else ui.fleet
        var surround=cabin.get_node_or_null("CabinShell")
        if idx==5:
            check(surround==null,"bike stays open")
        else:
            check(surround!=null and surround.is_visible_in_tree() and surround.mesh.get_surface_count()==1,"one visible cabin shell "+str(idx))
            if surround:
                var bounds:AABB=surround.mesh.get_aabb()
                check(bounds.has_point(Vector3.ZERO) and bounds.end.z>0.5 and bounds.position.y< -0.9,"eye inside complete cabin "+str(idx))
            cam.yaw=0.45
            cam.place_camera(0.0,false)
            var point:Vector3=cabin.screen_pos
            var dash_frame:Transform2D=cabin.panel_frame(point,0.002)
            check(dash_frame.origin.distance_to(cam.unproject_position(cabin.to_global(point)))<0.01 and (dash_frame*Vector2.RIGHT).distance_to(cabin.project(point+Vector3.RIGHT*0.002))<0.01,"dash axes anchored "+str(idx))
            for look in [-1.57,1.57,PI]:
                cam.yaw=look
                cam.place_camera(0.0,false)
                check(cam.global_position.distance_to(cabin.global_position)<0.01 and not ui.models.visible,"driver eye fixed "+str(idx))
                if idx in [1,4,6]: await capture("look-"+str(idx)+("-rear" if look>3 else ("-passenger" if look<0 else "-side")))
            cam.reset_view()
            cam.place_camera(0.0,false)
            Settings.set_value("camera_mode",0)
            cam.sync_mode()
            check(ui.models.visible and not v.get_node("Visual").cockpit,"restore exterior immediately "+str(idx))
            Settings.set_value("camera_mode",1)
            cam.place_camera(0.0,false)
        if idx==6:
            v.linear_velocity=Vector3.ZERO
            w.rider.set_walking(true)
            check(ui.models.visible and not v.get_node("Visual").cockpit,"exit from inside restores exterior")
            w.rider.set_walking(false)
            check(cam.current and not ui.models.visible and v.get_node("Visual").cockpit,"return to cockpit without stale body")
        if idx==4:
            v.motor.stop_engine()
            for frame in 3: await get_tree().process_frame
            check(not audio.playing,"release engine audio before changing model")
    check(streams.size()==7,"unique fleet recordings")
    ui.perform("Controls")
    check(SettingsMenu.opened and SettingsMenu.active_tab=="Controls","controls shortcut")
    check(SettingsMenu.tab_buttons.size()==4,"four settings tabs")
    for tab in ["Controls","Graphics","Car","Other"]:
        SettingsMenu.show_tab(tab)
        for frame in 3: await get_tree().process_frame
        check(SettingsMenu.columns.get_child_count()==2 and SettingsMenu.scroll.get_h_scroll_bar().max_value<=SettingsMenu.scroll.size.x+1,"two columns fit "+tab)
        await capture("settings-"+tab)
    SettingsMenu.toggle_menu()
    Settings.values.analog_gas=false
    pad.begin_touch(9,pad.gas_area.get_center())
    check(pad.gas==1,"digital accelerator")
    pad.clear_controls()
    Settings.values.analog_gas=true
    v.linear_velocity=Vector3.ZERO
    v.motor.gear=0
    v.set_drive_mode(1)
    check(v.drive_mode==1 and v.front_left.use_as_traction,"4H traction")
    v.linear_velocity=Vector3.BACK*10
    v.set_drive_mode(0)
    check(v.drive_mode==1,"moving drive change blocked")
    v.linear_velocity=Vector3.ZERO
    v.set_drive_mode(0)
    if gallery:
        # The last ignition shutdown is a one-shot played by the audio mixer.
        var timeout := Time.get_ticks_msec()+4000
        while v.road_audio.ignition.playing and Time.get_ticks_msec()<timeout:
            await get_tree().process_frame
        check(not v.road_audio.ignition.playing,"shutdown sample completes")
    # Use a fresh simulation, not the frozen gallery rig with manually posed wheels.
    w.queue_free()
    for frame in 5: await get_tree().process_frame
    w=preload("res://scenes/world/open_world_v7.tscn").instantiate()
    add_child(w)
    v=w.vehicle
    tx=v.transmission
    ui=w.drive_hud
    line=w.drive_hud.recovery_line
    for frame in 10: await get_tree().physics_frame
    v.global_transform=Transform3D(Basis.IDENTITY,Vector3(12,garage_height+0.75,-95))
    v.angular_velocity=Vector3.ZERO
    v.linear_velocity=Vector3.ZERO
    v.freeze=false
    v.parked=false
    v.parking_brake=false
    v.motor.stop_engine()
    v.condition.fuel=30
    v.condition.health=100
    v.motor.gear=0
    v.motor.start_engine()
    tx.automatic=false
    v.brake=0
    w.career.data.model=0
    w.rider.walking=false
    w.household.s.stuck=true
    line.toggle()
    line._physics_process(0.02)
    check(line.cable.visible and line.remaining>0,"ground anchor deploys")
    tx.automatic=true
    tx.selector="P"
    line._physics_process(.02)
    check(not line.cable.visible and line.remaining==0 and w.household.s.stuck,"park cancels winch without freeing car")
    tx.automatic=false
    line.toggle()
    for frame in 120:
        await get_tree().physics_frame
        if not w.household.s.stuck: break
    check(v.global_transform.is_finite() and v.position.distance_to(line.origin)>1.2 and not w.household.s.stuck,"winch releases after forward movement")
    v.motor.stop_engine()
    line._physics_process(0.02)
    check(not line.cable.visible and line.remaining==0,"winch stops with engine")
    v.linear_velocity=Vector3.ZERO
    var helper:Node3D=w.traffic[0]
    helper.show()
    helper.position=v.position+Vector3.BACK*5
    w.household.s.stuck=true
    v.parking_brake=true
    w.choose("Tow")
    w.rope._physics_process(.02)
    check(w.rope.visible and w.rope.rescue and helper.has_meta("on_rope"),"motor off connects rescue vehicle")
    check(helper.position.distance_to(v.position+Vector3.BACK*5)<.01 and w.household.s.stuck,"handbrake holds rescue")
    v.parking_brake=false
    for frame in 300:
        await get_tree().physics_frame
        if not w.household.s.stuck: break
    check(not w.household.s.stuck and v.position.z>w.rope.start.z+1.2,"neutral rescue physically pulls disabled car free")
    w.choose("Tow")
    check(not w.rope.visible and not helper.has_meta("on_rope"),"detach returns helper to traffic")
    v.linear_velocity=Vector3.ZERO
    v.motor.start_engine()
    helper.position=v.position-Vector3.BACK*5
    w.choose("Tow")
    var slack_pos:Vector3=helper.position
    w.rope._physics_process(.02)
    check(not w.rope.rescue and w.rope.visible and helper.position==slack_pos,"slack rope does not teleport a towed car")
    helper.position.z-=4
    var old_z:float=helper.position.z
    w.rope._physics_process(.02)
    check(helper.position.z>old_z and helper.position.z<old_z+0.5,"taut rope follows with bounded speed")
    helper.position.z-=10
    w.rope._physics_process(.02)
    check(w.tow_target==-1 and not w.rope.visible,"excessive span detaches safely")
    v.motor.stop_engine()
    v.dry_bank=v.global_position+Vector3.RIGHT*8
    v.water_depth=1.0
    v.condition.tick_ford(2,1,0,true)
    check(v.condition.water_stall,"deep water blocks restart")
    w.tell("test")
    ui.refresh()
    check(ui.warning.visible and ui.warning.text.contains("Мотор ус авлаа") and not ui.warning.get_global_rect().intersects(w.map.get_global_rect()),"water warning overrides notices clear of map")
    w.get_node("VehicleRecovery").recover_vehicle()
    check(is_equal_approx(v.global_position.x,v.dry_bank.x),"recover flooded car on last dry bank")
    v.condition.tick_ford(4,0,0,false)
    check(not v.condition.water_stall,"engine dries on bank")
    w.queue_free()
    for frame in 5: await get_tree().process_frame
    if gallery:
        get_tree().set_meta("nomad_slot","career")
        var career_world=preload("res://scenes/world/open_world_v7.tscn").instantiate()
        add_child(career_world)
        for frame in 12: await get_tree().physics_frame
        await capture("20-pasture")
        career_world.drive_hud.perform("Pack")
        await capture("22-inventory")
        career_world.drive_hud.perform("Close")
        career_world.drive_hud.perform("Mount")
        await capture("23-horse")
        career_world.drive_hud.perform("Mount")
        career_world.choose("Enter ger")
        await capture("24-interior")
        career_world.choose("Enter ger")
        career_world.drive_hud.perform("Supplies")
        await capture("21-supplies")
        career_world.queue_free()
        for frame in 5: await get_tree().process_frame
        await ford_gallery()
    get_tree().quit(failures)

func click(p:Vector2) -> void:
    for state in [true,false]:
        var event := InputEventMouseButton.new()
        event.button_index = MOUSE_BUTTON_LEFT
        event.position = p
        event.pressed = state
        get_viewport().push_input(event,true)

func ford_gallery() -> void:
    get_tree().set_meta("showroom_launch",{"kind":"ikhtamir","model":1,"place":"Town"})
    var trip=preload("res://scenes/world/open_world_v7.tscn").instantiate()
    add_child(trip)
    var suv=trip.vehicle
    trip.terrain.vehicle=suv
    suv.freeze=true
    suv.position=Vector3(-348.3,-3.65,90)
    suv.rotation.y=atan2(-109,20)
    trip.terrain.update_chunks(suv.position)
    if not suv.headlights: trip.drive_hud.perform("Light")
    trip.career.data.dirt=34
    trip.notice_time=0
    trip.drive_hud.models.update()
    Settings.set_value("camera_mode",1)
    var view=suv.get_node("Camera")
    view.make_current()
    view.sync_mode()
    view.reset_view()
    view.place_camera(0.0,false)
    for frame in 4: await get_tree().process_frame
    check(trip.drive_hud.fleet.visible and not trip.drive_hud.models.visible,"LC80 at ford in cabin")
    await capture("v9-ford-interior")
    if gallery:
        var weather_clock:float=trip.life.clock
        trip.life.clock=70.
        trip.climate()
        trip.drive_hud.windshield.phase=.23
        await capture("v102-rain")
        trip.life.clock=weather_clock
        trip.climate()
    for style in [1,2,0]:
        trip.household.s.lc_cabin=style
        for frame in 3: await get_tree().process_frame
        check(trip.drive_hud.fleet.style==style and trip.drive_hud.fleet.dials.size()==2,"live cabin rebuild "+str(style))
        await capture("v17-driving-"+str(style))
    Settings.set_value("camera_mode",0)
    view.sync_mode()
    var lens:=Camera3D.new()
    trip.add_child(lens)
    lens.fov=48
    lens.make_current()
    var mask:=get_viewport().canvas_cull_mask
    get_viewport().canvas_cull_mask=0
    lens.position=suv.position+Vector3(-5,1.35,-5)
    lens.look_at(suv.position+Vector3.UP*0.5)
    await capture("v9-ford-exterior")
    lens.position=suv.position+Vector3(6,2.2,-2)
    lens.look_at(suv.position+Vector3.UP*0.66)
    await capture("v9-ford-bank")
    var saved_clock:float=trip.life.clock
    trip.life.clock=36.
    trip.climate()
    lens.position=suv.position+Vector3(12,4,-4)
    lens.look_at(suv.position+Vector3(0,3,0))
    await capture("v93-sky")
    lens.position=suv.position+Vector3(4.7,1.46,9)
    lens.look_at(suv.position+Vector3(-2,.9,0))
    await capture("v100-river")
    var birds=trip.pasture.get_node("ValleyLife")
    await get_tree().process_frame
    var flock_center:Vector3=birds.flock[2].global_position
    var radial:=Vector3(flock_center.x-birds.position.x,0.,flock_center.z-birds.position.z).normalized()
    lens.position=flock_center+radial*23.+Vector3.UP*8.
    lens.look_at(flock_center-Vector3.UP*2.)
    await capture("v101-flight")
    if gallery:
        var center:Vector3=suv.position
        suv.position=center+Vector3(2.4,.25,0)
        suv.rotation.y=-PI/2
        suv.freeze=false
        for i in 24: await get_tree().physics_frame
        suv.linear_velocity=Vector3(-7,0,0)
        for i in 15: await get_tree().physics_frame
        lens.position=center+Vector3(-5.5,2.8,-6)
        lens.look_at(center+Vector3.UP*.55)
        await capture("v94-splash")
        suv.freeze=true
    trip.life.clock=saved_clock
    trip.climate()
    var junction:Vector3=trip.ground(Vector2(-26,-76))
    # Keep streaming centered on the camera during the capture frames.
    suv.position=junction+Vector3.UP*.65
    suv.rotation.y=-PI/2
    trip.terrain.update_chunks(junction)
    lens.position=junction+Vector3(12,28,-17)
    lens.look_at(trip.ground(Vector2(-40,trip.terrain.trip_center(-40))))
    await capture("ikhtamir-turnoff")
    if gallery:
        trip.life.clock=36.
        trip.climate()
        suv.position=trip.ground(Vector2(54,-121.5))+Vector3.UP*.65
        suv.rotation.y=PI/2
        trip.terrain.update_chunks(suv.position)
        var town_base:Vector3=trip.ground(Vector2(42,-123))
        lens.position=town_base+Vector3(-9,6,10)
        lens.look_at(town_base+Vector3(11,2,-7))
        await capture("v96-school")
        lens.position=trip.ground(Vector2(24,-105.6))+Vector3.UP*1.56
        lens.look_at(trip.ground(Vector2(24,-110))+Vector3.UP*1.35)
        await capture("v97-shop")
        await capture("v98-shop")
        lens.position=trip.ground(Vector2(44,-112.5))+Vector3.UP*2.6
        lens.look_at(trip.ground(Vector2(57,-120))+Vector3.UP*.9)
        await capture("v97-street")
        lens.position=trip.ground(Vector2(56,-110.4))+Vector3.UP*1.65
        lens.look_at(trip.ground(Vector2(56,-116))+Vector3.UP*1.15)
        await capture("v98-street")
        lens.position=town_base+Vector3(11,18,80)
        lens.look_at(town_base+Vector3(21,1,29))
        await capture("v96-houses")
        trip.life.clock=150.
        trip.climate()
        lens.position=town_base+Vector3(-9,4,7)
        lens.look_at(town_base+Vector3(15,1,-3))
        await capture("v96-night")
        trip.life.clock=36.
        trip.climate()
        suv.position=trip.ground(Vector2(-360,1.4))+Vector3.UP*.65
        trip.terrain.update_chunks(suv.position)
        lens.position=suv.position+Vector3(15,6,-12)
        lens.look_at(suv.position)
        await capture("v95-bridge")
        var z:=-3582.
        suv.position=trip.ground(Vector2(trip.terrain.road_center(z)+1.4,z))+Vector3.UP*.65
        suv.rotation.y=PI
        trip.terrain.update_chunks(suv.position)
        lens.position=suv.position+Vector3(1.5,2.5,6)
        lens.look_at(trip.ground(Vector2(trip.terrain.road_center(z-13),z-13))+Vector3.UP*.9)
        await capture("v95-pass")
        var bend:=Vector2(-170,trip.terrain.trip_center(-170))
        suv.position=trip.ground(bend)+Vector3.UP*.65
        suv.rotation.y=-1.
        trip.terrain.update_chunks(suv.position)
        lens.position=trip.ground(Vector2(-158,trip.terrain.trip_center(-158)))+Vector3.UP*1.52
        lens.look_at(suv.position+Vector3.UP*.12)
        await capture("v99-trail")
        lens.position=trip.ground(Vector2(-159,trip.terrain.trip_center(-159)+3))+Vector3.UP*1.3
        lens.look_at(suv.position+Vector3(0,1.7,4))
        await capture("v100-valley")
        suv.position=junction+Vector3.UP*.65
    trip.life.clock=147
    var camp_point:Vector3=trip.camp.global_position
    trip.terrain.update_chunks(camp_point)
    lens.position=camp_point+Vector3(8,3.7,12)
    lens.look_at(camp_point+Vector3.UP*1.8)
    await capture("v10-night-camp")
    get_viewport().canvas_cull_mask=mask
    trip.queue_free()
    for frame in 5: await get_tree().process_frame
