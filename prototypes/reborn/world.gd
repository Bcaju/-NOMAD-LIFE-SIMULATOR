extends Node3D
# Original procedural reference valley. Not a surveyed or geographic reconstruction.
const HALF_X := 340.0
const HALF_Z := 560.0
const NX := 192
const NZ := 256
const LAND_SHADER = preload("res://land.gdshader")
const WATER_SHADER = preload("res://water.gdshader")
const SKY_SHADER = preload("res://sky.gdshader")
var hills := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var camera: Camera3D
var height_offset := 5.5
var yaw := 0.36
var pitch := -0.065
var mouse_look := false
var terrain_mesh: ArrayMesh
var grass_count := 0
var rock_count := 0
var photo_ready := false
var dem_ready := false
var dem_values := PackedFloat32Array()
var dem_grid := 0
var dem_floor := 0.0
var terrain_material: ShaderMaterial
var backdrop_triangles := 0

func _ready() -> void:
    hills.seed = 1908
    hills.frequency = 0.008
    hills.fractal_octaves = 4
    detail.seed = 631
    detail.frequency = 0.06
    detail.fractal_octaves = 2
    load_source_data()
    build_light()
    build_terrain()
    build_backdrop()
    build_river()
    build_meadow()
    build_rocks()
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
    # Asymmetric ridgelines with broad spurs and smaller gullies.
    var bank_side := x+8.0+21.0*sin(z*0.007)
    var side := smoothstep(62.0,285.0,absf(bank_side))
    var ridge := 52.0+38.0*sin(z*0.0048+1.3)+20.0*sin(z*0.011+0.8)
    if bank_side > 0.0:
        ridge = 67.0+39.0*sin(z*0.0052-0.9)+23.0*sin(z*0.013+0.6)
    ridge += 39.0*hills.get_noise_2d(x*0.85,z*0.85)
    var spur := sin(z*0.023+x*0.012)*sin(z*0.009-x*0.013)*12.0
    var meadow := water_y(z)+3.8+3.4*hills.get_noise_2d(x,z)+detail.get_noise_2d(x,z)*0.5
    var ground := meadow + side*maxf(12.0,ridge+spur+detail.get_noise_2d(x,z)*6.0)
    var rd := absf(x-road_x(z))
    var road_level := water_y(z)+4.1+4.5*hills.get_noise_2d(road_x(z),z)
    ground = lerpf(road_level,ground,smoothstep(2.5,13.0,rd))
    return lerpf(water_y(z)-1.3,ground,smoothstep(4.0,12.0,dist))

func grain_texture() -> ImageTexture:
    var noise := FastNoiseLite.new()
    noise.seed = 333
    noise.frequency = 0.21
    noise.fractal_octaves = 3
    var rng := RandomNumberGenerator.new()
    rng.seed = 392
    var image := Image.create(512,512,false,Image.FORMAT_RGB8)
    for z in range(512):
        for x in range(512):
            var broad := clampf(0.5+noise.get_noise_2d(x,z)*0.65,0.0,1.0)
            var fine := rng.randf()
            var fleck := clampf(0.5+noise.get_noise_2d(x*2.7,z*2.7)*0.8,0.0,1.0)
            image.set_pixel(x,z,Color(broad,fine,fleck))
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
    terrain_material = ShaderMaterial.new()
    terrain_material.shader = LAND_SHADER
    terrain_material.set_shader_parameter("grain",grain_texture())
    terrain_material.set_shader_parameter("has_photos",photo_ready)
    for role in ["grass","road","rock"]:
        var texture := photo_texture(role)
        if texture != null:
            terrain_material.set_shader_parameter(role+"_photo",texture)
    node.material_override = terrain_material
    add_child(node)

func photo_texture(role: String) -> ImageTexture:
    var path := ProjectSettings.globalize_path("res://generated/"+role+".jpg")
    if not FileAccess.file_exists(path):
        return null
    var image := Image.new()
    if image.load(path)!=OK or image.is_empty():
        return null
    image.generate_mipmaps()
    return ImageTexture.create_from_image(image)

func load_source_data() -> void:
    if not FileAccess.file_exists("res://generated/manifest.json"):
        print("REBORN sources absent: procedural fallback")
        return
    photo_ready = true
    for role in ["grass","road","rock"]:
        if photo_texture(role)==null:
            photo_ready = false
    var raw = JSON.parse_string(FileAccess.get_file_as_string("res://generated/dem.json"))
    if raw is Dictionary:
        var grid := int(raw.get("grid",0))
        var vals = raw.get("values_m",[])
        if grid==129 and vals is Array and vals.size()==grid*grid and float(raw.get("half_m",0))==2400.0:
            dem_values = PackedFloat32Array(vals)
            dem_grid = grid
            dem_floor = dem_values[0]
            for v in dem_values:
                dem_floor = minf(dem_floor,v)
            dem_ready = true
    print("REBORN data: photo=",photo_ready," dem=",dem_ready)

func dem_height(x: float,z: float) -> float:
    var fx := clampf((x/2400.0+1.0)*0.5*float(dem_grid-1),0.0,float(dem_grid-1))
    var fz := clampf((z/2400.0+1.0)*0.5*float(dem_grid-1),0.0,float(dem_grid-1))
    var ix := mini(int(fx),dem_grid-2)
    var iz := mini(int(fz),dem_grid-2)
    var a := lerpf(dem_values[iz*dem_grid+ix],dem_values[iz*dem_grid+ix+1],fx-ix)
    var b := lerpf(dem_values[(iz+1)*dem_grid+ix],dem_values[(iz+1)*dem_grid+ix+1],fx-ix)
    return lerpf(a,b,fz-iz)-dem_floor+8.0

func build_backdrop() -> void:
    # 4 strips extending the existing scene to a 4.8 km square.
    # Inner edge blends to the authored valley; far terrain samples actual DEM.
    if not dem_ready:
        return
    var s := SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    var edges := [Vector2(-HALF_X,-HALF_Z),Vector2(HALF_X,-HALF_Z),Vector2(HALF_X,HALF_Z),Vector2(-HALF_X,HALF_Z)]
    var outer := [Vector2(-2400,-2400),Vector2(2400,-2400),Vector2(2400,2400),Vector2(-2400,2400)]
    const STEPS := 64
    const RINGS := 32
    for side in range(4):
        var nxt := (side+1)%4
        var base := side*(STEPS+1)*(RINGS+1)
        for row in range(RINGS+1):
            var t := float(row)/RINGS
            for col in range(STEPS+1):
                var u := float(col)/STEPS
                var inner: Vector2 = edges[side].lerp(edges[nxt],u)
                var far: Vector2 = outer[side].lerp(outer[nxt],u)
                var pos := inner.lerp(far,t)
                var h := lerpf(height_at(inner.x,inner.y),dem_height(pos.x,pos.y),smoothstep(0.0,0.22,t))
                s.add_vertex(Vector3(pos.x,h,pos.y))
        for row in range(RINGS):
            for col in range(STEPS):
                var a := base+row*(STEPS+1)+col
                var b := a+1
                var c := a+STEPS+1
                var d := c+1
                s.add_index(a)
                s.add_index(c)
                s.add_index(b)
                s.add_index(b)
                s.add_index(c)
                s.add_index(d)
    s.generate_normals()
    var node := MeshInstance3D.new()
    node.name = "DEMBackdrop"
    node.mesh = s.commit()
    # Separate material: no authored road or river painted on distant mountains.
    var material := terrain_material.duplicate() as ShaderMaterial
    material.set_shader_parameter("paint_tracks",false)
    node.material_override = material
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    backdrop_triangles = 4*STEPS*RINGS*2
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
    # Four tapered curved blades per clump, with upward normals and a green tip.
    for i in range(4):
        var angle := float(i)*TAU/4.0
        var direction := Vector3(cos(angle),0,sin(angle))
        var cross := Vector3(-direction.z,0,direction.x)
        var foot := direction*0.055
        var left := foot-cross*0.045
        var right := foot+cross*0.045
        var mid := foot+direction*0.075+Vector3.UP*0.20
        var ml := mid-cross*0.025
        var mr := mid+cross*0.025
        var tip := foot+direction*0.18+Vector3.UP*(0.33+0.045*i)
        for p in [left,right,ml,right,mr,ml,ml,mr,tip]:
            blade.set_normal(Vector3.UP)
            blade.set_color(Color(0.57,0.68,0.42).lerp(Color(0.94,1.0,0.62),clampf(p.y*3.0,0,1)))
            blade.add_vertex(p)
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.31,0.37,0.15)
    material.vertex_color_use_as_albedo = true
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
    var mesh := blade.commit()
    mesh.surface_set_material(0,material)
    var rng := RandomNumberGenerator.new()
    rng.seed = 8341
    var transforms: Array[Transform3D] = []
    var colors: Array[Color] = []
    # Denser foreground; patchy distribution instead of isolated triangles.
    for i in range(7600):
        var z := rng.randf_range(-135.0,140.0)
        var x := road_x(z)+rng.randf_range(-48.0,48.0)
        if i < 5000:
            z = rng.randf_range(12.0,111.0)
            x = road_x(z)+rng.randf_range(-33.0,26.0)
        if absf(x-road_x(z))<2.8 or absf(x-river_x(z))<10.0:
            continue
        if detail.get_noise_2d(x,z) < -0.26 and rng.randf()<0.75:
            continue
        var factor := rng.randf_range(0.48,1.20)
        var b := Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3(factor,factor,factor))
        transforms.append(Transform3D(b,Vector3(x,height_at(x,z)-0.045,z)))
        var tint := rng.randf_range(0.72,1.0)
        colors.append(Color(tint,1.0,0.65+0.35*tint))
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

func build_rocks() -> void:
    var mesh := SphereMesh.new()
    mesh.radial_segments = 7
    mesh.rings = 3
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.47,0.43,0.35)
    material.roughness = 1.0
    mesh.material = material
    var rng := RandomNumberGenerator.new()
    rng.seed = 611
    var transforms: Array[Transform3D] = []
    for i in range(320):
        var z := rng.randf_range(-180.0,180.0)
        var x := river_x(z)+rng.randf_range(8.0,16.0)*(1.0 if i%2==0 else -1.0)
        if i>210:
            x = road_x(z)+rng.randf_range(3.2,8.0)*(1.0 if i%2==0 else -1.0)
        if absf(x-road_x(z))<2.8 or absf(x-river_x(z))<7.5:
            continue
        var size := rng.randf_range(0.17,0.74)
        var b := Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3(size*1.6,size*0.75,size))
        transforms.append(Transform3D(b,Vector3(x,height_at(x,z)+size*0.14,z)))
    var multi := MultiMesh.new()
    multi.transform_format = MultiMesh.TRANSFORM_3D
    multi.mesh = mesh
    multi.instance_count = transforms.size()
    for i in range(transforms.size()):
        multi.set_instance_transform(i,transforms[i])
    rock_count = transforms.size()
    var node := MultiMeshInstance3D.new()
    node.name = "RiverbankRocks"
    node.multimesh = multi
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(node)

func build_light() -> void:
    var sky_material := ShaderMaterial.new()
    sky_material.shader = SKY_SHADER
    var sky := Sky.new()
    sky.sky_material = sky_material
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.75,0.83,0.96)
    environment.ambient_light_energy = 0.54
    environment.fog_enabled = true
    environment.fog_light_color = Color(0.67,0.73,0.79)
    environment.fog_density = 0.00055
    environment.fog_sky_affect = 0.0
    var world_environment := WorldEnvironment.new()
    world_environment.environment = environment
    add_child(world_environment)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-43,-125,0)
    sun.light_color = Color(1.0,0.95,0.84)
    sun.light_energy = 1.2
    sun.shadow_enabled = false
    add_child(sun)

func build_camera() -> void:
    camera = Camera3D.new()
    camera.name = "LandscapeCamera"
    camera.fov = 76.0
    camera.near = 0.15
    camera.far = 4200.0
    camera.position = Vector3(road_x(95.0)-1.0,0,95.0)
    camera.position.y = height_at(camera.position.x,camera.position.z)+height_offset
    camera.rotation = Vector3(pitch,yaw,0)
    add_child(camera)
    camera.make_current()
    var ui := CanvasLayer.new()
    add_child(ui)
    var label := Label.new()
    label.position = Vector2(12,12)
    label.text = "REBORN 0.3  |  Valley study\nWASD: move   Arrows / RMB: look   Space: view height"
    label.text += "\nMaterials: Poly Haven CC0 | Elevation: Mapzen Terrain Tiles" if photo_ready and dem_ready else "\nProcedural fallback"
    label.visible = not ("--capture" in OS.get_cmdline_user_args())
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
            height_offset = 1.75 if height_offset>3.0 else 5.5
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
