extends "res://world.gd"
const DriveCollision = preload("res://drive_collision.gd")
const DriveVehicle = preload("res://drive_vehicle.gd")
const DriveContact = preload("res://drive_contact.gd")
var physics_world: Node3D
var vehicle: Node3D
var drive_mode := true
var hood_view := false
var drive_ui: CanvasLayer
var drive_status: Label
var camera_initialized := false
var contact_patch: MeshInstance3D
var contact_elapsed := 0.0

func _ready() -> void:
    super._ready()
    physics_world=DriveCollision.new()
    physics_world.name="DriveCollision"
    add_child(physics_world)
    physics_world.populate(self)
    vehicle=create_vehicle()
    vehicle.setup(self)
    add_child(vehicle)
    respawn_vehicle()
    contact_patch=DriveContact.new()
    add_child(contact_patch)
    contact_patch.update_patch(self,vehicle)
    # Keep old environment-only scene and its existing camera controls available.
    clock_label.get_parent().get_child(0).hide()
    clock_label.hide()
    build_drive_ui()
    update_drive_camera(1.0)
    print("REBORN drive ready: ",physics_world.tree_count," tree colliders; ",physics_world.rock_count," outcrop colliders")

func create_vehicle() -> Node3D:
    return DriveVehicle.new()

func respawn_vehicle() -> void:
    var z:=95.0
    var x:=road_x(z)
    var ahead:=road_x(z-1.0)-x
    vehicle.place_at(x,z,-atan2(ahead,1.0))
    camera_initialized=false

func build_drive_ui() -> void:
    drive_ui=CanvasLayer.new()
    add_child(drive_ui)
    var panel:=PanelContainer.new()
    panel.position=Vector2(12,12)
    var bg:=StyleBoxFlat.new()
    bg.bg_color=Color(0.045,0.075,0.085,0.87)
    bg.set_corner_radius_all(8)
    bg.content_margin_left=12
    bg.content_margin_right=12
    bg.content_margin_top=8
    bg.content_margin_bottom=8
    panel.add_theme_stylebox_override("panel",bg)
    drive_ui.add_child(panel)
    var label:=Label.new()
    label.text="REBORN 2.1   /   TRAIL 4×4\nW/S Drive   A/D Steer   SPACE Brake\nQ Low range   C Camera   R Reset   V Survey\n1–4 Time   5–8 Weather   F1–4 Season   F5–7 Graphics"
    label.add_theme_font_size_override("font_size",15)
    panel.add_child(label)
    var state_panel:=PanelContainer.new()
    state_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    state_panel.offset_left=12
    state_panel.offset_right=314
    state_panel.offset_top=-97
    state_panel.offset_bottom=-12
    state_panel.add_theme_stylebox_override("panel",bg)
    drive_ui.add_child(state_panel)
    drive_status=Label.new()
    drive_status.add_theme_font_size_override("font_size",17)
    state_panel.add_child(drive_status)

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode==KEY_V:
            drive_mode=not drive_mode
            mouse_look=false
            Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
            vehicle.control_enabled=drive_mode
            camera_initialized=false
            if not drive_mode:
                var p:=vehicle.global_position
                camera.position=p+Vector3.UP*height_offset
                yaw=vehicle.heading
                pitch=-0.065
            return
        if event.keycode==KEY_R:
            respawn_vehicle()
            return
        if event.keycode==KEY_C and drive_mode:
            hood_view=not hood_view
            camera_initialized=false
            return
        if event.keycode==KEY_Q:
            vehicle.low_range=not vehicle.low_range
            return
        if event.keycode==KEY_SPACE and drive_mode:
            return
    if drive_mode and (event is InputEventMouseButton or event is InputEventMouseMotion):
        return
    super._unhandled_input(event)

func update_drive_camera(dt: float) -> void:
    var f: Vector3=vehicle.forward()
    var p: Vector3=vehicle.global_position
    if hood_view:
        var orientation: Basis=vehicle.global_basis*vehicle.model.shell.basis
        var desired: Vector3=p+orientation*Vector3(0,1.92,-0.86)
        camera.position=desired
        camera.look_at(desired-orientation.z*20.0+orientation.y*0.1,Vector3.UP)
        camera_initialized=false
        return
    var target:=p+Vector3.UP*1.40
    var desired:=target-f*7.2+Vector3.UP*2.45
    var query:=PhysicsRayQueryParameters3D.create(target,desired,3)
    var hit:=get_world_3d().direct_space_state.intersect_ray(query)
    if not hit.is_empty():
        desired=hit.position+(target-hit.position).normalized()*0.40
    desired.y=maxf(desired.y,surface_height(desired.x,desired.z)+0.55)
    if not camera_initialized:
        camera.position=desired
        camera_initialized=true
    else:
        camera.position=camera.position.lerp(desired,1.0-exp(-dt*7.0))
    camera.position.y=maxf(camera.position.y,surface_height(camera.position.x,camera.position.z)+0.55)
    camera.look_at(target+f*2.2,Vector3.UP)

func _process(delta: float) -> void:
    if not is_instance_valid(vehicle):
        return
    if drive_mode:
        advance_clock(delta)
        advance_weather(delta)
        advance_season(delta)
        refresh_projected_shadows()
        update_drive_camera(delta)
        if is_instance_valid(rain_field):
            rain_field.follow(camera.global_position)
    else:
        super._process(delta)
    contact_elapsed+=delta
    if contact_elapsed>=0.05:
        contact_elapsed=0.0
        contact_patch.update_patch(self,vehicle)
    var s: Dictionary=vehicle.surface
    drive_status.text=("%02d km/h  |  %s  |  %s\n%s  ·  Grip %.0f%%  ·  %s\n%s" % [
        roundi(vehicle.speed_kph()),"4L" if vehicle.low_range else "4H",
        "DRIVE" if drive_mode else "SURVEY",
        s.get("label","Ground"),float(s.get("grip",1.0))*100.0,
        "Water %.2f m"%float(s.get("depth",0.0)) if float(s.get("depth",0.0))>0.04 else GRAPHICS_NAMES[graphics_profile],
        SEASON_NAMES[season_mode]+"  /  "+WEATHER_NAMES[weather_mode]
    ])
