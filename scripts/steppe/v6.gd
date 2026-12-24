extends "res://scripts/frontier/frontier.gd"

var household
var garage = preload("res://scripts/steppe/garage.gd").new()
var wolf := Node3D.new()
var dog := Node3D.new()
var wild := Node3D.new()
var chair := Node3D.new()
var interior := Node3D.new()
var buildings := {}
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

func _ready() -> void:
    super()
    language = str(Settings.values.get("language","mn"))
    household = preload("res://scripts/steppe/household.gd").new(self)
    garage.setup(self)
    $UAZ.saving.connect(household.save)
    $UAZ.loaded.connect(household.restore)
    build_region()
    build_phone()
    if get_tree().get_meta("resume_auto",false):
        get_tree().remove_meta("resume_auto")
        $UAZ.motor.stop_engine()
        $UAZ.load_vehicle(household.AUTO)
    print("STEPPE V6 READY")

func build_phone() -> void:
    var box := menu.get_child(0)
    var tabs: TabContainer = box.get_child(1)
    var pages := {"Auto":["Door","Hood","Boot","Paint","Plate","Suspension","Parts","Trailer","Free car"],
        "Life":["Character","Deel","Hat","Boots","Eat","Drink","Hay","Feed","Milk","Wool","Sell goods","Bankhar","Find","Lasso","Race"],
        "Build":["Fence","House","Barn","Solar","Garage+","Chair","Enter ger","Move chair","Wood","Stove"],
        "Phone":["Job offer","Work","Daily","Festival","Save","Restore auto","MN / EN"]}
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
    wolf.position = ground(Vector2(189,84))
    dog.position = ground(Vector2(152,57))
    var base: Vector2 = career.SITES.Plot
    for key in ["Fence","House","Garage+","Barn","Solar"]:
        var structure := Node3D.new()
        buildings[key] = structure
        add_child(structure)
        structure.position = ground(base+Vector2(buildings.size()*9-27,-12))
        if key == "Fence":
            for i in range(12): block(structure,Vector3(i*1.2,0.8,0),Vector3(0.25,1.6,0.25),Color.SADDLE_BROWN)
            block(structure,Vector3(6.6,1,0),Vector3(14,0.2,0.15),Color.SADDLE_BROWN)
        elif key == "Solar":
            block(structure,Vector3.UP*1.4,Vector3(5,0.3,3),Color.MIDNIGHT_BLUE)
            block(structure,Vector3.UP*0.7,Vector3(0.3,1.4,0.3),Color.DARK_GRAY)
        else:
            block(structure,Vector3.UP*1.8,Vector3(7,3.6,7),Color.WHEAT)
            block(structure,Vector3.UP*3.7,Vector3(8,0.4,8),Color.MAROON)
            block(structure,Vector3(0,1.25,3.51),Vector3(3,2.5,0.2),Color.DARK_SLATE_GRAY)
    add_child(interior)
    interior.position = camp.position + Vector3.UP*180
    interior.add_child(chair)
    chair.position = Vector3(1.5,0,-1)
    block(chair,Vector3.UP*0.4,Vector3(0.8,0.8,0.8),Color.BROWN)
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
    if household.inside and action not in ["Menu","Enter ger","Chair","Move chair","Stove","Eat","MN / EN"]:
        tell("Exit ger first")
        return
    if action in ["Menu","GPS","Horse","Exit / Enter","Herd"] or action.begins_with("@") or action in career.FLEET or action in career.SPECIES or action in ["Fuel","Wash","Repair","Sell sheep","Graze","Breed","Cook","Sleep","Fish","Hunt","Loan","Repay","Shop","Taxi","Freight","Deliver","Business","Collect","Buy plot","Build ger","Move ger"]:
        career.pump_price = household.fuel_price()
        career.sale_price = household.sheep_price()
        super(action)
        if household.inside: rider.locked = true
        if career.data.model == 5: household.s.trailer = false
        return
    menu.hide()
    rider.locked = household.inside
    match action:
        "Save":
            $UAZ.save_vehicle()
            tell("Saved")
        "Restore auto":
            if rider.walking or actor_speed()>0.5 or $UAZ.motor.running or not FileAccess.file_exists(household.AUTO):
                tell("Need autosave • stop engine")
                return
            $UAZ.load_vehicle(household.AUTO)
        "MN / EN":
            language = "en" if language=="mn" else "mn"
            Settings.set_value("language",language)
        _: tell(household.act(action))

func update_flock(dt: float) -> void:
    var state: Dictionary = household.s
    var time: float = life.clock
    wild.visible = not state.caught
    wild.position = ground(Vector2(168+cos(time*0.13)*5,59+sin(time*0.13)*5))
    var attack: bool = fmod(time,240) > 170 and enemy_day != household.day()
    var target: Vector3 = sheep[0].position
    dog.visible = state.Bankhar
    dog.position = dog.position.move_toward(wolf.position if attack else target+Vector3.RIGHT*3,dt*6)
    var defended: bool = state.Bankhar and dog.position.distance_to(wolf.position)<6
    wolf.position = wolf.position.move_toward(target if attack and not defended else ground(Vector2(189,84)),dt*2)
    if attack and not defended and wolf.position.distance_to(target)<2:
        enemy_day = household.day()
        if not state.Fence and not state.Bankhar:
            sheep[0].position = ground(Vector2(210,80))
            tell("Lost sheep • Life → Find")
    if not following:
        for i in life.herd:
            var animal: Node3D = sheep[i]
            var p := animal.position
            if p.distance_squared_to(actor().position)>40000: continue
            p.x += sin(time*0.3+i)*dt*0.32
            p.z += cos(time*0.3+i)*dt*0.32
            animal.position = ground(Vector2(p.x,p.z))
    if find_sheep:
        map.title = "Sheep"
        map.destination = Vector2(target.x,target.z)
        if actor().position.distance_to(target)<6: find_sheep = false

func _process(delta: float) -> void:
    super(delta)
    household.tick(delta)
    garage.update(delta,household.s)
    countdown -= delta
    if countdown <= 0 and not household.inside:
        countdown = 90
        $UAZ.save_vehicle(household.AUTO)
    hour += delta
    if hour < 0.2: return
    var state: Dictionary = household.s
    update_flock(hour)
    hour = 0
    for key in buildings: buildings[key].visible = state[key]
    for key in clothing: clothing[key].visible = state.female if key=="Hair" else state[key]
    chair.visible = state.Chair
    cabin_light.visible = state.power>1 or state.heat>0
    danger.visible = household.event()=="Fire"
    danger.position = ground(career.SITES.Forest)
    for i in villagers.size():
        var point: Vector2 = career.SITES.Aimag if i else career.SITES.Town
        villagers[i].position = ground(point+Vector2(6+i%2*4, sin(life.clock*0.15+i)*15))
    var fmt := "Өдөр %d • %s • Цатгалан %d • Ус %d • Дулаан %d • Шагнал %d\nӨвс %d • Түлээ %d • Сүү %d • Ноос %d • Түлш ₮%d • Хонь ₮%d"
    if language=="en": fmt = "Day %d • %s • Food %d • Water %d • Warmth %d • Badges %d\nHay %d • Wood %d • Milk %d • Wool %d • Fuel ₮%d • Sheep ₮%d"
    phone.text = fmt % [household.day()+1, household.event(),state.hunger,state.water,state.warmth,state.badge,state.hay,state.wood,state.milk,state.wool,household.fuel_price(),household.sheep_price()]
