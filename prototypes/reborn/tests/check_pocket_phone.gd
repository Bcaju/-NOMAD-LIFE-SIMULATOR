extends SceneTree
const Scene=preload("res://immersion.tscn")
const SAVE: String="user://reborn-30-pocket-test.cfg"
var world: Node3D
var ui: Control
var checks:=0
var fails:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,msg: String) -> void:
    checks+=1
    if not ok:
        fails+=1
        push_error(msg)
func tap(key: String) -> void:
    var b: Rect2=ui.phone_button(key)
    check(b.has_area(),"Visible hit rect: "+key)
    var p: Vector2=ui.scaled_rect(b).get_center()
    ui.route_touch(1,true,p)
    ui.route_touch(1,false,p)
func test_geometry(page: String,keys: Array) -> void:
    ui.open_phone(page)
    var body: Rect2=ui.phone_panel()
    var all: Array=keys+ui.PHONE_TABS+["CLOSE"]
    for i in range(all.size()):
        var a: Rect2=ui.phone_button(all[i])
        check(a.has_area() and body.encloses(a),"Phone bounds "+page+" "+all[i])
        for j in range(i+1,all.size()):
            var b: Rect2=ui.phone_button(all[j])
            if a.intersects(b): check(false,"Overlap "+page+" "+all[i]+" "+all[j])
func run() -> void:
    if FileAccess.file_exists(SAVE): DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
    world=Scene.instantiate()
    root.add_child(world)
    world.set_touch(true)
    world.clock_running=false
    ui=world.touch_ui
    ui.settings_path=SAVE
    for i in range(5): await physics_frame
    ui.open_phone()
    check(ui.phone_panel().size.y>ui.phone_panel().size.x,"Portrait phone")
    check(ui.phone_device.skin==0,"Default wine")
    check(ui.drive_vector()==Vector3(0,0,1),"Phone braking retained")
    tap("APP_STYLE")
    check(ui.phone_page=="style","Launcher opens device selector")
    tap("STYLE_SLATE")
    check(ui.phone_device.skin==1 and FileAccess.file_exists(SAVE),"Slate skin applied and saved")
    ui.phone_device.skin=0
    check(ui.load_preferences() and ui.phone_device.skin==1,"Saved device restores")
    tap("HOME")
    tap("APP_BANK")
    check(ui.phone_page=="bank","Real launcher to bank")
    var cash: int=world.economy.wallet
    tap("TO_SAVINGS")
    tap("AMOUNT_500")
    tap("TRANSFER")
    check(world.economy.wallet==cash-500 and world.economy.savings==500,"Existing money transfer is real")
    tap("HOME")
    tap("APP_SERVICE")
    check(ui.phone_page=="service","Services shortcut")
    tap("HOME")
    tap("APP_MAP")
    check(ui.phone_page=="map","Map shortcut")
    var map: Rect2=ui.phone_area()
    check(absf(map.size.x/map.size.y-ui.phone_map.PIXELS.x/ui.phone_map.PIXELS.y)<0.02,"Map projection aspect")
    var dst:=Vector2(world.road_x(-200),-200)
    var point: Vector2=ui.phone_map.to_screen(dst,map)*ui.scale_factor()
    ui.route_touch(2,true,point)
    ui.route_touch(2,false,point)
    check(ui.phone_map.has_waypoint and ui.phone_map.waypoint.distance_to(dst)<0.5,"Real world waypoint from portrait map")
    tap("ZOOM+")
    check(ui.phone_map.zoom>1.0,"Zoom works")
    tap("CLEAR")
    check(not ui.phone_map.has_waypoint,"Clear route")
    test_geometry("home",["APP_MAP","APP_VEHICLE","APP_BANK","APP_MARKET","APP_WORK","APP_PROFILE","APP_CAMP","APP_SERVICE","APP_STYLE"])
    test_geometry("style",["STYLE_WINE","STYLE_SLATE"])
    test_geometry("bank",["TO_SAVINGS","FROM_SAVINGS","AMOUNT_500","AMOUNT_1000","AMOUNT_2500","TRANSFER"])
    test_geometry("map",["ZOOM-","ZOOM+","CENTER","CLEAR"])
    test_geometry("vehicle",["BODY","SETTINGS"])
    test_geometry("fleet",["PAINT_PAGE","MODEL_trail","MODEL_khangai","MODEL_steppe"])
    test_geometry("market",["FLEET_PAGE","BUY_pine","SELL_pine","BUY_sand","SELL_sand","BUY_slate","SELL_slate"])
    test_geometry("profile",["AUTH_GOOGLE","AUTH_PHONE","AUTH_LOGOUT","NAME_Nomad","NAME_Steppe","NAME_Trail"])
    test_geometry("camp",["LIFE_PAGE","SERVICE_PAGE","CAMP_NAV","SUM_NAV","BUY_20","BUY_40","UNLOAD","REFILL"])
    test_geometry("life",["CAMP_PAGE","GER_DOOR","EAT","DRINK","REST"])
    test_geometry("service",["CAMP_PAGE","FOOD","TEA","REPAIR","WORKSHOP_NAV"])
    test_geometry("work",["DELIVERY","HERD"])
    test_geometry("work",["ADVANCE","NAV","CANCEL_JOB"])
    tap("HOME")
    tap("APP_STYLE")
    tap("STYLE_WINE")
    check(ui.phone_device.skin==0,"Switch original wine housing")
    tap("CLOSE")
    check(ui.menu=="" and ui.drive_vector()==Vector3.ZERO,"Close restores control")
    if FileAccess.file_exists(SAVE): DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
    world.vehicle.engine_running=false
    world.vehicle.engine_audio.update_engine(.1,0,0,false,false)
    await process_frame
    world.queue_free()
    await process_frame
    print("REBORN 3.0 Pocket phone checks: ","PASS" if fails==0 else "FAIL"," (",checks," checks)")
    quit(0 if fails==0 else 1)
