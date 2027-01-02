extends "res://pro_world.gd"
const ImmersionVehicle=preload("res://immersion_vehicle.gd")
const WalkPlayer=preload("res://walk_player.gd")
const MobileControls=preload("res://mobile_controls.gd")
const NomadEconomy=preload("res://nomad_economy.gd")
const NomadActivities=preload("res://nomad_activities.gd")
const NomadCamp=preload("res://nomad_camp.gd")
const AccountUI=preload("res://account_ui.gd")
const Settlement=preload("res://nomad_settlement.gd")
const FieldPhone=preload("res://field_phone.gd")
var settlement: Node3D
var field_phone: Node3D
var account_ui: Control
var camp: Node3D
var economy: RefCounted
var activities: Node3D
const PANEL_KEYS: Dictionary={KEY_J:"driver",KEY_K:"passenger",KEY_U:"rear_left",KEY_I:"rear_right",KEY_O:"hood",KEY_B:"cargo"}
var player: CharacterBody3D
var touch_ui: Control
var seated:=true
var walk_yaw:=0.0
var walk_pitch:=0.0
var message:=""
var message_time:=0.0
var notice: Label
var touch_enabled:=false
var needs_elapsed:=0.0

func create_vehicle() -> Node3D:
    return ImmersionVehicle.new()

func _ready() -> void:
    super._ready()
    player=WalkPlayer.new()
    player.setup(self)
    add_child(player)
    vehicle.collision_mask=11
    economy=NomadEconomy.new()
    var persistent: bool=DisplayServer.get_name()!="headless" and not "--capture" in OS.get_cmdline_user_args()
    economy.initialize("user://nomad-profile.cfg" if persistent else "")
    vehicle.configure_model(economy.active_model)
    apply_vehicle_edition()
    activities=NomadActivities.new()
    add_child(activities)
    activities.setup(self,economy)
    camp=NomadCamp.new()
    add_child(camp)
    camp.setup(self)
    settlement=Settlement.new()
    settlement.name="ExpandedSum"
    add_child(settlement)
    settlement.setup(self)
    terrain_material.set_shader_parameter("settlement_roads",true)
    if economy.fuel_ml==0: vehicle.engine_running=false
    var layer:=CanvasLayer.new()
    layer.layer=4
    add_child(layer)
    touch_ui=MobileControls.new()
    layer.add_child(touch_ui)
    touch_ui.setup(self)
    field_phone=FieldPhone.new()
    field_phone.name="PocketFieldSystems"
    add_child(field_phone)
    field_phone.setup(self)
    account_ui=AccountUI.new()
    layer.add_child(account_ui)
    account_ui.setup(self)
    notice=Label.new()
    notice.position=Vector2(12,114)
    notice.add_theme_font_size_override("font_size",18)
    notice.add_theme_color_override("font_shadow_color",Color.BLACK)
    notice.add_theme_constant_override("shadow_offset_x",2)
    notice.add_theme_constant_override("shadow_offset_y",2)
    drive_ui.add_child(notice)
    set_touch(OS.has_feature("mobile") or "--touch-ui" in OS.get_cmdline_user_args())

func apply_vehicle_edition() -> void:
    if economy!=null and economy.active_model=="trail":
        vehicle.model.paint.albedo_color=Color(economy.CATALOG[economy.active].color)

func select_vehicle_edition(key: String) -> bool:
    if not park_ready() or not seated:
        economy.notice="Park while seated to switch edition"
        return false
    if not economy.activate(key): return false
    apply_vehicle_edition()
    return true

func select_fleet(key: String) -> bool:
    if not seated or not park_ready() or activities.kind!="" or economy.cans20+economy.cans40>0:
        economy.notice="Park, finish job and unload cans before switching"
        return false
    if not economy.activate_model(key): return false
    vehicle.configure_model(key)
    apply_vehicle_edition()
    vehicle.engine_running=economy.fuel_ml>0
    camera_initialized=false
    return true

func build_drive_ui() -> void:
    super.build_drive_ui()
    compact_help.text="REBORN 3.1 / FIELD IMMERSION\nWASD Move/drive · E Exit/enter · G Ignition\nJ/K/U/I Doors · O Hood · B Cargo · F Nearest\nC View · H Lights · Q 4L · M Touch · R Reset"

func notify(text: String) -> void:
    message=text
    message_time=3.0

func set_touch(enable: bool) -> void:
    touch_enabled=enable
    touch_ui.close_menu()
    touch_ui.visible=enable
    vehicle.mobile_controls=Vector3.ZERO
    player.touch_motion=Vector2.ZERO
    var panel: PanelContainer=drive_status.get_parent()
    panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT if enable else Control.PRESET_BOTTOM_LEFT)
    panel.offset_left=12
    panel.offset_right=315
    panel.offset_top=12 if enable else -122
    panel.offset_bottom=118 if enable else -12
    panel.visible=not enable
    notice.visible=not enable
    compact_help.visible=not enable and camera_mode!=2
    compact_help.get_parent().visible=not enable and camera_mode!=2
    notice.position.y=135 if enable else 114

func paved_strength(x: float,z: float) -> float:
    var segment:=smoothstep(-249.0,-235.0,z)*(1.0-smoothstep(-143.0,-129.0,z))
    return segment*(1.0-smoothstep(1.98,2.18,absf(road_distance(x,z))))

func town_access(x: float,z: float) -> bool:
    var cx:=road_x(-185.0)
    return x>=cx-1.0 and x<=cx+33.0 and (absf(z+185.0)<2.6 or absf(z+175.0)<2.0)

func park_ready() -> bool:
    return vehicle.speed_kph()<1.3 and vehicle.global_basis.y.y>0.65

func safe_exit_position() -> Dictionary:
    var b: Basis=vehicle.global_basis.orthonormalized()
    for side in [-1.0,1.0]:
        for radius in [1.75,2.2,2.65]:
            var p: Vector3=vehicle.global_position+b*Vector3(side*radius,0,0.05)
            if absf(p.x)>HALF_X-1 or absf(p.z)>HALF_Z-1:
                continue
            p.y=surface_height(p.x,p.z)+0.07
            if surface_normal(p.x,p.z).y<0.65:
                continue
            var surf: Dictionary=vehicle.Surfaces.sample(self,p)
            if float(surf.get("depth",0.0))>0.30:
                continue
            var query:=PhysicsShapeQueryParameters3D.new()
            query.shape=player.capsule
            query.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*WalkPlayer.HEIGHT*0.5)
            query.collision_mask=6
            if get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
                return {"position":p,"door":"driver" if side<0 else "passenger"}
    return {}

func try_exit() -> bool:
    if not seated or not park_ready():
        notify("Stop on stable ground to exit")
        return false
    var site:=safe_exit_position()
    if site.is_empty():
        notify("No clear exit — move to level ground")
        return false
    seated=false
    drive_mode=true
    camera_mode=0
    look_yaw=0.0
    look_pitch=0.0
    camera_initialized=false
    right_look=false
    Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    vehicle.occupied=false
    vehicle.control_enabled=false
    vehicle.mobile_controls=Vector3.ZERO
    touch_ui.release_all()
    walk_yaw=vehicle.heading
    walk_pitch=0.0
    player.global_position=site.position
    player.avatar.rotation.y=walk_yaw
    player.set_active(true)
    vehicle.model.set_panel(site.door,true)
    notify("Walk near the vehicle to enter")
    return true

func try_enter() -> bool:
    if seated or not park_ready():
        return false
    var closest:=1000.0
    for key in ["driver","passenger","rear_left","rear_right"]:
        var p: Vector3=vehicle.model.panels[key].global_position
        closest=minf(closest,Vector2(p.x-player.global_position.x,p.z-player.global_position.z).length())
    if closest>2.5 or absf(player.global_position.y-vehicle.global_position.y)>2.0:
        notify("Move closer to a door")
        return false
    seated=true
    player.set_active(false)
    vehicle.occupied=true
    vehicle.control_enabled=true
    vehicle.model.close_panels()
    vehicle.mobile_controls=Vector3.ZERO
    touch_ui.release_all()
    drive_mode=true
    camera_mode=0
    look_yaw=0.0
    look_pitch=0.0
    camera_initialized=false
    right_look=false
    Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    notify("Close panels before driving")
    return true

func toggle_panel(key: String) -> bool:
    if not park_ready() or not vehicle.model.panels.has(key):
        notify("Park before operating a panel")
        return false
    if not seated and player.global_position.distance_to(vehicle.model.panels[key].global_position)>3.3:
        notify("Move closer to that panel")
        return false
    var opened: bool=not vehicle.model.panel_open(key)
    vehicle.model.set_panel(key,opened)
    notify(key.replace("_"," ").capitalize()+(" open" if opened else " closed"))
    return true

func nearest_panel() -> void:
    if not seated and is_instance_valid(camp):
        var local: Vector3=camp.ger.to_local(player.global_position)
        if camp.ger_inside() or Vector2(local.x,local.z-camp.ger_radius).length()<2.5:
            if camp.ger_entry(): notify("Ger door")
            return
    if seated:
        toggle_panel("driver")
        return
    var closest:=3.3
    var key:=""
    for item in vehicle.model.PANEL_ORDER:
        var dist: float=player.global_position.distance_to(vehicle.model.panels[item].global_position)
        if dist<closest:
            closest=dist
            key=item
    if key.is_empty():
        notify("Move closer to a panel")
    else:
        toggle_panel(key)

func reset_immersion() -> void:
    vehicle.model.close_panels()
    respawn_vehicle()
    player.set_active(false)
    vehicle.occupied=true
    vehicle.control_enabled=true
    vehicle.engine_running=economy.fuel_ml>0
    vehicle.signal_mode=0
    vehicle.mobile_controls=Vector3.ZERO
    seated=true
    camera_mode=0
    look_yaw=0.0
    look_pitch=0.0
    drive_mode=true
    camera_initialized=false
    touch_ui.close_menu()
    notify("Vehicle reset")

func touch_action(key: String) -> void:
    match key:
        "E":
            if seated: try_exit()
            else: try_enter()
        "G":
            if vehicle.toggle_engine():
                notify("Engine started" if vehicle.engine_running else "Engine stopped")
            else:
                notify("Sit in a parked vehicle to start or stop")
        "F": nearest_panel()
        "C":
            if seated:
                camera_mode=(camera_mode+1)%3
                look_yaw=0.0
                look_pitch=0.0
                camera_initialized=false
            else:
                walk_yaw=vehicle.heading
                walk_pitch=0
                camera_initialized=false
        "H": vehicle.lights_on=not vehicle.lights_on
        "Q":
            if not vehicle.drive_front_only: vehicle.low_range=not vehicle.low_range
            else: notify("Front-wheel drive — no low range")
        "R": reset_immersion()
        "LEFT": vehicle.toggle_signal(-1)
        "RIGHT": vehicle.toggle_signal(1)
        "HAZARD": vehicle.toggle_signal(2)
        "HORN": vehicle.horn()

func touch_look(relative: Vector2) -> void:
    if not seated:
        walk_yaw-=relative.x*0.006
        walk_pitch=clampf(walk_pitch-relative.y*0.006,-0.55,0.55)
    elif camera_mode==2:
        look_yaw=clampf(look_yaw-relative.x*0.004,-1.0,1.0)
        look_pitch=clampf(look_pitch-relative.y*0.004,-0.49,0.32)
    elif camera_mode==0:
        look_yaw=wrapf(look_yaw-relative.x*0.006,-PI,PI)
        look_pitch=clampf(look_pitch-relative.y*0.004,-0.34,0.48)

func _unhandled_input(event: InputEvent) -> void:
    if is_instance_valid(account_ui) and account_ui.visible: return
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode in PANEL_KEYS:
            toggle_panel(PANEL_KEYS[event.keycode])
            return
        if event.keycode==KEY_M:
            set_touch(not touch_enabled)
            return
        if event.keycode in [KEY_Z,KEY_X,KEY_T,KEY_N]:
            touch_action({KEY_Z:"LEFT",KEY_X:"RIGHT",KEY_T:"HAZARD",KEY_N:"HORN"}[event.keycode])
            return
        if event.keycode==KEY_ESCAPE and touch_enabled and touch_ui.menu!="":
            touch_ui.close_menu()
            return
        if event.keycode in [KEY_E,KEY_G,KEY_F,KEY_R]:
            touch_action(OS.get_keycode_string(event.keycode))
            return
        if not seated and event.keycode in [KEY_V,KEY_C]:
            return
        if not seated and event.keycode==KEY_ESCAPE:
            right_look=false
            Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
            return
    if not seated:
        if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
            right_look=event.pressed
            Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if right_look else Input.MOUSE_MODE_VISIBLE
            return
        if event is InputEventMouseMotion and right_look:
            touch_look(event.relative)
            return
    super._unhandled_input(event)

func _physics_process(_dt: float) -> void:
    if not is_instance_valid(touch_ui): return
    vehicle.mobile_controls=touch_ui.drive_vector() if touch_enabled and seated else Vector3.ZERO
    player.touch_motion=touch_ui.walk_vector() if touch_enabled and not seated else Vector2.ZERO
    if is_instance_valid(activities): activities.tick(_dt)
    if is_instance_valid(settlement): settlement.tick(_dt)
    if is_instance_valid(field_phone): field_phone.tick(_dt,touch_ui.menu=="phone")
    if economy!=null:
        if vehicle.engine_running:
            economy.burn(_dt,vehicle.controls().x,vehicle.powertrain.rpm,vehicle.low_range)
            if economy.fuel_ml<=0:
                vehicle.engine_running=false
                vehicle.powertrain.reset()
                notify("Out of fuel — return to camp to refill")
        needs_elapsed+=_dt
        if needs_elapsed>=60.0:
            needs_elapsed=0.0
            economy.hunger=maxi(0,economy.hunger-2)
            economy.rest_level=maxi(0,economy.rest_level-1)
            if not seated and not camp.ger_inside():
                economy.warmth=maxi(0,economy.warmth-(3 if season_mode==3 else 1))
            economy.fuel_dirty=true
        economy.checkpoint(_dt)

func update_drive_camera(dt: float) -> void:
    if seated or not is_instance_valid(player):
        # Original chase orbit, with the same ground and obstacle clipping.
        if camera_mode==0 and (touch_enabled or absf(look_yaw)>0.002 or absf(look_pitch)>0.002):
            var target: Vector3=vehicle.global_position+Vector3.UP*0.43
            var heading: Vector3=vehicle.forward().rotated(Vector3.UP,look_yaw)
            var distance: float=5.3 if touch_enabled else 6.55
            var elevation: float=1.75 if touch_enabled else 2.0
            var desired:=target-heading*distance+Vector3.UP*(elevation+look_pitch*4.0)
            var q:=PhysicsRayQueryParameters3D.create(target,desired,3)
            var h:=get_world_3d().direct_space_state.intersect_ray(q)
            if not h.is_empty(): desired=h.position+(target-h.position).normalized()*0.40
            desired.y=maxf(desired.y,surface_height(desired.x,desired.z)+0.55)
            camera.position=camera.position.lerp(desired,1.0-exp(-dt*8.0)) if camera_initialized else desired
            camera.position.y=maxf(camera.position.y,surface_height(camera.position.x,camera.position.z)+0.55)
            camera.look_at(target+vehicle.forward()*(1.15 if touch_enabled else 0.7),Vector3.UP)
            camera.fov=68.0 if touch_enabled else 76.0
            camera_initialized=true
        else:
            super.update_drive_camera(dt)
        return
    if is_instance_valid(camp) and camp.ger_inside():
        player.avatar.hide()
        var eye: Vector3=player.global_position+Vector3.UP*1.58
        var f:=Vector3(-sin(walk_yaw),walk_pitch,-cos(walk_yaw)).normalized()
        camera.position=eye
        camera.look_at(eye+f,Vector3.UP)
        camera.fov=82
        camera_initialized=false
        return
    player.avatar.show()
    var target: Vector3=player.global_position+Vector3.UP*1.2
    var f:=Vector3(-sin(walk_yaw),0,-cos(walk_yaw))
    var desired:=target-f*4.2+Vector3.UP*(1.45+walk_pitch*4.0)
    var query:=PhysicsRayQueryParameters3D.create(target,desired,7)
    var hit:=get_world_3d().direct_space_state.intersect_ray(query)
    if not hit.is_empty():
        desired=hit.position+(target-hit.position).normalized()*0.26
    desired.y=maxf(desired.y,surface_height(desired.x,desired.z)+0.35)
    camera.position=camera.position.lerp(desired,1.0-exp(-dt*10.0)) if camera_initialized else desired
    camera_initialized=true
    camera.look_at(target+f*0.6)
    camera.fov=70

func _process(delta: float) -> void:
    super._process(delta)
    if not is_instance_valid(touch_ui): return
    var show_help: bool=not touch_enabled and (not seated or camera_mode!=2)
    compact_help.visible=show_help
    compact_help.get_parent().visible=show_help
    if not seated:
        drive_status.text="ON FOOT  |  %.1f m from vehicle\n%s  ·  %s\nE Enter   F Nearest panel"%[player.global_position.distance_to(vehicle.global_position),"Engine running" if vehicle.engine_running else "Engine off",SEASON_NAMES[season_mode]]
    elif not vehicle.engine_running:
        drive_status.text="ENGINE OFF  |  PARK\nG / START to start engine\n%s  /  %s"%[SEASON_NAMES[season_mode],WEATHER_NAMES[weather_mode]]
    elif not vehicle.model.panels_closed():
        drive_status.text="PARK INTERLOCK\nClose all panels to drive\n%s  /  %s"%[SEASON_NAMES[season_mode],WEATHER_NAMES[weather_mode]]
    message_time=maxf(0.0,message_time-delta)
    notice.text=message if message_time>0 else ""
    if touch_enabled: touch_ui.queue_redraw()

func _notification(what: int) -> void:
    if economy!=null and what in [NOTIFICATION_WM_CLOSE_REQUEST,NOTIFICATION_APPLICATION_PAUSED]:
        economy.persist()
