extends "res://scripts/frontier/frontier.gd"

var household
var garage = preload("res://scripts/steppe/garage.gd").new()
var den: Vector3
var wolf := Node3D.new()
var dog := Node3D.new()
var wild := Node3D.new()
var chair := Node3D.new()
var interior := Node3D.new()
var buildings := {}
var porch := OmniLight3D.new()
var indoor := OmniLight3D.new()
var dog_tag := Label3D.new()
var find_sheep := false
var countdown := 90.0
var phone := Label.new()
var cabin_light := OmniLight3D.new()
var villagers: Array[Node3D] = []
var clothing := {}
var danger := Node3D.new()
var rider_home := Vector3.ZERO
var hour := 0.0
var enemy_day := -1
var language := "mn"
const Labels = preload("res://scripts/steppe/labels.gd")
var tow_target := -1
var flood := Node3D.new()
var previous_event := ""

func _ready() -> void:
    super()
    language = str(Settings.values.get("language","mn"))
    household = preload("res://scripts/steppe/household.gd").new(self)
    garage.setup(self)
    $UAZ.saving.connect(household.save)
    $UAZ.loaded.connect(household.restore)
    build_region()
    build_phone()
    after_build()
    if get_tree().get_meta("resume_auto",false):
        get_tree().remove_meta("resume_auto")
        $UAZ.motor.stop_engine()
        $UAZ.load_vehicle(household.auto_path)
    Labels.apply(layer,language=="mn")
    add_child(flood)
    flood.position = Vector3(-120,-1.9,220)
    block(flood,Vector3.ZERO,Vector3(55,0.1,55),Color.STEEL_BLUE)
    flood.hide()
    print("STEPPE V6 READY")

func build_phone() -> void:
    var box := menu.get_child(0)
    var tabs: TabContainer = box.get_child(1)
    var pages := {"Auto":["Door","Hood","Boot","Paint","Plate","Suspension","Parts","Trailer","Free car","Tow"],
        "Life":["Character","Deel","Hat","Boots","Eat","Drink","Hay","Feed","Milk","Wool","Sell goods","Bankhar","Find","Lasso","Race"],
        "Build":["Fence","House","Barn","Solar","Garage+","Chair","Enter ger","Move chair","Wood","Stove"],
        "Phone":["Bank","Listings","Company","Job offer","Work","Daily","Festival","Save","Restore auto","MN / EN"]}
    for tab in pages:
        var grid := GridContainer.new()
        grid.columns = 4
        grid.name = tab
        tabs.add_child(grid)
        for title in pages[tab]:
            var label: String = title
            if title in household.COST: label += " ₮%d" % household.COST[title]
            control(grid,label,title)
    box.add_child(phone)
    box.move_child(phone,2)
    var run := HBoxContainer.new()
    run.name = "WalkActions"
    layer.add_child(run)
    run.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    run.offset_left = -250
    run.offset_top = -95
    rider.controls.visibility_changed.connect(func(): run.visible = rider.walking)
    run.hide()
    control(run,"Run","Run")
    control(run,"Jump","Jump")
    control(run,"Ger","Enter ger")

func build_region() -> void:
    var center: Vector2 = career.SITES.Aimag
    for i in range(12):
        var point := ground(center + Vector2(-22 if i%2 else 22, floori(i/2.0)*18-45))
        var height := 5.0 + (i%3)*3
        block(self,point+Vector3.UP*height/2,Vector3(12,height,10),Color.BISQUE)
        for floor_id in range(i%3+1):
            block(self,point+Vector3(0,2+floor_id*3,5.1),Vector3(10,1.5,0.1),Color.STEEL_BLUE)
        var npc := Node3D.new()
        add_child(npc)
        villagers.append(npc)
        block(npc,Vector3.UP,Vector3(0.5,1.5,0.4),Color.DARK_BLUE if i==0 else Color.INDIAN_RED)
        block(npc,Vector3.UP*1.9,Vector3.ONE*0.42,Color.TAN)
    for animal in [wolf,dog,wild]:
        add_child(animal)
        var color := Color.GRAY if animal==wolf else (Color.BLACK if animal==dog else Color.SADDLE_BROWN)
        block(animal,Vector3.UP*0.7,Vector3(0.6,0.6,1.3),color)
        block(animal,Vector3(0,1,-0.7),Vector3.ONE*0.46,color)
        for z in [-0.4,0.4]:
            block(animal,Vector3(0,0.23,z),Vector3(0.34,0.5,0.17),color)
    wild.scale = Vector3.ONE*1.6
    den = ground(career.SITES.Plot+Vector2(38,27)) if career.SITES.Plot.y>10000 else ground(Vector2(189,84))
    wolf.position = den
    dog.position = ground(career.SITES.Plot+Vector2(3,5))
    dog.add_child(dog_tag)
    dog_tag.position.y = 1.35
    dog_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    dog_tag.visibility_range_end = 16
    dog_tag.font_size = 23
    camp.add_child(porch)
    interior.add_child(indoor)
    porch.position = Vector3(0,2.3,3.6)
    indoor.position = Vector3(0,2.4,0)
    for lamp in [porch,indoor]:
        lamp.light_color = Color("#ffcf91")
        lamp.light_energy = 2.5
        lamp.omni_range = 8
        lamp.hide()
    var base: Vector2 = career.SITES.Plot
    for key in ["Fence","House","Garage+","Barn","Solar","Winter pen"]:
        var structure := Node3D.new()
        buildings[key] = structure
        add_child(structure)
        structure.position = ground(base+Vector2(buildings.size()*9-27,-12))
        if key=="Winter pen":
            structure.position=ground(base+Vector2(9,6))
            block(structure,Vector3(0,1.25,-3),Vector3(9,2.5,0.2),Color.SADDLE_BROWN)
            block(structure,Vector3(0,2.55,-1.6),Vector3(9.5,0.2,3.5),Color.DARK_SLATE_GRAY)
            for side in [-1,1]:
                block(structure,Vector3(side*4.4,0.95,0),Vector3(0.2,1.9,6),Color.SIENNA)
                for h in [0.55,1.2]:
                    block(structure,Vector3(side*2.8,h,3),Vector3(3.4,0.16,0.16),Color.BURLYWOOD)
        elif key == "Fence":
            for i in range(12): block(structure,Vector3(i*1.2,0.8,0),Vector3(0.25,1.6,0.25),Color.SADDLE_BROWN)
            block(structure,Vector3(6.6,1,0),Vector3(14,0.2,0.15),Color.SADDLE_BROWN)
        elif key == "Garage+":
            var bay=preload("res://scripts/steppe/forms.gd").new()
            var slate:=Color("#34404a")
            var steel:=Color("#89999e")
            bay.box(Vector3(0,3.44,0),Vector3(7.6,0.22,7.6),slate)
            bay.box(Vector3(0,1.68,-3.45),Vector3(7,3.4,0.14),steel)
            for side in [-1,1]:
                bay.box(Vector3(side*3.44,1.68,0),Vector3(0.15,3.4,7),steel)
                bay.box(Vector3(side*3,1.65,3.4),Vector3(1,3.3,0.18),slate)
                bay.box(Vector3(side*2.48,1.55,3.52),Vector3(0.1,3.1,0.12),Color.GOLD)
                bay.box(Vector3(side*1.47,0.045,0),Vector3(0.075,0.04,6.6),Color.GOLD)
                bay.box(Vector3(side*1.6,3.29,0),Vector3(0.17,0.08,4.6),Color.WHITE)
                for i in 14:
                    bay.box(Vector3(side*3.54,1.68,i*0.5-3.25),Vector3(0.08,3.4,0.065),slate)
            bay.box(Vector3(2.9,0.46,-1.6),Vector3(0.78,0.9,2.3),Color.FIREBRICK)
            for i in 4:
                bay.box(Vector3(2.49,i*0.19+0.2,-1.6),Vector3(0.06,0.045,1.92),steel)
            bay.finish(structure,"workshop",145)
            var walls:=StaticBody3D.new()
            walls.name="Walls"
            walls.collision_layer=0
            structure.add_child(walls)
            for i in 3:
                var collider:=CollisionShape3D.new()
                var shape:=BoxShape3D.new()
                shape.size=Vector3(7,3.4,0.14) if i==0 else Vector3(0.15,3.4,7)
                collider.position=Vector3(0,1.68,-3.45) if i==0 else Vector3(3.44 if i==1 else -3.44,1.68,0)
                collider.shape=shape
                walls.add_child(collider)
            structure.hide()
        elif key == "Solar":
            block(structure,Vector3.UP*1.4,Vector3(5,0.3,3),Color.MIDNIGHT_BLUE)
            for x in range(-2,3):
                block(structure,Vector3(x,1.56,0),Vector3(0.025,0.02,3),Color.SILVER)
            block(structure,Vector3(0,1.56,0),Vector3(5,0.02,0.025),Color.SILVER)
            block(structure,Vector3(1,0.32,0),Vector3(0.9,0.64,0.6),Color.DARK_SLATE_GRAY)
            block(structure,Vector3.UP*0.7,Vector3(0.3,1.4,0.3),Color.DARK_GRAY)
        else:
            block(structure,Vector3.UP*1.8,Vector3(7,3.6,7),Color.WHEAT)
            block(structure,Vector3.UP*3.7,Vector3(8,0.4,8),Color.MAROON)
            block(structure,Vector3(0,1.25,3.51),Vector3(3,2.5,0.2),Color.DARK_SLATE_GRAY)
    add_child(interior)
    interior.position = camp.position + Vector3.UP*180
    interior.add_child(chair)
    chair.position = Vector3(1.5,0,-1)
    block(chair,Vector3.UP*0.49,Vector3(0.72,0.10,0.68),Color.SADDLE_BROWN)
    for x in [-0.29,0.29]:
        for z in [-0.27,0.27]:
            block(chair,Vector3(x,0.22,z),Vector3(0.07,0.44,0.07),Color.SADDLE_BROWN)
    block(chair,Vector3(0,1,-0.35),Vector3(0.8,0.9,0.1),Color.BROWN)
    block(interior,Vector3.DOWN*0.1,Vector3(10,0.2,10),Color.MAROON)
    block(interior,Vector3(0,0.65,-2),Vector3(1,1.3,1),Color.DARK_SLATE_GRAY)
    for side in [-1,1]:
        block(interior,Vector3(side*5,2,0),Vector3(0.2,4,10),Color.LINEN)
        block(interior,Vector3(0,2,side*5),Vector3(10,4,0.2),Color.LINEN)
    interior.add_child(cabin_light)
    cabin_light.position = Vector3.UP*3
    cabin_light.omni_range = 8
    interior.hide()
    for key in ["Deel","Hat","Boots","Hair"]:
        var item := Node3D.new()
        rider.body.add_child(item)
        clothing[key] = item
        match key:
            "Deel":
                block(item,Vector3.UP*0.93,Vector3(0.62,1.04,0.39),Color.MAROON)
                block(item,Vector3.UP*0.89,Vector3(0.65,0.12,0.41),Color.GOLD)
            "Hat": block(item,Vector3.UP*1.87,Vector3(0.5,0.29,0.5),Color.DARK_BLUE)
            "Hair": block(item,Vector3(0,1.47,0.22),Vector3(0.44,0.56,0.16),Color.BLACK)
            "Boots":
                for side in [-1,1]: block(item,Vector3(side*0.14,0.13,-0.04),Vector3(0.24,0.26,0.33),Color.SADDLE_BROWN)
    add_child(danger)
    for i in range(10): block(danger,Vector3(i,1,0),Vector3(0.8,2+sin(i),0.9),Color.ORANGE_RED)

func visit(value: bool) -> void:
    if value:
        rider_home = rider.position
        rider.position = interior.position
        following = false
    else:
        rider.body.position=Vector3.ZERO
        rider.body.rotation=Vector3.ZERO
        for leg in rider.legs: leg.rotation=Vector3.ZERO
        rider.position = rider_home
    rider.velocity = Vector3.ZERO
    rider.camera.position = Vector3(0,2.4,3.6) if value else Vector3(0,3,5)
    interior.visible = value
    rider.locked = value

func tell(text: String) -> void:
    notice = text
    notice_time = 3
    refresh = 0

func choose(action: String) -> void:
    if household == null: return
    if action == "Run":
        rider.sprint = not rider.sprint
        return
    if action == "Jump":
        rider.jump = true
        return
    if household.inside and action not in ["Menu","Enter ger","Chair","Move chair","Stove","Lamp","Eat","MN / EN"]:
        tell("Exit ger first")
        return
    if action in ["Menu","GPS","Horse","Exit / Enter","Herd"] or action.begins_with("@") or action in career.FLEET or action in career.SPECIES or action in ["Fuel","Wash","Repair","Sell sheep","Graze","Breed","Cook","Sleep","Fish","Hunt","Loan","Repay","Shop","Taxi","Freight","Deliver","Business","Collect","Buy plot","Build ger","Move ger"]:
        career.pump_price = household.fuel_price()
        career.sale_price = household.sheep_price()
        super(action)
        if household.inside: rider.locked = true
        household.sync_fittings()
        return
    menu.hide()
    rider.locked = household.inside
    match action:
        "Save":
            $UAZ.save_vehicle()
            tell("Saved")
        "Restore auto":
            if rider.walking or actor_speed()>0.5 or $UAZ.motor.running or not FileAccess.file_exists(household.auto_path):
                tell("Need autosave • stop engine")
                return
            $UAZ.load_vehicle(household.auto_path)
        "MN / EN":
            language = "en" if language=="mn" else "mn"
            Settings.set_value("language",language)
            Labels.apply(layer,language=="mn")
        "Bank","Listings","Company":
            menu.show()
            rider.locked = true
            var tabs: TabContainer = menu.get_child(0).get_child(1)
            tabs.current_tab = 1 if action=="Listings" else 3
        "Tow":
            if rider.walking or actor_speed() > 0.5 or household.s.trailer:
                tell("Stop beside car • detach trailer")
                return
            if tow_target >= 0:
                tow_target = -1
                tell("Released")
            else:
                for i in traffic.size():
                    if traffic[i].visible and vehicle.position.distance_to(traffic[i].position)<10:
                        tow_target = i
                        break
                tell("Towing" if tow_target >= 0 else "Move within 10 m")
        _: tell(household.act(action))

func update_flock(dt: float) -> void:
    var state: Dictionary = household.s
    var time: float = life.clock
    wild.visible = not state.caught
    wild.position = ground(Vector2(168+cos(time*0.13)*5,59+sin(time*0.13)*5))
    var attack: bool = fmod(time,240) > 170 and enemy_day != household.day()
    var target: Vector3 = sheep[0].position
    if state.Bankhar and dog.position.distance_to(target)>500:
        dog.position = target+Vector3.RIGHT*3
    dog.visible = state.Bankhar
    dog_tag.text = household.DOG_NAMES[state.dog_name]
    var pace := 9.0 if state.dog_meal==household.day() else 6.0
    dog.position = dog.position.move_toward(wolf.position if attack else target+Vector3.RIGHT*3,dt*pace)
    var defended: bool = state.Bankhar and dog.position.distance_to(wolf.position)<6
    wolf.position = wolf.position.move_toward(target if attack and not defended else den,dt*2)
    if attack and not defended and wolf.position.distance_to(target)<2:
        enemy_day = household.day()
        if not state.Fence and not state.Bankhar:
            sheep[0].position = ground(career.SITES.Plot+Vector2(60,30)) if career.SITES.Plot.y>10000 else ground(Vector2(210,80))
            tell("Lost sheep • Life → Find")
    if not following:
        var storm:bool = household.event() in ["Dzud","Blizzard"]
        var center:=Vector2.ZERO
        for i in range(1,life.herd):
            center+=Vector2(sheep[i].position.x,sheep[i].position.z)
        center/=maxi(1,life.herd-1)
        for i in life.herd:
            var animal: Node3D = sheep[i]
            var p := animal.position
            if p.distance_squared_to(actor().position)>40000: continue
            var pos:=Vector2(p.x,p.z)
            var motion:=Vector2(sin(time*0.3+i),cos(time*0.3+i))*0.32
            if i>0:
                var shelter:Vector2=career.SITES.Plot+Vector2(9,6)
                if (storm or (state["Winter pen"] and life.season()==3)) and pos.distance_to(shelter)<150:
                    var spot:=shelter+Vector2.from_angle(i*2.4)*sqrt(float(i))*1.2
                    motion=(spot-pos).limit_length(1.7)
                elif pos.distance_to(center)>9:
                    motion+=pos.direction_to(center)*0.7
            pos+=motion*dt
            p.x=pos.x
            p.z=pos.y
            animal.position = ground(Vector2(p.x,p.z))
    if find_sheep:
        map.title = "Sheep"
        map.destination = Vector2(target.x,target.z)
        if actor().position.distance_to(target)<6: find_sheep = false

func _process(delta: float) -> void:
    super(delta)
    household.tick(delta)
    for i in sheep.size():
        var target:=0.58 if i==household.s.lamb else 1.0
        if not is_equal_approx(sheep[i].scale.x,target): sheep[i].scale=Vector3.ONE*target
    if tow_target >= 0:
        if not traffic[tow_target].visible or household.s.trailer or career.data.model==5: tow_target = -1
        else:
            var towed: Node3D = traffic[tow_target]
            var back: Vector3 = vehicle.position-vehicle.basis.z*5.4
            towed.position = ground(Vector2(back.x,back.z))
            towed.rotation.y = vehicle.rotation.y
            $UAZ.drive_power *= 0.58
    household.sync_fittings()
    garage.update(delta,household.s)
    porch.visible = household.s.lamp and household.s.power>0
    indoor.visible = porch.visible
    var current_event: String = household.event()
    if current_event != previous_event:
        previous_event = current_event
        flood.visible = current_event=="Flood"
        tell(Labels.MN.get(current_event,current_event) if language=="mn" else current_event)
    if flood.visible and household.near("Lake",45): $UAZ.drive_power *= 0.45
    if current_event=="Fire" and household.near("Forest",24):
        life.energy = maxf(0,life.energy-delta*3)
    countdown -= delta
    if countdown <= 0 and not household.inside and $UAZ.allow_save:
        countdown = 90
        $UAZ.save_vehicle(household.auto_path)
    hour += delta
    if hour < 0.2: return
    var state: Dictionary = household.s
    update_flock(hour)
    hour = 0
    for key in buildings: buildings[key].visible = state[key]
    var walls:StaticBody3D=buildings["Garage+"].get_node("Walls")
    walls.collision_layer=1 if state["Garage+"] else 0
    for key in clothing: clothing[key].visible = state.female if key=="Hair" else state[key] and Settings.values["wear_"+key]
    chair.visible = state.Chair
    cabin_light.visible = state.power>1 or state.heat>0
    danger.visible = household.event()=="Fire"
    danger.position = ground(career.SITES.Forest)
    for i in villagers.size():
        var point: Vector2 = career.SITES.Aimag if i else career.SITES.Town
        villagers[i].position = ground(point+Vector2(6+i%2*4, sin(life.clock*0.15+i)*15))
    var fmt := "Өдөр %d • %s • Цатгалан %d • Ус %d • Дулаан %d • Шагнал %d\nӨвс %d • Түлээ %d • Сүү %d • Ноос %d • Түлш ₮%d • Хонь ₮%d"
    if language=="en": fmt = "Day %d • %s • Food %d • Water %d • Warmth %d • Badges %d\nHay %d • Wood %d • Milk %d • Wool %d • Fuel ₮%d • Sheep ₮%d"
    phone.text = fmt % [household.day()+1, Labels.MN.get(current_event,current_event) if language=="mn" else current_event,state.hunger,state.water,state.warmth,state.badge,state.hay,state.wood,state.milk,state.wool,household.fuel_price(),household.sheep_price()]

func after_build() -> void:
    pass
