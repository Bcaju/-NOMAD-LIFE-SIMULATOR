extends "res://drive_world.gd"
const ProVehicle=preload("res://pro_vehicle.gd")
var camera_mode:=0
var compact_help: Label
var look_yaw:=0.0
var look_pitch:=0.0
var right_look:=false

func create_vehicle() -> Node3D:
    return ProVehicle.new()

func build_drive_ui() -> void:
    super.build_drive_ui()
    compact_help=drive_ui.get_child(0).get_child(0)
    compact_help.text="REBORN 2.2   /   TRAIL PRO\nW/S Drive   A/D Steer   SPACE Brake\nQ 4H/4L   C View   H Lights   R Reset   V Survey"
    drive_status.get_parent().offset_top=-122

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode in [KEY_C,KEY_V,KEY_ESCAPE]:
            right_look=false
            Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
        if event.keycode==KEY_C and drive_mode:
            camera_mode=(camera_mode+1)%3
            look_yaw=0
            look_pitch=0
            camera_initialized=false
            return
        if event.keycode==KEY_H:
            vehicle.lights_on=not vehicle.lights_on
            return
    if drive_mode and camera_mode==2:
        if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
            right_look=event.pressed
            Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if right_look else Input.MOUSE_MODE_VISIBLE
            return
        if event is InputEventMouseMotion and right_look:
            look_yaw=clampf(look_yaw-event.relative.x*0.003,-1.0,1.0)
            look_pitch=clampf(look_pitch-event.relative.y*0.003,-0.49,0.32)
            return
    super._unhandled_input(event)

func update_drive_camera(dt: float) -> void:
    var p: Vector3=vehicle.global_position
    var b: Basis=vehicle.global_basis.orthonormalized()
    var f: Vector3=vehicle.forward()
    if camera_mode!=0:
        var model_space:=Vector3(0,0.95,-0.90) if camera_mode==1 else Vector3(-0.43,0.81,0.34)
        if "vehicle_kind" in vehicle and vehicle.vehicle_kind=="steppe": model_space=Vector3(0,0.61,-0.94) if camera_mode==1 else Vector3(-0.40,0.53,0.35)
        elif "vehicle_kind" in vehicle and vehicle.vehicle_kind=="khangai": model_space=Vector3(0,1.02,-1.0) if camera_mode==1 else Vector3(-0.46,0.88,0.38)
        camera.position=p+b*model_space
        var local_dir:=Vector3(0,-0.21 if camera_mode==2 else -0.025,-1).rotated(Vector3.RIGHT,look_pitch).rotated(Vector3.UP,look_yaw)
        camera.look_at(camera.position+b*local_dir,b.y)
        camera.fov=82 if camera_mode==2 else 76
        compact_help.visible=camera_mode!=2
        camera_initialized=false
        return
    camera.fov=76
    compact_help.visible=true
    var target:=p+Vector3.UP*0.43
    var desired:=target-f*6.55+Vector3.UP*2.00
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
    camera.look_at(target+f*2.0,Vector3.UP)

func _process(delta: float) -> void:
    super._process(delta)
    if not is_instance_valid(vehicle) or not is_instance_valid(drive_status):
        return
    # Compatibility renderer fallback: a bounded warm beam on the existing terrain
    # material plus two actual spot lights for nearby meshes. No occlusion shadows.
    terrain_material.set_shader_parameter("trail_lamps_enabled",vehicle.lights_on)
    if vehicle.lights_on:
        var left: SpotLight3D=vehicle.model.lamps[0]
        var right: SpotLight3D=vehicle.model.lamps[1]
        terrain_material.set_shader_parameter("trail_lamp_a",left.global_position)
        terrain_material.set_shader_parameter("trail_lamp_b",right.global_position)
        terrain_material.set_shader_parameter("trail_lamp_dir",-left.global_basis.z.normalized())
    var s: Dictionary=vehicle.surface
    drive_status.text="%02d km/h  |  %s  %s\n%04d RPM  ·  %d/4 tire contacts\n%s  |  Grip %.0f%%\n%s  /  %s"%[
        roundi(vehicle.speed_kph()),vehicle.powertrain.gear_label(),"4L" if vehicle.low_range else "4H",
        roundi(vehicle.powertrain.rpm),vehicle.grounded_wheels,s.get("label","Ground"),float(s.get("grip",1.0))*100.0,
        SEASON_NAMES[season_mode],WEATHER_NAMES[weather_mode]
    ]
