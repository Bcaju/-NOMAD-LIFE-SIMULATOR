extends SubViewportContainer

var scene := SubViewport.new()
var pivot := Node3D.new()
var camera := Camera3D.new()
var vehicle := Node3D.new()
var driver := Node3D.new()
var clothing := {}
var builder = preload("res://scripts/steppe/pasture.gd").new()
var stage:MeshInstance3D
var inspecting := false
var drag := false
var angle := -0.83
var idle := 0.0

func _ready() -> void:
    stretch = true
    stretch_shrink = 2 if Settings.values.performance_mode else 1
    scene.own_world_3d = true
    scene.transparent_bg = true
    add_child(scene)
    scene.add_child(pivot)
    scene.add_child(camera)
    camera.position = Vector3(0,2.35,7.7)
    camera.look_at(Vector3(0,1.04,0))
    camera.fov = 34
    camera.current = true
    var env := Environment.new()
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("#d4e3ff")
    env.ambient_light_energy = 0.82
    camera.environment = env
    for side in [-1,1]:
        var light := DirectionalLight3D.new()
        scene.add_child(light)
        light.rotation_degrees = Vector3(-42,45 if side<0 else -135,0)
        light.light_color = Color("#fff0df") if side<0 else Color("#91b7ff")
        light.light_energy = 1.45
    var forms = preload("res://scripts/steppe/forms.gd").new()
    for row in 3:
        var diameter := 5.56-row*0.09
        forms.part("tube",Vector3(0,-0.125+row*0.05,0),Vector3(diameter,0.05,diameter),[Color("#101729"),Color("#439bff"),Color("#34435a")][row])
    stage = forms.finish(pivot,"stage")
    pivot.add_child(driver)
    var legs := []
    var arms := []
    for side in [-1,1]:
        legs.append(builder.pivot(driver,Vector3(0.115*side,0.71,0)))
        arms.append(builder.pivot(driver,Vector3.ZERO))
    for key in ["Hair","Hat","Deel"]:
        clothing[key] = builder.pivot(driver,Vector3.ZERO)
    builder.w = {"rider":{"body":driver,"legs":legs},"region":{"face":driver,"arms":arms},"clothing":clothing}
    builder.person()
    show_vehicle(1)

func block(parent:Node3D, pos:Vector3, dimensions:Vector3, tint:Color) -> void:
    var item := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    mesh.material = StandardMaterial3D.new()
    mesh.material.albedo_color = tint
    item.mesh = mesh
    item.position = pos
    parent.add_child(item)

var interior:Node3D
var preview_grade:=0

func preview_interior(choice:int) -> void:
    if interior==null:
        var cabin=preload("res://scripts/vehicles/fleet_cabin.gd").new()
        cabin.process_mode=Node.PROCESS_MODE_DISABLED
        cabin.model=1
        cabin.overlay.free()
        scene.add_child(cabin)
        interior=cabin
    interior.style=choice
    interior.assemble()
    pivot.hide()
    camera.position=Vector3(.115,.018,.055)
    camera.look_at(Vector3(.17,-.29,-.85))
    camera.fov=66
    scene.render_target_update_mode=SubViewport.UPDATE_ONCE

func close_interior() -> void:
    if interior==null: return
    interior.free()
    interior=null
    pivot.show()
    camera.position=Vector3(0,2.35,7.7)
    camera.look_at(Vector3(0,1.04,0))


func show_vehicle(index:int,grade:=0) -> void:
    vehicle.free()
    vehicle = Node3D.new()
    pivot.add_child(vehicle)
    var radius := 0.365 if index in [3,4] else 0.42
    vehicle.position.y = radius
    for key in ["FrontLeft","RearLeft","FrontRight","RearRight"]:
        var axle := Node3D.new()
        axle.name = key
        vehicle.add_child(axle)
        var width := 0.82 if index in [3,4] else 0.94
        axle.position = Vector3(width if key.ends_with("Left") else -width,0,1.35 if key.begins_with("Front") else -1.35)
        if index in [0,2,6]:
            for hub in [false,true]:
                var wheel := MeshInstance3D.new()
                var drum := CylinderMesh.new()
                drum.top_radius = radius*(0.6 if hub else 1.0)
                drum.bottom_radius = drum.top_radius
                drum.height = 0.29 if hub else 0.26
                drum.material = StandardMaterial3D.new()
                drum.material.albedo_color = Color.SILVER if hub else Color("#151921")
                wheel.mesh = drum
                wheel.rotation.z = PI/2
                axle.add_child(wheel)
    var bodies = preload("res://scripts/vehicles/bodies.gd").new()
    bodies.car = vehicle
    bodies.world = self
    vehicle.add_child(bodies)
    bodies.add_child(bodies.details)
    bodies.build_model(index)
    bodies.models[index].process_mode = Node.PROCESS_MODE_DISABLED
    if index==1:
        var lc=bodies.models[index]
        lc.set_grade(grade)
        preview_grade=lc.grade
        lc.shader.set_shader_parameter("paint",lc.factory_color())
    elif index in [0,2,6]:
        bodies.models[index].shader.set_shader_parameter("paint",Color.hex(bodies.COLORS[index]))
    bodies.models[index].show()
    var shadow := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(2.95,5.36)
    shadow.mesh = plane
    shadow.material_override = ShaderMaterial.new()
    shadow.material_override.shader = preload("res://scripts/vehicles/lc80_shadow.gdshader")
    shadow.position.y = 0.008-radius
    vehicle.add_child(shadow)
    camera.current = true
    angle = -0.83
    set_driver(false)

func set_driver(value:bool) -> void:
    close_interior()
    inspecting = value
    vehicle.visible = not value
    driver.position = Vector3.ZERO if value else Vector3(1.64,0,0.75)
    driver.rotation.y = PI
    stage.visible = not value
    camera.fov = 19 if value else 37
    angle = 0.14 if value else -0.83

func _gui_input(event:InputEvent) -> void:
    if event is InputEventMouseButton: drag = event.pressed
    if event is InputEventScreenTouch: drag = event.pressed
    if (event is InputEventMouseMotion and drag) or event is InputEventScreenDrag:
        angle += event.relative.x*TAU/maxf(size.x,1)
        idle = 4

func _process(delta:float) -> void:
    if interior!=null: return
    idle = maxf(0,idle-delta)
    var animate:bool = not drag and idle==0 and not inspecting and not Settings.values.performance_mode
    if animate: angle += delta*0.07
    var redraw:bool = animate or drag or not is_equal_approx(pivot.rotation.y,angle)
    if redraw or scene.render_target_update_mode==SubViewport.UPDATE_WHEN_VISIBLE:
        scene.render_target_update_mode = SubViewport.UPDATE_ONCE
    pivot.rotation.y = angle

func _exit_tree() -> void:
    builder.free()
