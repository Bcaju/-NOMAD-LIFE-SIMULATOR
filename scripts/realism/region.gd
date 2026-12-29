extends Node3D

var w
var critters: Array[Node3D] = []
var light := MeshInstance3D.new()
var field := Node3D.new()
var grove := Node3D.new()
var implements := Node3D.new()
var farm := Node3D.new()
var face := Node3D.new()
var arms: Array[Node3D] = []
var wetness := 0.0
var cloud := 0.0
var last_fine := -1

func setup(scene) -> void:
    w = scene
    var center: Vector2 = w.career.SITES.Capital
    var district := Node3D.new()
    add_child(district)
    for i in range(24):
        var point: Vector3 = w.ground(center+Vector2((40 if i%2 else -62),floori(i/2.0)*23-122))
        if i<16:
            var height := 15+i%4*4
            w.block(district,point+Vector3.UP*height*0.5,Vector3(15,height,14),Color.LIGHT_SLATE_GRAY)
            for j in range(5):
                w.block(district,point+Vector3(0,3+j*2.6,7.1),Vector3(12,1.2,0.1),Color.DARK_SLATE_BLUE)
        else:
            for j in range(2):
                var ger := MeshInstance3D.new()
                var yurt := CylinderMesh.new()
                yurt.bottom_radius = 4.0
                yurt.top_radius = 3.9 if j==0 else 0.65
                yurt.height = 2 if j==0 else 1.35
                yurt.radial_segments = 16
                ger.mesh = yurt
                ger.position = point+Vector3.UP*(1.0 if j==0 else 2.6)
                ger.visibility_range_end = 200
                district.add_child(ger)
    for key in ["Cafe","Hotel","Station"]:
        var point: Vector3 = w.ground(w.career.SITES[key])
        w.block(district,point+Vector3.UP*2,Vector3(9,4,6),Color.LIGHT_GOLDENROD)
        w.block(district,point+Vector3.UP*4,Vector3(10,0.5,7),Color.MAROON)
    var cross: Vector3 = w.ground(Vector2(w.terrain.road_center(-5400)+4,-5400))
    w.block(district,cross+Vector3.UP*2,Vector3(0.18,4,0.18),Color.DARK_GRAY)
    light.position = cross+Vector3.UP*4
    light.mesh = SphereMesh.new()
    light.material_override = StandardMaterial3D.new()
    light.visibility_range_end = 180
    district.add_child(light)
    var sign := Label3D.new()
    sign.text = "Улаанбаатар   50"
    sign.position = cross+Vector3.UP*5
    sign.pixel_size = 0.02
    sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    sign.visibility_range_end = 150
    district.add_child(sign)
    for i in range(5):
        var animal := Node3D.new()
        add_child(animal)
        critters.append(animal)
        var color: Color = [Color.CHOCOLATE,Color.SIENNA,Color.TAN,Color.DARK_GRAY,Color.SADDLE_BROWN][i]
        w.block(animal,Vector3.UP*0.56,Vector3(0.46,0.5,1.0),color)
        w.block(animal,Vector3(0,0.9,-0.43),Vector3.ONE*0.37,color)
        if i<3:
            for z in [-0.32,0.32]: w.block(animal,Vector3(0,0.25,z),Vector3(0.27,0.5,0.12),color)
            animal.scale = Vector3.ONE*[0.78,0.42,1.45][i]
        else: w.block(animal,Vector3.UP*0.6,Vector3(2.3,0.08,0.43),color)
    add_child(grove)
    grove.position = w.ground(w.career.SITES.Forest)
    for i in range(6):
        w.block(grove,Vector3(i*2,1.5,0),Vector3(0.22,3,0.22),Color.SADDLE_BROWN)
        w.block(grove,Vector3(i*2,3.3,0),Vector3(1.8,2.6,1.8),Color.DARK_GREEN)
    add_child(field)
    field.position = w.ground(w.career.SITES.Plot+Vector2(15,9))
    for i in range(8):
        w.block(field,Vector3(i,0,0),Vector3(0.8,0.5,9),Color.GOLD)
    add_child(farm)
    w.vehicle.add_child(implements)
    for i in range(8):
        w.block(implements,Vector3(i*0.55-1.9,0.14,2.65),Vector3(0.22,0.25,1.0),Color.GOLD)
    w.block(implements,Vector3(0,0.2,2.3),Vector3(4.4,0.24,0.25),Color.DARK_GREEN)
    w.rider.body.add_child(face)
    for side in [-1,1]:
        w.block(face,Vector3(side*0.08,1.57,-0.19),Vector3(0.045,0.05,0.025),Color.BLACK)
        var arm := Node3D.new()
        w.rider.body.add_child(arm)
        arm.position = Vector3(side*0.35,1.32,0)
        w.block(arm,Vector3.DOWN*0.29,Vector3(0.14,0.6,0.18),Color.STEEL_BLUE)
        arms.append(arm)
    var rim: Node3D = w.vehicle.get_node("Visual")
    for i in range(9):
        w.block(rim,Vector3(i*0.074-0.3,0.49,2.215),Vector3(0.031,0.28,0.03),Color.SILVER)
    for side in [-1,1]:
        w.block(rim,Vector3(side*1.05,0.02,0),Vector3(0.24,0.1,2.2),Color.DIM_GRAY)
        w.block(rim,Vector3(side*0.67,1.86,0),Vector3(0.07,0.09,3.8),Color.DIM_GRAY)
    var water := Shader.new()
    water.code = """shader_type spatial;
    void fragment(){
        float wave = sin(UV.y*90.0-TIME*3.0+sin(UV.x*19.0))+0.35*cos(UV.x*43.0+TIME*1.6);
        ALBEDO=vec3(0.1,0.34,0.45)+vec3(0.11)*smoothstep(0.65,1.0,wave);
        ROUGHNESS=0.3;
    }"""
    var mat := ShaderMaterial.new()
    mat.shader = water
    var lake:=MeshInstance3D.new()
    var disc:=CylinderMesh.new()
    disc.height=0.075
    disc.top_radius=30
    disc.bottom_radius=30
    disc.radial_segments=48
    lake.mesh=disc
    lake.material_override=mat
    lake.position=Vector3(-120,-2.706,220)
    add_child(lake)

func rebuild() -> void:
    for child in farm.get_children(): child.queue_free()
    for row in w.progress.structures:
        var p: Vector3 = w.ground(row[1])
        match row[0]:
            "Well": w.block(farm,p+Vector3.UP*0.5,Vector3(2,1,2),Color.STEEL_BLUE)
            "Grid": w.block(farm,p+Vector3.UP*3,Vector3(0.4,6,0.4),Color.DARK_GRAY)
            "Farm":
                w.block(farm,p+Vector3.UP*1.8,Vector3(4,3.6,4),Color.FIREBRICK)
                w.block(farm,p+Vector3.UP*3.7,Vector3(4.5,0.4,4.5),Color.DIM_GRAY)
            "Wall": w.block(farm,p+Vector3.UP*1.5,Vector3(4,3,0.3),Color.WHEAT)
            "Table": w.block(farm,p+Vector3.UP*0.7,Vector3(2,0.3,1.1),Color.BROWN)

func update(dt: float) -> void:
    var t: float = w.life.clock
    var d: Dictionary = w.progress.d
    arms[0].rotation.x = -w.rider.legs[0].rotation.x
    arms[1].rotation.x = -w.rider.legs[1].rotation.x
    cloud += dt
    if cloud<0.12: return
    var elapsed := cloud
    cloud = 0
    var low: bool = Settings.values.performance_mode or Settings.values.quality==0
    var raining:bool = w.life.weather()==1
    wetness = move_toward(wetness,1.0 if raining else 0.0,elapsed*(0.25 if raining else 0.035))
    w.terrain.material.set_shader_parameter("rain",0.0 if low and (not w.terrain.trip_road or Settings.values.performance_mode) else wetness)
    w.vehicle.road_snow = clampf(d.snow,0,1)
    var frost:float=clampf(-w.household.temperature(w.household.day())/8.0,0,1)
    var ice_target:float=frost*maxf(wetness,w.vehicle.road_snow*0.78)
    w.vehicle.road_ice=move_toward(w.vehicle.road_ice,ice_target,elapsed*(0.09 if frost>0 else 0.17))
    w.terrain.material.set_shader_parameter("ice",w.vehicle.road_ice)
    var hole:Vector2=w.vehicle.ice_hole
    w.terrain.material.set_shader_parameter("ice_hole",hole if hole.is_finite() else Vector2(30000,30000))
    w.vehicle.road_wet = wetness
    w.terrain.material.set_shader_parameter("snow",d.snow)
    face.scale.x = 0.8+d.face*0.2
    w.clothing.Hair.scale.y = 0.95+d.hair*0.05
    w.clothing.Hair.visible = d.hair>0 or w.household.s.female
    grove.rotation.z = sin(t*1.8)*0.05
    var red := fmod(t,20)<8
    light.material_override.albedo_color = Color.RED if red else Color.GREEN
    if red and absf(w.vehicle.position.z+5400)<4 and absf(w.vehicle.position.x-light.position.x)<9 and w.actor_speed()>3 and not w.rider.walking and last_fine!=w.household.day():
        last_fine = w.household.day()
        w.life.cash = maxi(0,w.life.cash-500)
        w.tell("Улаан гэрэл • -₮500")
    field.visible = d.field>0
    field.scale.y = 0.1 if d.field==1 else clampf((t-d.planted)/60,0.15,2.0)
    implements.visible = d.machine!=0
    implements.scale.x = 0.6 if d.machine==1 else 1.0
    w.vehicle.get_node("Visual/LowerBody").material_override.metallic = 0.05 if low else 0.55
    w.vehicle.get_node("Visual/Bumper").position.z = -2.19+w.vehicle.transmission.damage*0.002
    for i in critters.size():
        var animal := critters[i]
        var path := Vector2(-455+cos(t*0.19+i)*19,20+sin(t*0.14+i)*25)
        var goal: Vector3 = w.ground(path)
        var away: Vector3 = animal.position-w.actor().position
        if i>2:
            goal.y += 12+sin(t+i)*2
            animal.rotation.z = sin(t*2+i)*0.3
        elif away.length()<9:
            var p := animal.position + away.normalized()*15
            goal = w.ground(Vector2(p.x,p.z))
        if animal.position==Vector3.ZERO: animal.position = goal
        animal.rotation.y = atan2(animal.position.x-goal.x,animal.position.z-goal.z)
        animal.position = animal.position.move_toward(goal,elapsed*(6 if away.length()<9 else 3))
