extends Node3D
# Original procedural reference valley. Not a surveyed or geographic reconstruction.
const HALF_X := 340.0
const HALF_Z := 560.0
const NX := 192
const NZ := 256
const LAND_SHADER = preload("res://land.gdshader")
const WATER_SHADER = preload("res://water.gdshader")
var hills := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var camera: Camera3D
var height_offset := 8.0
var yaw := 0.16
var pitch := -0.12
var mouse_look := false
var terrain_mesh: ArrayMesh
var grass_count := 0

func _ready() -> void:
    hills.seed = 1908
    hills.frequency = 0.008
    hills.fractal_octaves = 4
    detail.seed = 631
    detail.frequency = 0.06
    detail.fractal_octaves = 2
    build_light()
    build_terrain()
    build_river()
    build_meadow()
    build_camera()
    print("REBORN ready: ", NX * NZ * 2, " terrain triangles; ", grass_count, " grass clumps")

func road_x(z: float) -> float:
    return 27.0 + 16.0*sin(z*0.012) + 6.0*sin(z*0.027)

func river_x(z: float) -> float:
    return -43.0 + 19.0*sin(z*0.009) + 7.0*sin(z*0.021)

func water_y(z: float) -> float:
    return 1.3 + z * 0.003

func height_at(x: float, z: float) -> float:
    var center := river_x(z)
    var dist := absf(x-center)
    var side := smoothstep(40.0, 265.0, absf(x+8.0))
    var ridge := 80.0 + 37.0*sin(z*0.006+1.4) + 31.0*hills.get_noise_2d(x,z)
    if x > 0.0:
        ridge += 26.0*sin(z*0.012+0.6)
    var foothill := 9.0*hills.get_noise_2d(x,z)
    var meadow := water_y(z)+4.1+foothill*0.45+detail.get_noise_2d(x,z)*0.75
    var ground := meadow + side*ridge
    var rd := absf(x-road_x(z))
    var road_level := water_y(z)+4.1+4.5*hills.get_noise_2d(road_x(z),z)
    ground = lerpf(road_level,ground,smoothstep(2.5,13.0,rd))
    return lerpf(water_y(z)-1.3,ground,smoothstep(4.0,12.0,dist))

func grain_texture() -> ImageTexture:
    var noise := FastNoiseLite.new()
    noise.seed = 333
    noise.frequency = 0.21
    noise.fractal_octaves = 3
    var image := Image.create(256,256,false,Image.FORMAT_RGB8)
    for z in range(256):
        for x in range(256):
            var value := clampf(0.5+noise.get_noise_2d(x,z)*0.65,0.0,1.0)
            image.set_pixel(x,z,Color(value,value,value))
    image.generate_mipmaps()
    return ImageTexture.create_from_image(image)

func build_terrain() -> void:
    var s := SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    for iz in range(NZ+1):
        var z := lerpf(-HALF_Z,HALF_Z,float(iz)/NZ)
        for ix in range(NX+1):
            var x := lerpf(-HALF_X,HALF_X,float(ix)/NX)
            s.add_vertex(Vector3(x,height_at(x,z),z))
    for iz in range(NZ):
        for ix in range(NX):
            var a := iz*(NX+1)+ix
            var b := a+1
            var c := a+NX+1
            var d := c+1
            s.add_index(a)
            s.add_index(b)
            s.add_index(c)
            s.add_index(b)
            s.add_index(d)
            s.add_index(c)
    s.generate_normals()
    terrain_mesh = s.commit()
    var node := MeshInstance3D.new()
    node.name = "ValleyTerrain"
    node.mesh = terrain_mesh
    var material := ShaderMaterial.new()
    material.shader = LAND_SHADER
    material.set_shader_parameter("grain",grain_texture())
    node.material_override = material
    add_child(node)

func build_river() -> void:
    var s := SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in range(257):
        var z := lerpf(-HALF_Z,HALF_Z,float(i)/256.0)
        var x := river_x(z)
        # The water extends beneath the bank; terrain occludes its edges.
        s.add_vertex(Vector3(x-8.0,water_y(z),z))
        s.add_vertex(Vector3(x+8.0,water_y(z),z))
    for i in range(256):
        var a := 2*i
        s.add_index(a)
        s.add_index(a+1)
        s.add_index(a+2)
        s.add_index(a+1)
        s.add_index(a+3)
        s.add_index(a+2)
    s.generate_normals()
    var material := ShaderMaterial.new()
    material.shader = WATER_SHADER
    var node := MeshInstance3D.new()
    node.name = "River"
    node.mesh = s.commit()
    node.material_override = material
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(node)

func build_meadow() -> void:
    var blade := SurfaceTool.new()
    blade.begin(Mesh.PRIMITIVE_TRIANGLES)
    for angle in [0.0,PI/2.0,PI/4.0]:
        var direction := Vector3(cos(angle),0,sin(angle))
        blade.add_vertex(-direction*0.085)
        blade.add_vertex(direction*0.085)
        blade.add_vertex(Vector3(0.05,0.48,0.02))
    blade.generate_normals()
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.46,0.50,0.22)
    material.vertex_color_use_as_albedo = true
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
    var mesh := blade.commit()
    mesh.surface_set_material(0,material)
    var rng := RandomNumberGenerator.new()
    rng.seed = 8341
    var transforms: Array[Transform3D] = []
    var colors: Array[Color] = []
    for i in range(5200):
        var z := rng.randf_range(-165.0,165.0)
        var x := road_x(z)+rng.randf_range(-51.0,51.0)
        if absf(x-road_x(z))<3.5 or absf(x-river_x(z))<12.0:
            continue
        var factor := rng.randf_range(0.5,1.3)
        var b := Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3(factor,factor,factor))
        transforms.append(Transform3D(b,Vector3(x,height_at(x,z)-0.03,z)))
        var tint := rng.randf_range(0.68,1.0)
        colors.append(Color(tint,tint,0.7+0.3*tint))
    var multi := MultiMesh.new()
    multi.transform_format = MultiMesh.TRANSFORM_3D
    multi.use_colors = true
    multi.mesh = mesh
    multi.instance_count = transforms.size()
    for i in range(transforms.size()):
        multi.set_instance_transform(i,transforms[i])
        multi.set_instance_color(i,colors[i])
    grass_count = transforms.size()
    var node := MultiMeshInstance3D.new()
    node.name = "MeadowGrass"
    node.multimesh = multi
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(node)

func build_light() -> void:
    var sky_material := ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color(0.20,0.42,0.68)
    sky_material.sky_horizon_color = Color(0.74,0.79,0.83)
    sky_material.ground_bottom_color = Color(0.24,0.28,0.20)
    sky_material.ground_horizon_color = Color(0.74,0.77,0.75)
    var sky := Sky.new()
    sky.sky_material = sky_material
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.75,0.83,0.96)
    environment.ambient_light_energy = 0.65
    environment.fog_enabled = true
    environment.fog_light_color = Color(0.67,0.73,0.79)
    environment.fog_density = 0.0013
    var world_environment := WorldEnvironment.new()
    world_environment.environment = environment
    add_child(world_environment)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-37,-48,0)
    sun.light_color = Color(1.0,0.91,0.77)
    sun.light_energy = 1.15
    sun.shadow_enabled = false
    add_child(sun)

func build_camera() -> void:
    camera = Camera3D.new()
    camera.name = "LandscapeCamera"
    camera.fov = 72.0
    camera.near = 0.15
    camera.far = 1500.0
    camera.position = Vector3(road_x(95.0)+5.0,0,95.0)
    camera.position.y = height_at(camera.position.x,camera.position.z)+height_offset
    camera.rotation = Vector3(pitch,yaw,0)
    add_child(camera)
    camera.make_current()
    var ui := CanvasLayer.new()
    add_child(ui)
    var label := Label.new()
    label.position = Vector2(12,12)
    label.text = "REBORN 0.1  |  Valley study\nWASD: move   Arrows / RMB: look   Space: view height"
    label.add_theme_color_override("font_shadow_color",Color(0,0,0,0.8))
    label.add_theme_constant_override("shadow_offset_x",2)
    label.add_theme_constant_override("shadow_offset_y",2)
    ui.add_child(label)

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
        mouse_look = event.pressed
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mouse_look else Input.MOUSE_MODE_VISIBLE
    elif event is InputEventMouseMotion and mouse_look:
        yaw -= event.relative.x*0.003
        pitch = clampf(pitch-event.relative.y*0.003,-0.9,0.7)
    elif event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_SPACE:
            height_offset = 1.75 if height_offset>3.0 else 8.0
        elif event.keycode == KEY_ESCAPE:
            mouse_look = false
            Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(delta: float) -> void:
    if not is_instance_valid(camera):
        return
    yaw += (float(Input.is_physical_key_pressed(KEY_LEFT))-float(Input.is_physical_key_pressed(KEY_RIGHT)))*delta
    pitch = clampf(pitch+(float(Input.is_physical_key_pressed(KEY_UP))-float(Input.is_physical_key_pressed(KEY_DOWN)))*delta,-0.9,0.7)
    camera.rotation = Vector3(pitch,yaw,0)
    var forward := Vector3(-sin(yaw),0,-cos(yaw))
    var right := Vector3(cos(yaw),0,-sin(yaw))
    var move := forward*(float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S)))
    move += right*(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)))
    camera.position += move.normalized()*delta*12.0
    camera.position.x = clampf(camera.position.x,-HALF_X+15.0,HALF_X-15.0)
    camera.position.z = clampf(camera.position.z,-HALF_Z+15.0,HALF_Z-15.0)
    camera.position.y = lerpf(camera.position.y,height_at(camera.position.x,camera.position.z)+height_offset,minf(delta*8.0,1.0))
