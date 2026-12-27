extends Node3D

var models := {}
var car
var world
var active := -1
const GLASS := Color("#173346")
const DARK := Color("#26343d")
const CHROME := Color("#a4b6c0")

func setup(scene) -> void:
    world = scene
    car = scene.vehicle
    car.add_child(self)
    car.get_node("Visual").cabin_changed.connect(sync_exterior)
    build_rims()
    update()

func build_model(model:int) -> void:
    if model in [1,2,3,4,6] and not models.has(model):
        var body:Node3D
        match model:
            1: body=preload("res://scripts/vehicles/expedition.gd").new()
            3,4: body=preload("res://scripts/vehicles/pearl.gd").new()
            _: body=Node3D.new()
        models[model] = body
        body.hide()
        add_child(body)
        if model==6: truck(body)
        elif model in [3,4]: body.build(car,model==3)
        elif model==1: body.build(car,world)
        elif model==2: cruiser(body,true)

func part(body: Node3D,p: Vector3,size_: Vector3,tint: Color,angle:=0.0) -> void:
    world.block(body,p,size_,tint)
    var mesh: MeshInstance3D = body.get_child(-1)
    mesh.rotation_degrees.x = angle
    if tint==Color.WHITE or tint==CHROME:
        mesh.mesh.material.metallic=0.32
        mesh.mesh.material.roughness=0.25
    if tint==GLASS:
        mesh.mesh.material.metallic = 0.45
        mesh.mesh.material.roughness = 0.18

func body_panel(parent:Node3D,source:Mesh,at:Vector3,paint:Color) -> void:
    var panel:=MeshInstance3D.new()
    panel.mesh=source.duplicate()
    var mat:=StandardMaterial3D.new()
    mat.albedo_color=paint
    mat.metallic=0.35
    mat.roughness=0.23
    panel.mesh.surface_set_material(0,mat)
    panel.position=at
    parent.add_child(panel)

func truck(b: Node3D) -> void:
    part(b,Vector3(0,0.16,0),Vector3(1.67,0.36,4.84),DARK)
    body_panel(b,preload("res://assets/cabin/porter.obj"),Vector3(0,0.63,1.55),Color.WHITE)
    part(b,Vector3(0,1.47,1.48),Vector3(1.8,0.91,1.44),GLASS)
    part(b,Vector3(0,1.5,2.225),Vector3(1.77,0.87,0.055),GLASS,-12)
    part(b,Vector3(0,0.22,2.42),Vector3(1.94,0.19,0.16),CHROME)
    for row in 4:
        part(b,Vector3(0,0.46+row*0.073,2.44),Vector3(1.17,0.018,0.028),CHROME)
    for side in [-1,1]:
        part(b,Vector3(side*1.025,1.38,2.04),Vector3(0.22,0.045,0.05),DARK)
        part(b,Vector3(side*1.13,1.43,1.966),Vector3(0.16,0.27,0.015),CHROME)
        part(b,Vector3(side*0.96,0.12,1.05),Vector3(0.21,0.07,0.61),DARK)
        part(b,Vector3(side*0.82,0.13,-1.98),Vector3(0.32,0.53,0.05),DARK)
    body_panel(b,preload("res://assets/cabin/canopy.obj"),Vector3(0,1.96,1.48),Color.WHITE)
    b.get_child(-1).scale=Vector3(1.015,0.82,0.393)
    for side in [-1,1]:
        part(b,Vector3(side*0.971,0.654,0.897),Vector3(0.024,0.816,0.016),DARK)
        part(b,Vector3(side*0.949,1.098,1.54),Vector3(0.048,0.032,1.38),DARK)
        part(b,Vector3(side*0.89,1.38,1.957),Vector3(0.061,0.723,0.031),DARK)
        part(b,Vector3(side*0.76,0.94,-2.585),Vector3(0.21,0.106,0.042),DARK)
        part(b,Vector3(side*0.64,0.69,-2.595),Vector3(0.25,0.058,0.043),CHROME)
    part(b,Vector3(0,0.62,-0.94),Vector3(1.98,0.14,3.25),CHROME)
    part(b,Vector3(0,0.92,-2.51),Vector3(2,0.55,0.11),Color.WHITE)
    part(b,Vector3(0,0.58,2.39),Vector3(1.24,0.34,0.08),DARK)
    for side in [-1,1]:
        for j in 3:
            part(b,Vector3(side*0.787,0.51+j*0.083,2.434),Vector3(0.35,0.024,0.025),CHROME)
            part(b,Vector3(side*1.006,0.759+j*0.141,-0.94),Vector3(0.021,0.038,3.04),Color.WHITE)
        part(b,Vector3(side*0.971,0.938,1.1),Vector3(0.047,0.055,0.204),DARK)
        part(b,Vector3(side*0.465,1.095,2.23),Vector3(0.62,0.026,0.048),DARK)
        part(b,Vector3(side*0.921,0.765,2.431),Vector3(0.064,0.213,0.039),Color.ORANGE)
        part(b,Vector3(side*0.95,0.92,-0.94),Vector3(0.1,0.55,3.2),Color.WHITE)
        for z in [-2.38,-0.93,0.53]:
            part(b,Vector3(side,0.91,z),Vector3(0.03,0.6,0.09),CHROME)
        for z in [0.78,2.21]:
            part(b,Vector3(side*0.9,1.46,z),Vector3(0.11,1,0.1),Color.WHITE)
        part(b,Vector3(side*1.13,1.43,2.04),Vector3(0.19,0.31,0.14),DARK)
        part(b,Vector3(side*0.79,0.75,2.39),Vector3(0.32,0.22,0.06),Color.LIGHT_YELLOW)
        part(b,Vector3(side*0.7,0.39,-2.5),Vector3(0.41,0.18,0.06),Color.CRIMSON)

func sync_exterior(in_cabin:bool) -> void:
    visible=not in_cabin
    for rim in steel_rims: rim.visible=visible and active in [0,2,6]

func update() -> void:
    var model: int = world.career.data.model
    if active!=model:
        build_model(model)
        for key in models: models[key].visible = key==model
        active = model
        configure_trim(model)
    sync_exterior(car.get_node("Camera").current and car.get_node("Visual").cockpit)
    for lamp in running_lights: lamp.visible=car.headlights
    update_trim(model)
    car.get_node("Visual").visible = not models.has(model) and model!=5

var last_paint := -1
var last_dirt := -1
var last_snow := -1
var details := Node3D.new()
var stop_lights: Array[Node3D] = []
var mud_marks: Array[Node3D] = []
const COLORS := [0x596344ff,0xd2bf9fff,0xc4ccd0ff,0x5997b4ff,0xe3e5e6ff,0xaa2831ff,0xf1f3f5ff]

func cruiser(b:Node3D,luxury:bool) -> void:
    var tint := Color.hex(COLORS[2 if luxury else 1])
    var z := 2.36 if luxury else 2.27
    var roof := 1.54 if luxury else 1.48
    body_panel(b,preload("res://assets/cabin/wagon.obj"),Vector3(0,0.32,0),tint)
    part(b,Vector3(0,0.785,1.55),Vector3(1.94,0.15,1.4),tint,4)
    part(b,Vector3(0,1.09,-0.61),Vector3(1.87,0.79,3.19),GLASS)
    part(b,Vector3(0,1.14,0.995),Vector3(1.86,0.81,0.16),GLASS,30 if luxury else 21)
    body_panel(b,preload("res://assets/cabin/canopy.obj"),Vector3(0,roof,-0.715),tint)
    b.get_child(-1).scale=Vector3(1.01,0.75,0.76)
    for side in [-1,1]:
        for seam in [-1.135,-0.22,0.873]:
            part(b,Vector3(side*1.012,0.489,seam),Vector3(0.01,0.556,0.011),DARK)
        for handle in [-0.96,-0.072]:
            part(b,Vector3(side*1.02,0.648,handle),Vector3(0.03,0.065,0.207),DARK)
            part(b,Vector3(side*1.036,0.66,handle),Vector3(0.024,0.028,0.182),CHROME)
        part(b,Vector3(side*0.90,0.541,z+0.09),Vector3(0.091,0.176,0.025),Color.ORANGE)
        part(b,Vector3(side*0.696,0.098,z+0.114),Vector3(0.239,0.083,0.012),Color.ALICE_BLUE)
    for s in [-1,1]:
        for pillar in [-2.15,-1.13,-0.22,0.89]:
            part(b,Vector3(s*0.943,1.124,pillar),Vector3(0.068,0.77,0.115),tint if pillar< -2 or pillar>0 else DARK)
        part(b,Vector3(s*0.923,1.13,1.053),Vector3(0.095,0.813,0.1),tint,26)
        part(b,Vector3(s*0.765,roof+0.11,-0.67),Vector3(0.064,0.07,2.69),DARK)
        part(b,Vector3(s*1.06,0.953,0.846),Vector3(0.236,0.19,0.156),tint)
        part(b,Vector3(s*1.031,-0.136,0),Vector3(0.155,0.076,1.88),CHROME)
        part(b,Vector3(s*1.011,0.23,0),Vector3(0.035,0.104,4.4),CHROME if luxury else DARK)
        part(b,Vector3(s*0.747,0.535,z+0.036),Vector3(0.458,0.208,0.094),Color.ALICE_BLUE)
        part(b,Vector3(s*0.854,0.512,-z-0.015),Vector3(0.231,0.442,0.081),Color.MAROON)
    for end in [-1,1]:
        part(b,Vector3(0,0.102,end*(z+0.024)),Vector3(2.056,0.22,0.174),CHROME if luxury else DARK)
    for s in [-1,1]:
        for axle in [-1.35,1.35]:
            for i in 9:
                var a := i*PI/8
                part(b,Vector3(s*1.046,-0.15+0.47*sin(a),axle+0.47*cos(a)),Vector3(0.12,0.194,0.083),tint if luxury else DARK,-a*180/PI)
    part(b,Vector3(0,0.524,z+0.034),Vector3(1.017,0.393,0.077),DARK)
    for i in (5 if luxury else 3):
        part(b,Vector3(0,0.391+i*(0.067 if luxury else 0.123),z+0.08),Vector3(0.982,0.024,0.025),CHROME)
    if not luxury:
        var spare := MeshInstance3D.new()
        spare.mesh=car.get_node("RearLeft/Mesh").mesh
        spare.rotation.x=PI/2
        spare.position=Vector3(0.34,0.7,-2.4)
        b.add_child(spare)

func configure_trim(idx:int) -> void:
    if not details.get_parent(): add_child(details)
    for item in details.get_children(): item.free()
    details.visible=idx!=1
    last_paint=-1
    running_lights.clear()
    stop_lights.clear()
    mud_marks.clear()
    var front:float=[2.23,2.39,2.48,2.34,2.34,1.13,2.46][idx]
    var rear:float=[2.24,2.36,2.45,2.31,2.34,1.18,2.59][idx]
    var h:float=[0.49,0.54,0.54,0.18,0.18,0.96,0.75][idx]
    for i in car.lamps.size():
        car.lamps[i].position=Vector3((-1 if i==0 else 1)*(0.09 if idx==5 else 0.69),h,front)
    for i in car.signal_lamps.size():
        car.signal_lamps[i].position=Vector3((-1 if i%2==0 else 1)*(0.19 if idx==5 else 0.825),h,front if i>=2 else -rear)
        car.signal_lamps[i].scale=Vector3.ONE*0.001 if idx==1 else Vector3.ONE
    for s in [-1,1]:
        part(details,Vector3(s*(0.1 if idx==5 else 0.736),[0.45,0.5,0.5,0.16,0.16,0.85,0.39][idx],-rear),Vector3(0.148,0.099,0.048),Color.RED)
        var lamp:MeshInstance3D=details.get_child(-1)
        lamp.mesh.material.emission_enabled=true
        lamp.mesh.material.emission=Color.RED
        lamp.mesh.material.emission_energy_multiplier=2.4
        stop_lights.append(lamp)
        if idx==1: lamp.position=Vector3(s*0.836,0.55,-2.268)
        if idx in [0,3,4,6]:
            var lens:=MeshInstance3D.new()
            var glass:=SphereMesh.new()
            glass.radial_segments=12
            glass.rings=4
            lens.mesh=glass
            lens.scale=Vector3(0.198,0.198,0.052) if idx==0 else Vector3(0.238,0.094,0.027)
            lens.position=Vector3(s*(0.79 if idx==6 else 0.7),h,front)
            var m:=StandardMaterial3D.new()
            m.albedo_color=Color("#fbe7bc")
            m.emission_enabled=true
            m.emission=Color("#ffdaa1")
            m.emission_energy_multiplier=1.3
            lens.material_override=m
            details.add_child(lens)
            running_lights.append(lens)
        if idx==5: continue
        for i in 8:
            part(details,Vector3(s*1.025,0.016+(i*7%5)*0.026,-0.81+i*0.222),Vector3(0.023,0.05+i%3*0.035,0.19),Color("#64452c"))
            mud_marks.append(details.get_child(-1))
        if idx==6:
            for i in 3: part(details,Vector3(s*0.956,0.75+i*0.116,-0.93),Vector3(0.065,0.027,3.01),DARK)
            part(details,Vector3(s*0.918,1.512,1.39),Vector3(0.068,0.904,0.085),Color.WHITE)
        if idx==0:
            part(details,Vector3(s*1.08,1.27,1.77),Vector3(0.148,0.263,0.074),DARK)
            part(details,Vector3(s*0.89,1.865,0),Vector3(0.057,0.092,3.56),DARK)
    if idx==6:
        for z in [-1.35,1.35]:
            part(details,Vector3(0,-0.144,z),Vector3(1.91,0.166,0.18),DARK)
            for side in [-1,1]:
                part(details,Vector3(side*0.727,-0.033,z),Vector3(0.205,0.251,0.54),DARK)
                part(details,Vector3(side*0.96,0.276,z),Vector3(0.264,0.112,1.05),DARK)
                part(details,Vector3(side*0.98,-0.054,z-0.475),Vector3(0.225,0.63,0.085),DARK)
        for i in 4: part(details,Vector3(0,0.39+i*0.088,2.443),Vector3(1.15,0.025,0.033),CHROME)
        part(details,Vector3(0,0.21,2.409),Vector3(1.96,0.187,0.16),DARK)
    if idx==0:
        for i in 7: part(details,Vector3((i-3)*0.093,0.45,2.191),Vector3(0.033,0.296,0.028),CHROME)

const COLOR_BLUE := Color("#5997b4")

func update_trim(idx:int) -> void:
    for light in stop_lights: light.visible=car.brake>0.5
    var snow:=roundi(car.road_snow*50)
    if snow==last_snow and last_paint==world.household.s.paint and last_dirt==int(world.career.data.dirt): return
    last_snow=snow
    last_paint=world.household.s.paint
    last_dirt=int(world.career.data.dirt)
    for i in mud_marks.size(): mud_marks[i].visible=world.career.data.dirt>(i%8)*12
    if idx==5: return
    var shade:Color=Color.hex(COLORS[idx])
    if world.household.s.paint: shade=world.household.FINISHES[world.household.s.paint-1]
    if idx==1:
        models[1].shader.set_shader_parameter("snow",car.road_snow)
        models[1].shader.set_shader_parameter("paint",shade)
        models[1].shader.set_shader_parameter("dirt",world.career.data.dirt*0.01)
        return
    if models.has(idx):
        for mesh in models[idx].get_children():
            if not mesh is MeshInstance3D: continue
            for slot in mesh.mesh.get_surface_count():
                var mat=mesh.mesh.surface_get_material(slot)
                if mat and mat.albedo_color in [Color.hex(COLORS[idx]),Color.WHITE,COLOR_BLUE]:
                    if not mesh.get_surface_override_material(slot): mesh.set_surface_override_material(slot,mat.duplicate())
                    var finish=mesh.get_surface_override_material(slot)
                    finish.albedo_color=shade.lerp(Color.SADDLE_BROWN,world.career.data.dirt*0.006)
                    if not finish.next_pass:
                        var film:=ShaderMaterial.new()
                        film.shader=preload("res://scripts/vehicles/road_film.gdshader")
                        finish.next_pass=film
                    finish.next_pass.set_shader_parameter("snow",car.road_snow)
                    finish.next_pass.set_shader_parameter("dirt",world.career.data.dirt*0.01)
                    finish.next_pass.set_shader_parameter("panel",mesh.transform)

# Shared steel rims ride the existing physics hubs, including independent suspension.
var steel_rims:Array[MeshInstance3D]=[]
var running_lights:Array[MeshInstance3D]=[]
func build_rims() -> void:
    var f=preload("res://scripts/steppe/forms.gd").new()
    for side in [-1,1]:
        f.part("tube",Vector3(side*0.133,0,0),Vector3(0.488,0.02,0.488),CHROME,Vector3(0,0,PI/2))
        f.part("tube",Vector3(side*0.15,0,0),Vector3(0.194,0.055,0.194),DARK,Vector3(0,0,PI/2))
        for i in 8:
            var spoke:=Vector3(0,cos(i*PI/4),sin(i*PI/4))
            f.oval(spoke*0.179+Vector3.RIGHT*side*0.147,Vector3(0.02,0.062,0.062),DARK)
            f.oval(spoke*0.068+Vector3.RIGHT*side*0.18,Vector3.ONE*0.023,CHROME)
    for i in 32:
        var angle:=TAU*i/32
        f.part("box",Vector3(0,cos(angle),sin(angle))*0.378,Vector3(0.257,0.017,0.047),Color("#292a2d"),Vector3(angle,0.17*(-1 if i%2 else 1),0))
    for hub in [car.front_left,car.front_right,car.rear_left,car.rear_right]:
        steel_rims.append(f.finish(hub,"steel",45))
