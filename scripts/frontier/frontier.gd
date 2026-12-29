extends "res://scripts/world/steppe.gd"

var rider = preload("res://scripts/frontier/rider.gd").new()
var map = preload("res://scripts/frontier/map.gd").new()
var career
var layer := CanvasLayer.new()
var menu := PanelContainer.new()
var stats := Label.new()
var gps := false
var traffic: Array[Node3D] = []
var animals: Array[Node3D] = []
var camp := Node3D.new()
var storm := false
var following := false
var sun_time := 0.0
var online
var effects = preload("res://scripts/frontier/effects.gd").new()

func _ready() -> void:
    super()
    layer.layer = 16
    add_child(layer)
    career = preload("res://scripts/frontier/career.gd").new(life, vehicle)
    $UAZ.saving.connect(career.save)
    $UAZ.loaded.connect(career.restore)
    add_child(rider)
    rider.setup(self, layer)
    map.world = self
    layer.add_child(map)
    map.position = Vector2(8, 244)
    map.mouse_filter = Control.MOUSE_FILTER_IGNORE
    career.priced_start=get_tree().get_meta("nomad_slot","")=="career"
    career.place_homestead()
    if get_tree().get_meta("showroom_launch",{}).get("kind","")=="ikhtamir":
        career.SITES.Plot=preload("res://scripts/steppe/ikhtamir.gd").CAMP
    build_town()
    add_child(effects)
    effects.setup(self)
    build_panel()

func actor() -> Node3D:
    return rider if rider.walking else vehicle

func actor_speed() -> float:
    return rider.velocity.length() if rider.walking else vehicle.linear_velocity.length()

func actor_basis() -> Basis:
    return rider.basis.rotated(Vector3.UP, PI) if rider.walking else vehicle.global_basis

func build_town() -> void:
    for site in career.SITES:
        if site in ["Lake","Ger","Market","Wash"]: continue
        var point := ground(career.SITES[site])
        if site in ["Garage","Fuel","Town"]:
            build_service(site,point)
            continue
        var sign := Label3D.new()
        sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        sign.text = site
        sign.position = point + Vector3.UP * 5
        sign.pixel_size = 0.024
        sign.visibility_range_end = 200
        add_child(sign)
        if site in ["North","South"]:
            block(self, point + Vector3.UP * 1.6, Vector3(7, 3.2, 5), Color.BURLYWOOD)
            block(self, point + Vector3.UP * 3.3, Vector3(8, 0.4, 6), Color.TEAL)
            block(self, point + Vector3(0, 1.3, 2.55), Vector3(3.6, 2.6, 0.2), Color.DARK_SLATE_GRAY)
    var pine:=CylinderMesh.new()
    pine.top_radius=0.055
    pine.bottom_radius=1.74
    pine.radial_segments=9
    pine.height=4.7
    pine.material=StandardMaterial3D.new()
    pine.material.albedo_color=Color("#395b42")
    var crowns:=MultiMesh.new()
    crowns.transform_format=MultiMesh.TRANSFORM_3D
    crowns.mesh=pine
    crowns.instance_count=64
    for i in range(32):
        var p := ground(Vector2(-500 + (i % 8) * 10, 8 + floori(i / 8.0) * 14 + sin(i) * 4))
        block(self, p + Vector3.UP * 2, Vector3(0.5, 4, 0.5), Color.SADDLE_BROWN)
        var height:=0.93+0.19*cos(i*3.7)
        for layer in 2:
            var scale_factor:=height*(1-0.24*layer)
            crowns.set_instance_transform(i*2+layer,Transform3D(Basis(Vector3.UP,i*0.6).scaled(Vector3.ONE*scale_factor),p+Vector3.UP*(3.55+layer*1.99)*height))
    var forest:=MultiMeshInstance3D.new()
    forest.multimesh=crowns
    forest.visibility_range_end=195
    add_child(forest)
    preload("res://scripts/world/terrain/roadside.gd").bridge(self)
    for i in range(5):
        var bot := Node3D.new()
        add_child(bot)
        block(bot, Vector3.UP * 0.6, Vector3(1.8, 1, 4), Color.INDIAN_RED)
        block(bot, Vector3.UP * 1.35, Vector3(1.6, 0.66, 2.6), Color.SLATE_GRAY)
        traffic.append(bot)
    add_child(camp)
    camp.position = ground(career.SITES.Plot)
    for spec in [[1.0,2.0,2.9,2.9],[2.55,1.1,2.92,0.59],[0.36,0.095,2.92,2.92],[1.73,0.095,2.92,2.92],[3.1,0.15,0.66,0.66]]:
        var ger:=MeshInstance3D.new()
        var fabric:=CylinderMesh.new()
        fabric.height=spec[1]
        fabric.bottom_radius=spec[2]
        fabric.top_radius=spec[3]
        fabric.radial_segments=32
        fabric.material=StandardMaterial3D.new()
        fabric.material.albedo_color=Color("#f0e5c9") if spec[1]>1 else Color("#345165")
        ger.mesh=fabric
        ger.position.y=spec[0]
        ger.visibility_range_end=150
        camp.add_child(ger)
    block(camp,Vector3(0,0.85,2.91),Vector3(1.1,1.7,0.13),Color("#ac4e24"))
    block(camp,Vector3(0.88,3.44,0),Vector3(0.13,1.46,0.13),Color("#45494d"))
    for i in range(4):
        var animal := Node3D.new()
        add_child(animal)
        animal.position = ground(Vector2(145 + i * 3, 62))
        var scale_factor: float = [0.7, 1.2, 1.4, 1.6][i]
        var tint: Color = [Color.GRAY,Color.BROWN,Color.BLACK,Color.TAN][i]
        block(animal, Vector3.UP * 0.8, Vector3(0.7, 0.75, 1.6), tint)
        block(animal, Vector3(0, 1.22, 0.8), Vector3(0.45, 0.7, 0.45), tint)
        for side in [-1,1]:
            for z in [-0.51,0.51]:
                block(animal,Vector3(side*0.228,0.27,z),Vector3(0.132,0.57,0.15),tint)
            block(animal,Vector3(side*0.225,1.54,0.78),Vector3(0.155,0.105,0.095),tint)
        block(animal,Vector3(0,1.16,1.063),Vector3(0.37,0.234,0.182),tint.darkened(0.36))
        animal.scale = Vector3.ONE * scale_factor
        animals.append(animal)

func control(parent: Node, title: String, action: String) -> void:
    var button := Button.new()
    button.text = title
    button.focus_mode = Control.FOCUS_NONE
    button.custom_minimum_size.y = 38
    parent.add_child(button)
    button.pressed.connect(choose.bind(action))

func build_panel() -> void:
    var row := HBoxContainer.new()
    row.name = "LegacyBar"
    layer.add_child(row)
    row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    row.grow_horizontal = Control.GROW_DIRECTION_BOTH
    row.offset_top = -42
    for label in ["Exit / Enter","Horse","Menu","GPS"]:
        control(row, label, label)
    layer.add_child(menu)
    menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
    menu.grow_vertical = Control.GROW_DIRECTION_BOTH
    var box := VBoxContainer.new()
    menu.add_child(box)
    box.add_child(stats)
    var tabs := TabContainer.new()
    tabs.custom_minimum_size = Vector2(700, 310)
    box.add_child(tabs)
    var groups := {"GPS":career.SITES.keys() + ["Job GPS"],
        "Garage":career.FLEET + ["Fuel","Wash","Repair"],
        "Herd":career.SPECIES + ["Sell sheep","Graze","Herd","Breed","Cook","Sleep","Fish","Hunt"],
        "Town":["Loan","Repay","Shop","Taxi","Freight","Deliver","Business","Collect","Buy plot","Build ger","Move ger"]}
    for group in groups:
        var grid := GridContainer.new()
        grid.name = group
        tabs.add_child(grid)
        grid.columns = 4
        for label in groups[group]:
            var title: String = label
            if label in career.FLEET:
                title += " ₮%s" % career.cost(career.FLEET.find(label))
            control(grid, title, ("@" if group == "GPS" else "") + label)
    online = preload("res://scripts/frontier/online.gd").new()
    online.name = "Online"
    tabs.add_child(online)
    online.setup(self)
    control(box, "Close", "Menu")
    menu.hide()

func _unhandled_key_input(event: InputEvent) -> void:
    if get_viewport().gui_get_focus_owner() is LineEdit: return
    if event is InputEventKey and event.pressed and not event.echo:
        match event.physical_keycode:
            KEY_E: choose("Exit / Enter")
            KEY_M: choose("Menu")
            KEY_G: choose("Horse")
            _:
                if not rider.walking: super(event)

func choose(action: String) -> void:
    if rider.seated and action in ["Exit / Enter","Horse"]:
        online.leave_team()
        return
    if action == "GPS":
        menu.get_child(0).get_child(1).current_tab = 0
        menu.hide()
    var p := actor().position
    notice_time = 3
    match action:
        "Menu","GPS":
            menu.visible = not menu.visible
            rider.locked = menu.visible
            notice_time = 0
        "Exit / Enter":
            var before:bool=rider.walking
            notice = rider.toggle()
            if before!=rider.walking and "garage" in self and career.data.model!=5: get("garage").swing_door()
            if not rider.walking: following = false
            terrain.vehicle = actor()
            $VehicleRecovery.process_mode = PROCESS_MODE_DISABLED if rider.walking else PROCESS_MODE_INHERIT
        "Herd":
            if rider.walking and (following or rider.position.distance_to(sheep[0].position) < 22):
                following = not following
                notice = "Following" if following else "Stopped"
            else:
                notice = "Approach sheep on foot"
            menu.hide()
            rider.locked = false
        "Horse":
            if rider.walking and career.data.animals[1] > 0:
                rider.mount()
                notice = "Mounted" if rider.mounted else "Walking"
            else:
                notice = "Walk and own a horse"
        _:
            if action.begins_with("@"):
                gps = action != "@Job GPS"
                if gps: career.target = action.substr(1)
                notice = "GPS updated"
            else:
                notice = career.perform(action, Vector2(p.x,p.z), actor_speed(), rider.walking)
                gps = true
            menu.hide()
            rider.locked = false
    refresh = 0

var thunder:AudioStreamPlayer
var thunder_delay:=-1.
var strike_wait:=8.
var flash:=0.

func rumble() -> AudioStreamWAV:
    var clip:=AudioStreamWAV.new()
    clip.format=AudioStreamWAV.FORMAT_16_BITS
    clip.mix_rate=12000
    var pcm:=PackedByteArray()
    pcm.resize(72000)
    var rng:=RandomNumberGenerator.new()
    rng.seed=102
    var bass:=0.
    var deep:=0.
    for i in 36000:
        var t:=float(i)/12000.
        bass=lerpf(bass,rng.randf_range(-1.,1.),.085)
        deep=lerpf(deep,bass,.055)
        var env:=smoothstep(0.,.04,t)*exp(-1.32*t)*(1.-smoothstep(2.5,3.,t))
        pcm.encode_s16(i*2,int(clampf((deep*2.6+bass*.43)*env,-1.,1.)*32767))
    clip.data=pcm
    return clip

func update_storm(dt:float) -> void:
    if not valley_sky: return
    var before:=flash
    if life.weather()!=1 or Settings.values.performance_mode:
        flash=0.
        strike_wait=8.
        thunder_delay=-1.
        if thunder.playing: thunder.stop()
    else:
        flash=maxf(0.,flash-dt*1.8)
        strike_wait-=dt
        if strike_wait<=0.:
            strike_wait=19.+4.*sin(life.clock)
            flash=1.
            thunder_delay=1.7
        elif thunder_delay>=0.:
            thunder_delay-=dt
            if thunder_delay<=0.:
                thunder_delay=-1.
                if thunder.stream: thunder.play()
    if flash!=before: valley_sky.set_shader_parameter("lightning",flash)

var wind_time:=0.
var valley_breeze:=0.

func _process(delta: float) -> void:
    super(delta)
    update_storm(delta)
    if valley_sky and valley_breeze>0.:
        wind_time+=delta*valley_breeze
        valley_sky.set_shader_parameter("wind_time",wind_time)
    var d: Dictionary = career.data
    if following:
        for i in life.herd:
            var desired: Vector3 = rider.position + rider.basis * Vector3(i % 3 * 1.5 - 1.5, 0, 3 + floori(i / 3.0) * 1.7)
            var step: Vector3 = sheep[i].position.move_toward(desired, delta * 5.5)
            sheep[i].position = ground(Vector2(step.x,step.z))
    for i in traffic.size():
        traffic[i].visible=i<Settings.values.traffic_count
        if not traffic[i].visible or traffic[i].has_meta("on_rope"): continue
        var direction := 1.0 if i%2==0 else -1.0
        var z := fposmod(direction*life.clock*8+i*150+65,750)-350
        var lane: float = terrain.road_center(z)+direction*1.6
        var offset := 0.0
        for obstacle in [vehicle,rider]:
            if obstacle==rider and not rider.walking: continue
            if absf(lane-obstacle.position.x)<4:
                offset = maxf(offset,4.0*(1.0-smoothstep(7,23,absf(z-obstacle.position.z))))
        traffic[i].position = ground(Vector2(lane+direction*offset,z))
        traffic[i].rotation.y = atan(terrain.road_center(z+1)-terrain.road_center(z)) + (PI if direction<0 else 0.0)
    if terrain.trip_road: effects.ford_contact(self)
    var speed:=0. if rider.walking else vehicle.linear_velocity.length()
    var muddy:bool=vehicle.surface_name=="MUD" or (vehicle.surface_name=="GRASS" and vehicle.road_wet>.5)
    if terrain.trip_road and speed>2. and vehicle.road_wet>.25 and vehicle.road_ice<.3 and vehicle.road_snow<.2:
        for tyre in [vehicle.rear_left,vehicle.rear_right]:
            if not tyre.is_in_contact(): continue
            var point:Vector3=tyre.get_contact_point()
            if terrain.rut_water(point.x,point.z)>.15:
                muddy=true
                break
    career.deposits(delta,speed,life.weather(),muddy,vehicle.water_depth>.12)
    if refresh < 0.199: return
    effects.update(self, not Settings.values.performance_mode)
    map.title = career.target if gps else "Job"
    map.destination = career.SITES[career.target] if gps else life.target()
    map.queue_redraw()
    stats.text = "%s  •  ₮%d  •  Debt %d  •  Food %d  •  %s  •  Dirt %d%% %s\nGoats %d   Horses %d   Cattle %d   Camels %d   |   Select outside range for GPS" % [
        career.FLEET[d.model],life.cash,d.debt,d.food,d.trip,d.dirt,"FLAT" if d.flat else "",d.animals[0],d.animals[1],d.animals[2],d.animals[3]]
    camp.visible = d.camp
    for i in animals.size(): animals[i].visible = d.animals[i] > 0
    if not rider.walking and d.model!=5 and vehicle.transmission.flat<0:
        vehicle.transmission.rock_strike(vehicle.rock_contacts,vehicle.linear_velocity.length())
        d.flat=vehicle.transmission.flat>=0 or d.flat
    career.apply_car()
    var visual := $UAZ/Visual
    var tint: Color = [Color("#596344"),Color.TAN,Color.SILVER,Color.BLUE,Color.WHITE,Color.RED,Color.WHITE][d.model]
    visual.scale = [Vector3.ONE,Vector3(1.03,1,1.04),Vector3(1.04,1.04,1.08),Vector3(0.92,0.75,0.98),Vector3(0.96,0.8,1),Vector3(0.34,0.67,0.59),Vector3.ONE][d.model]
    for part in ["Roof","Cabin","LowerBody"]:
        var coat:Color=tint.lerp(Color.SADDLE_BROWN,d.dirt*0.008)
        visual.get_node(part).material_override.albedo_color=coat.lerp(Color.ALICE_BLUE,d.coat_snow if part=="Roof" else 0.0)

var valley_sky:ShaderMaterial

func valley_light(brightness:float,twilight:float) -> void:
    var holder:WorldEnvironment=$World/WorldEnvironment
    if valley_sky==null:
        thunder=AudioStreamPlayer.new()
        add_child(thunder)
        thunder.volume_db=-10.
        if DisplayServer.get_name()!="headless": thunder.stream=rumble()
        holder.environment=holder.environment.duplicate()
        var dome:=Sky.new()
        dome.radiance_size=Sky.RADIANCE_SIZE_64
        valley_sky=ShaderMaterial.new()
        valley_sky.shader=preload("res://assets/textures/terrain/khangai_sky.gdshader")
        valley_sky.set_shader_parameter("grain_map",terrain.material.get_shader_parameter("grain_map"))
        dome.sky_material=valley_sky
        holder.environment.sky=dome
    var env:=holder.environment
    var sun:DirectionalLight3D=$World/Sun
    var cloud:=0. if life.weather()==0 else .84
    var top:=Color("#080f29").lerp(Color("#317bc1").lerp(Color("#687f95"),cloud),brightness)
    var edge:=Color("#152540").lerp(Color("#c4e0f4"),brightness).lerp(Color("#ffa36b"),twilight*(1.-cloud*.65))
    sun.light_color=sun.light_color.lerp(Color("#ffd7aa"),brightness*(1.-cloud)*.32)
    env.fog_light_color=edge.lerp(Color("#799ccc"),brightness*.52)
    var detailed:=not bool(Settings.values.performance_mode)
    # Preserve storm and dense weather fog, increase aerial perspective near sunset.
    if detailed and env.fog_enabled and not storm and life.weather()!=2:
        env.fog_density=.0015+.0011*twilight+.0006*cloud
    env.ambient_light_color=env.ambient_light_color.lerp(Color("#a2b9d1"),.17*brightness)
    sun.light_color=sun.light_color.lerp(Color("#ffbb79"),.38*twilight*(1.-cloud))
    var breeze:=0. if not detailed else (.72+cloud*.86)
    terrain.khangai.canopy.set_shader_parameter("breeze",breeze)
    valley_breeze=breeze
    valley_sky.set_shader_parameter("zenith",top)
    valley_sky.set_shader_parameter("horizon",edge)
    valley_sky.set_shader_parameter("sunlight",sun.light_color)
    valley_sky.set_shader_parameter("daylight",brightness)
    valley_sky.set_shader_parameter("overcast",cloud)
    valley_sky.set_shader_parameter("detailed",detailed)
    terrain.material.set_shader_parameter("sky_light",brightness if detailed else 0.)
    terrain.material.set_shader_parameter("cloud_cover",cloud)

func climate() -> void:
    super()
    storm = life.weather() == 3 and life.clock > 2400
    if terrain.trip_road:
        var gust:=sin(life.clock*1.32)
        if life.weather()==2:
            $World/WorldEnvironment.environment.fog_density=.012+.002*sin(life.clock*.25)
        if life.weather()==1:
            precipitation.gravity=Vector3(2.+gust*1.5,-20.,.7)
        elif life.weather()==3:
            precipitation.gravity=Vector3(1.+gust,-8.,0.)
    if storm:
        $UAZ.weather_grip *= 0.85
        $World/WorldEnvironment.environment.fog_density = 0.026
        precipitation.gravity = Vector3(8, -9, 0)
        if terrain.trip_road:
            var gust:=sin(life.clock*1.32)
            precipitation.gravity=Vector3(8.+gust*4.,-9.,gust*2.)
            $World/WorldEnvironment.environment.fog_density=.026+.005*gust
    sun_time = fmod(life.clock / 240.0 + 0.35, 1)
    var brightness := smoothstep(0.18,0.32,minf(sun_time,1.0 - sun_time))
    var twilight := 1.0-smoothstep(0.0,0.095,absf(minf(sun_time,1.0-sun_time)-0.25))
    if terrain.ford_water:
        terrain.ford_water.set_shader_parameter("daylight",brightness)
        terrain.ford_water.set_shader_parameter("overcast",0. if life.weather()==0 else .84)
        terrain.ford_water.set_shader_parameter("detailed",not Settings.values.performance_mode)
        terrain.ford_water.set_shader_parameter("vehicle_xz",Vector2(vehicle.position.x,vehicle.position.z))
    var glass:StandardMaterial3D=terrain.window_glass
    glass.albedo_color=Color("#ffc574").lerp(Color("#416078"),brightness)
    glass.emission_enabled=brightness<0.96
    if glass.emission_enabled: glass.emission=Color("#ffbc65")*(1.0-brightness)
    if life.weather()==0:
        $World/Sun.light_color = $World/Sun.light_color.lerp(Color("#ff965e"),twilight*0.8)
    $World/Sun.rotation_degrees.x = -360.0 * fmod(life.clock / 240.0 + 0.1, 1)
    if terrain.trip_road:
        valley_light(brightness,twilight)
        return
    var sky: ProceduralSkyMaterial = $World/WorldEnvironment.environment.sky.sky_material
    if not Settings.values.performance_mode and sky.sky_cover==null:
        var clouds:=NoiseTexture2D.new()
        clouds.width=512
        clouds.height=256
        clouds.seamless=true
        clouds.noise=FastNoiseLite.new()
        clouds.noise.frequency=0.017
        clouds.color_ramp=Gradient.new()
        clouds.color_ramp.offsets=PackedFloat32Array([0.48,0.64,0.84])
        clouds.color_ramp.colors=PackedColorArray([Color(0.56,0.65,0.73,0),Color(0.72,0.78,0.85,0.56),Color(1,1,1,0.92)])
        sky.sky_cover=clouds
    sky.sky_cover_modulate=Color(1,0.54,0.33).lerp(Color.WHITE,brightness)*Color(brightness,brightness,brightness,0 if Settings.values.performance_mode else 0.83)
    sky.sky_top_color = Color("#050a19").lerp(Color("#3075bf"), brightness)
    sky.sky_horizon_color = Color("#10142a").lerp(Color("#e98860"),brightness).lerp(Color("#c5daf0"),brightness * brightness)
    sky.sky_horizon_color = sky.sky_horizon_color.lerp(Color("#ff9666"),twilight*0.56)

func build_service(site:String, p:Vector3) -> void:
    # GPS coordinates mark the open forecourt. Keep a chase camera length clear.
    if site=="Town" and terrain.trip_road:
        var shop:=preload("res://scripts/realism/soum_shop.gd").new()
        add_child(shop)
        shop.position=p+Vector3(0,0,-14)
        shop.build()
        return
    if site in ["Garage","Town"]:
        p.z -= 14
        var wall := StaticBody3D.new()
        wall.name = site+"Wall"
        var shape := CollisionShape3D.new()
        shape.shape = BoxShape3D.new()
        shape.shape.size = Vector3(10,4.5,6.4)
        wall.add_child(shape)
        wall.position = p + Vector3.UP*2.05
        add_child(wall)
        for side in [-1,1]:
            block(self,p+Vector3(side*2,0.035,14),Vector3(0.13,0.04,6),Color.WHITE)
    var accent := Color("#1c847d") if site!="Fuel" else Color("#d77632")
    var height := 4.4 if site=="Garage" else 3.6
    if site=="Fuel":
        for side in [-1,1]:
            block(self,p+Vector3(side*2,1.8,0),Vector3(0.26,3.6,0.26),Color.LIGHT_GRAY)
            block(self,p+Vector3(side*2,0.8,0),Vector3(0.95,1.6,0.74),accent)
            block(self,p+Vector3(side*2,1.15,0.39),Vector3(0.65,0.38,0.05),Color.DARK_SLATE_GRAY)
    else:
        block(self,p+Vector3.UP*height/2,Vector3(10,height,6),Color("#d9d4bc"))
        for side in [-1,1]:
            block(self,p+Vector3(side*2.3,1.55,3.04),Vector3(4,3.1,0.12),Color("#24394a"))
            for i in range(3):
                block(self,p+Vector3(side*2.3,0.75+i*0.8,3.12),Vector3(4,0.06,0.06),Color.LIGHT_SLATE_GRAY)
    block(self,p+Vector3.UP*height,Vector3(10.5,0.64,6.5),accent)
    var sign := Label3D.new()
    if site=="Town":
        for x in [-2.3,2.3]:
            block(self,p+Vector3(x,1.91,3.18),Vector3(3.81,1.68,0.07),Color("#517588"))
            block(self,p+Vector3(x,2.94,3.58),Vector3(4.16,0.16,1.17),accent)
    if site=="Garage":
        for x in [-2.3,2.3]:
            block(self,p+Vector3(x,3.53,3.14),Vector3(1.88,0.095,0.136),Color.LIGHT_YELLOW)
    if site=="Fuel":
        block(self,p+Vector3(0,height-0.34,3.24),Vector3(10.5,0.14,0.09),Color.WHITE)
    sign.text = {"Town":"ХҮНСНИЙ ДЭЛГҮҮР","Fuel":"ШТС","Garage":"ЗАСВАР"}[site]
    if site=="Fuel":
        var back:=Label3D.new()
        back.text="ШТС   •   АИ-92   ДИЗЕЛЬ"
        back.rotation.y=PI
        back.position=p+Vector3(0,height,-3.31)
        back.pixel_size=.012
        back.visibility_range_end=90
        add_child(back)
    sign.position = p+Vector3(0,height,3.3)
    sign.font_size = 48
    sign.pixel_size = 0.011
    sign.visibility_range_end = 95
    add_child(sign)
