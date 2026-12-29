extends Node3D

var models := {}
var car
var world
var active := -1
var contact: MeshInstance3D
const GLASS := Color("#173346")
const DARK := Color("#26343d")
const CHROME := Color("#a4b6c0")

func setup(scene) -> void:
    world = scene
    car = scene.vehicle
    car.add_child(self)
    car.get_node("Visual").cabin_changed.connect(sync_exterior)
    contact=MeshInstance3D.new()
    var ground:=PlaneMesh.new()
    ground.size=Vector2(3.1,6.0)
    contact.mesh=ground
    contact.material_override=ShaderMaterial.new()
    contact.material_override.shader=preload("res://scripts/vehicles/lc80_shadow.gdshader")
    contact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(contact)
    build_rims()
    update()

func build_model(model:int) -> void:
    if model in [0,1,2,3,4,6] and not models.has(model):
        var body:Node3D
        match model:
            1: body=preload("res://scripts/vehicles/expedition.gd").new()
            3,4: body=preload("res://scripts/vehicles/pearl.gd").new()
            _: body=preload("res://scripts/vehicles/coach.gd").new()
        models[model] = body
        body.hide()
        add_child(body)
        if model in [0,2,6]: body.assemble(car,model,world)
        elif model in [3,4]: body.build(car,model==3)
        elif model==1: body.build(car,world)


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
    contact.visible=false
    if model not in [1,5]:
        var height:=0.0
        var grounded:=0
        for wheel in [car.front_left,car.front_right,car.rear_left,car.rear_right]:
            if wheel.is_in_contact():
                height+=to_local(wheel.get_contact_point()).y
                grounded+=1
        if grounded==4:
            contact.position.y=height*0.25+0.024
            contact.visible=true
    for lamp in running_lights: lamp.visible=car.headlights
    update_trim(model)
    car.get_node("Visual").visible = not models.has(model) and model!=5

var last_paint := -1
var last_dirt := -1
var last_snow := -1
var last_tyres := -1
var rubber:=StandardMaterial3D.new()
var details := Node3D.new()
var stop_lights: Array[Node3D] = []
var mud_marks: Array[Node3D] = []
const COLORS := [0x655f41ff,0xc1a689ff,0x19443eff,0xededecff,0xe3e5e6ff,0xaa2831ff,0x103373ff]

func configure_trim(idx:int) -> void:
    if not details.get_parent(): add_child(details)
    for item in details.get_children(): item.free()
    details.visible=idx in [3,4,5]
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
        car.signal_lamps[i].scale=Vector3.ONE*0.001 if idx in [0,1,2,6] else Vector3.ONE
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
const COLOR_BLUE := Color("#ededec")

func update_trim(idx:int) -> void:
    if idx==1 and models[idx].grade!=world.household.s.lc_grade:
        models[idx].set_grade(world.household.s.lc_grade)
        last_paint=-1
    if idx in [3,4]:
        models[idx].set_crush(car.transmission.damage)
        models[idx].sync_panels(world.garage.panels)
    for light in stop_lights: light.visible=car.brake>0.5
    var coat:float=world.career.data.coat_snow
    var snow:=roundi(coat*100)
    var mud:float=world.career.data.tyre_mud
    var tyres:=roundi(mud*100)
    if last_tyres!=tyres or last_paint<0:
        last_tyres=tyres
        rubber.albedo_color=Color("#242427").lerp(Color("#835537"),mud*.93)
        if idx==1:
            models[idx].tires.set_shader_parameter("dirt",mud)
        elif idx in [3,4]:
            for rim in models[idx].rims:
                var wheel:MeshInstance3D=rim.get_child(0)
                for slot in wheel.mesh.get_surface_count():
                    if wheel.mesh.surface_get_material(slot).albedo_color.is_equal_approx(models[idx].RUBBER):
                        wheel.set_surface_override_material(slot,rubber)
        else:
            for hub in [car.front_left,car.front_right,car.rear_left,car.rear_right]:
                hub.get_node("Mesh").material_override=rubber
            for rim in steel_rims:
                rim.material_override.albedo_color=Color.WHITE.lerp(Color("#946440"),mud*.82)
    if snow==last_snow and last_paint==world.household.s.paint and last_dirt==int(world.career.data.dirt): return
    last_snow=snow
    last_paint=world.household.s.paint
    last_dirt=int(world.career.data.dirt)
    for i in mud_marks.size(): mud_marks[i].visible=world.career.data.dirt>(i%8)*12
    if idx==5: return
    var shade:Color=Color.hex(COLORS[idx])
    if idx==1: shade=models[idx].factory_color()
    if world.household.s.paint: shade=world.household.FINISHES[world.household.s.paint-1]
    if idx in [0,1,2,6]:
        models[idx].shader.set_shader_parameter("snow",coat)
        models[idx].shader.set_shader_parameter("paint",shade)
        models[idx].shader.set_shader_parameter("dirt",world.career.data.dirt*0.01)
        return
    if models.has(idx):
        var film:ShaderMaterial=models[idx].film
        film.set_shader_parameter("snow",coat)
        film.set_shader_parameter("dirt",world.career.data.dirt*0.01)
        for mesh in models[idx].get_children():
            if not mesh is MeshInstance3D: continue
            for slot in mesh.mesh.get_surface_count():
                var mat=mesh.mesh.surface_get_material(slot)
                if mat and mat.albedo_color in [Color.hex(COLORS[idx]),Color.WHITE,COLOR_BLUE]:
                    if not mesh.get_surface_override_material(slot): mesh.set_surface_override_material(slot,mat.duplicate())
                    var finish=mesh.get_surface_override_material(slot)
                    finish.albedo_color=shade.lerp(Color.SADDLE_BROWN,world.career.data.dirt*0.006)
                    finish.next_pass=film if snow>0 or last_dirt>0 else null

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
