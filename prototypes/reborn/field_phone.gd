extends Node3D
const Handset=preload("res://handset_3d.gd")
const Mirror=preload("res://phone_screen.gd")
const PHOTO_DIR: String="user://nomad-photos"
const MAX_PHOTOS:=12
var world: Node3D
var handheld: Node3D
var wrist: Node3D
var charging:=false
var battery_fraction:=0.0
var bars:=0
var network: String="OFFLINE"
var coverage_elapsed:=0.0
var photo_busy:=false
var photos: Array[String]=[]
var preview: ImageTexture
var photo_index:=0
var photo_message: String=""
var photo_directory: String=PHOTO_DIR
var satellite_mode: String="auto"
var cable: Node3D
var photo_view: SubViewport
var screen_view: SubViewport
var screen_mirror: Control
var screen_elapsed:=0.0
var last_screen_page: String=""
var last_screen_skin: int=-1


func setup(owner: Node3D) -> void:
    world=owner
    handheld=Handset.new()
    handheld.name="HeldPocketPhone"
    world.camera.add_child(handheld)
    handheld.build(0,true,true)
    handheld.hide()
    wrist=Handset.new()
    wrist.name="WristPocketPhone"
    world.player.elbows[1].add_child(wrist)
    wrist.position=Vector3(.025,-.31,-.042)
    wrist.rotation=Vector3(-PI*.5,0,.1)
    wrist.build(0,false)
    wrist.hide()
    # Camera-held prop is in its own visual layer, excluded from camera photos.
    world.camera.cull_mask|=Handset.HELD_LAYER
    if DisplayServer.get_name()!="headless":
        screen_view=SubViewport.new()
        screen_view.name="PocketLiveScreen"
        screen_view.size=Vector2i(296,500)
        screen_view.disable_3d=true
        screen_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
        add_child(screen_view)
        screen_mirror=Mirror.new()
        screen_view.add_child(screen_mirror)
        screen_mirror.setup_mirror(world,world.touch_ui)
        handheld.set_screen_texture(screen_view.get_texture())
        wrist.set_screen_texture(screen_view.get_texture())
    scan_photos()
    update_coverage()

func location() -> Vector3:
    return world.vehicle.global_position if world.seated else world.player.global_position

func charge_source() -> String:
    if world.seated and world.vehicle.engine_running: return "Vehicle USB"
    if not world.seated and world.camp.ger_inside(): return "Home power"
    return ""

func toggle_charge() -> bool:
    if charging:
        charging=false
        return true
    if charge_source()=="":
        photo_message="Start car or enter the family ger"
        return false
    charging=true
    return true

func level() -> int: return clampi(ceili(world.economy.phone_charge/100.0),0,100)

func tower_bars_at(p: Vector3) -> int:
    var tower: Vector3=world.settlement.tower_tip()
    var dist:=Vector2(p.x-tower.x,p.z-tower.z).length()
    var strength:=1.0-dist/360.0
    var blocked:=false
    var eye:=p+Vector3.UP*1.6
    for i in range(1,13):
        var a:=lerpf(.04,.96,float(i)/13.0)
        var point:=eye.lerp(tower,a)
        if world.surface_height(point.x,point.z)>point.y-0.7:
            blocked=true
            break
    if blocked: strength-=.60
    return clampi(ceili(strength*4.0),0,4)

func satellite_available() -> bool:
    var p:=location()
    # Satellite needs a clear outdoor sky at the car, or a functional home dish/range.
    if world.economy.satellite_home and Vector2(p.x,p.z).distance_to(world.camp.home)<=24.0:
        return true
    if world.economy.satellite_car and p.distance_to(world.vehicle.global_position)<=9.0 and (world.seated or not world.camp.ger_inside()):
        return true
    return false

func update_coverage() -> void:
    bars=tower_bars_at(location())
    if world.economy.phone_charge<=0: network="OFF"
    elif satellite_mode=="satellite" and satellite_available(): network="SAT"
    elif satellite_mode!="cellular" and satellite_available() and bars<=1: network="SAT"
    elif bars>0: network="4G"
    else: network="OFFLINE"

func buy_terminal(home: bool) -> bool:
    return world.economy.buy_satellite(home)

func tick(dt: float,opened: bool) -> void:
    var e: RefCounted=world.economy
    var source:=charge_source()
    if charging and source=="": charging=false
    # Basis points per second, intentionally game-time values.
    var rate:=6.0 if charging else (-.38 if opened else -.08)
    if opened and not charging and network=="SAT": rate-=.18
    battery_fraction+=rate*dt
    var whole:=int(battery_fraction)
    if whole!=0:
        var next_charge:=clampi(e.phone_charge+whole,0,10000)
        if next_charge!=e.phone_charge:
            e.phone_charge=next_charge
            e.fuel_dirty=true
        battery_fraction-=whole
    coverage_elapsed+=dt
    if coverage_elapsed>=.5:
        coverage_elapsed=0.0
        update_coverage()
    if e.phone_charge==0 and opened and world.touch_ui.phone_page!="power":
        world.touch_ui.phone_page="power"
    if opened or handheld.progress>0.0:
        var skin: int=world.touch_ui.phone_device.skin
        if handheld.theme_index!=skin:
            handheld.build(skin,true,true)
            wrist.build(skin,false)
    handheld.progress=move_toward(handheld.progress,1.0 if opened else 0.0,dt*3.5)
    var t:=smoothstep(0.0,1.0,handheld.progress)
    var focus: bool=world.touch_ui.phone_3d_mode
    var use_wrist: bool=not focus and not world.seated and not world.camp.ger_inside() and world.touch_ui.phone_page!="style"
    handheld.visible=t>0.002 and not use_wrist
    wrist.visible=t>0.002 and use_wrist
    handheld.position=Vector3(.008,lerpf(-.28,.018,t),-.208) if focus else Vector3(.25,lerpf(-.34,-.065,t),-.355)
    var flip: bool=not focus and world.touch_ui.phone_page=="style"
    handheld.rotation=Vector3(lerpf(-.40,.035 if focus else .10,t),lerp_angle(0.0,PI if flip else (-.035 if focus else -.14),t),(-.018 if focus else -.13)*t)
    if is_instance_valid(screen_view) and opened:
        screen_elapsed+=dt
        var page: String=world.touch_ui.phone_page
        var skin: int=world.touch_ui.phone_device.skin
        if screen_elapsed>=.16 or last_screen_page!=page or last_screen_skin!=skin:
            screen_elapsed=0.0
            last_screen_page=page
            last_screen_skin=skin
            screen_mirror.update_mirror()
            screen_view.render_target_update_mode=SubViewport.UPDATE_ONCE
    wrist.scale=Vector3.ONE
    wrist.rotation.x=lerpf(-.30,-.90,t)
    world.player.phone_pose=t if use_wrist else 0.0
    handheld.update_display(level(),network)
    wrist.update_display(level(),network)

func scan_photos() -> void:
    photos.clear()
    var dir:=DirAccess.open(photo_directory)
    if dir!=null:
        for fname in dir.get_files():
            if fname.begins_with("nomad-") and fname.ends_with(".png"):
                photos.append(fname)
        photos.sort()
        photos.reverse()
    photo_index=0
    load_preview()

func load_preview() -> void:
    preview=null
    if not photos.is_empty() and photo_index>=0 and photo_index<photos.size():
        var img:=Image.load_from_file(photo_directory.path_join(photos[photo_index]))
        if img!=null and not img.is_empty(): preview=ImageTexture.create_from_image(img)

func browse_photo() -> void:
    if photos.is_empty(): return
    photo_index=(photo_index+1)%photos.size()
    load_preview()

func capture_photo() -> void:
    if photo_busy or world.economy.phone_charge<=0: return
    if DisplayServer.get_name()=="headless":
        photo_message="Photo requires graphics renderer"
        return
    if photos.size()>=MAX_PHOTOS:
        photo_message="Gallery full — delete a photo"
        return
    photo_busy=true
    photo_message="Taking photo..."
    var view:=SubViewport.new()
    photo_view=view
    view.size=Vector2i(640,360)
    view.world_3d=world.get_world_3d()
    view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    add_child(view)
    var cam:=Camera3D.new()
    view.add_child(cam)
    cam.global_transform=world.camera.global_transform
    cam.fov=world.camera.fov
    cam.near=world.camera.near
    cam.cull_mask=world.camera.cull_mask & ~Handset.HELD_LAYER
    cam.make_current()
    for i in range(3): await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var img:=view.get_texture().get_image()
    var ok:=false
    if img!=null and not img.is_empty():
        var absolute:=ProjectSettings.globalize_path(photo_directory)
        if DirAccess.make_dir_recursive_absolute(absolute)==OK:
            var name2: String="nomad-%d-%d.png"%[int(Time.get_unix_time_from_system()),Time.get_ticks_msec()]
            ok=img.save_png(photo_directory.path_join(name2))==OK
    view.queue_free()
    photo_view=null
    photo_busy=false
    photo_message="Photo saved locally" if ok else "Photo save failed"
    if ok: scan_photos()

func delete_photo() -> void:
    if photo_busy or photos.is_empty(): return
    var name2: String=photos[photo_index]
    if not name2.begins_with("nomad-") or not name2.ends_with(".png"): return
    if DirAccess.remove_absolute(ProjectSettings.globalize_path(photo_directory.path_join(name2)))==OK:
        photo_message="Photo deleted"
        scan_photos()

func screen_hit(pixel: Vector2) -> Vector2:
    if not handheld.visible or handheld.progress<.82 or not world.touch_ui.phone_3d_mode:
        return Vector2(-1,-1)
    var surface: Node3D=handheld.frame
    var camera: Camera3D=world.camera
    var origin:=surface.to_local(camera.project_ray_origin(pixel))
    var direction:=surface.global_basis.inverse()*camera.project_ray_normal(pixel)
    if direction.z>=-.001: return Vector2(-1,-1)
    var along: float=(Handset.SCREEN_Z-origin.z)/direction.z
    if along<0: return Vector2(-1,-1)
    var hit:=origin+direction*along
    var uv:=Vector2(hit.x/Handset.SCREEN_SIZE.x+.5,.5-hit.y/Handset.SCREEN_SIZE.y)
    if not Rect2(Vector2.ZERO,Vector2.ONE).has_point(uv): return Vector2(-1,-1)
    return world.touch_ui.phone_panel().position+Vector2(12,12)+uv*Vector2(296,500)

# Test helper and rendering diagnostics: map a real app control to the physical screen.
func screen_pixel(logical: Vector2) -> Vector2:
    var uv: Vector2=(logical-world.touch_ui.phone_panel().position-Vector2(12,12))/Vector2(296,500)
    var local:=Vector3((uv.x-.5)*Handset.SCREEN_SIZE.x,(.5-uv.y)*Handset.SCREEN_SIZE.y,Handset.SCREEN_Z)
    return world.camera.unproject_position(handheld.frame.to_global(local))
