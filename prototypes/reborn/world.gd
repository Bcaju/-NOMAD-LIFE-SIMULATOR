extends Node3D
# Original procedural reference valley. Not a surveyed or geographic reconstruction.
const HALF_X := 340.0
const HALF_Z := 560.0
const NX := 192
const NZ := 256
# Same mesh budget, redistribute cross-valley samples to resolve a narrow road.
const ROAD_GRID_CENTER := 96
const ROAD_GRID_HALF := 24
const ROAD_GRID_WIDTH := 8.0
const LAND_SHADER = preload("res://land.gdshader")
const WATER_SHADER = preload("res://water.gdshader")
const SKY_SHADER = preload("res://sky.gdshader")
const GRASS_SHADER = preload("res://grass.gdshader")
const STONE_SHADER = preload("res://stone.gdshader")
const SolarShadows = preload("res://solar_shadows.gd")
const StoneMesh = preload("res://stone_mesh.gd")
const AlpineDetail = preload("res://alpine_detail.gd")
const RiverDetail = preload("res://river_detail.gd")
const TerrainDetail = preload("res://terrain_detail.gd")
const Woodland = preload("res://woodland.gd")
const WildMeadow = preload("res://wild_meadow.gd")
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
var rock_triangles := 0
var rock_origins := PackedVector3Array()
var detail_textures: Dictionary = {}
var diffuse_textures: Dictionary = {}
var material_detail_ready := false
var material_detail_sources: Dictionary = {}
var terrain_detail: Node3D
var alpine_detail: Node3D
var stone_material: ShaderMaterial
var detail_noise := FastNoiseLite.new()
var photo_ready := false
var horizon_noise := FastNoiseLite.new()
var mountain_noise := FastNoiseLite.new()
var mountain_fine := FastNoiseLite.new()
const GRAPHICS_NAMES := ["Low","Balanced","High"]
var graphics_profile := 1
# Near grass, far grass, near tree, far tree, pebble, stream, scree, density, normal range.
const GRAPHICS_PRESETS := [[24.0,62.0,60.0,380.0,36.0,48.0,58.0,0.58,0.0],[38.0,100.0,110.0,760.0,56.0,78.0,92.0,1.0,58.0],[54.0,140.0,160.0,1100.0,80.0,108.0,128.0,1.0,82.0]]
var terrain_material: ShaderMaterial
var backdrop_triangles := 0
var terrain_heights := PackedFloat32Array()
var terrain_x_samples := PackedFloat32Array()
var grass_max_height := 0.0
var grass_origins := PackedVector3Array()
var grass_batches: Array[MultiMeshInstance3D] = []
var grass_batch_origins: Array[PackedVector3Array] = []
const MAX_GRASS := 36000
const GRASS_CELL := 28.0
const GRASS_NEAR_END := 38.0
const GRASS_FAR_END := 100.0
var grass_far_batches: Array[MultiMeshInstance3D] = []
var grass_near_triangles := 0
var grass_far_triangles := 0
var woodland: Node3D
var wild_meadow: Node3D
var contact_shadow_texture: ImageTexture
var sun_light: DirectionalLight3D
var projected_shadows = SolarShadows.new()
var cloud_noise_texture: ImageTexture
var cloud_phase_offset := Vector2.ZERO
var quality_shadows := false
var direct_sun := 0.0
var cloud_shadow_strength := 0.0
var scene_environment: Environment
var erosion_noise := FastNoiseLite.new()
var erosion_moved := 0.0
var erosion_peak_delta := 0.0
const RIVER_ROWS := 512
const RIVER_COLS := 24
const RIVER_HALF_WIDTH := 13.0
var river_mesh: ArrayMesh
var river_detail: Node3D
var river_depth_samples := PackedFloat32Array()
var sky_material: ShaderMaterial
var river_material: ShaderMaterial
var clock_label: Label
var world_hour := 12.75
var clock_running := true
var clock_accumulator := 0.0
var solar_direction := Vector3.UP
var daylight := 1.0
const REAL_SECONDS_PER_HOUR := 60.0
const RainField = preload("res://rain_field.gd")
const WEATHER_NAMES := ["Clear","Overcast","Rain","Fog"]
# Cloud cover, rain intensity, fog, wind strength.
const WEATHER_PRESETS := [Vector4(0.0,0.0,0.0,0.22),Vector4(0.82,0.0,0.12,0.45),Vector4(1.0,0.9,0.32,0.85),Vector4(0.72,0.0,1.0,0.12)]
var weather_mode := 0
var weather_state := Vector4(0.0,0.0,0.0,0.22)
var weather_target := Vector4(0.0,0.0,0.0,0.22)
var ground_wetness := 0.0
var weather_accumulator := 0.0
var auto_weather := false
var auto_weather_elapsed := 0.0
var rain_field: Node3D
var grass_material: ShaderMaterial
var backdrop_material: ShaderMaterial
const SEASON_NAMES := ["Spring","Summer","Autumn","Winter"]
# Dry vegetation, snow cover, river ice, representative air temperature (C).
const SEASON_PRESETS := [Vector4(0.42,0.13,0.05,7.0),Vector4(0.0,0.0,0.0,22.0),Vector4(0.82,0.0,0.0,3.0),Vector4(1.0,0.92,0.92,-22.0)]
var season_mode := 1
var season_state := Vector4(0.0,0.0,0.0,22.0)
var season_target := Vector4(0.0,0.0,0.0,22.0)
var season_accumulator := 0.0
var snow_cover := 0.0
var snow_fraction := 0.0

func _ready() -> void:
    hills.seed = 1908
    hills.frequency = 0.008
    hills.fractal_octaves = 4
    detail.seed = 631
    detail.frequency = 0.06
    detail.fractal_octaves = 2
    erosion_noise.seed = 5279
    erosion_noise.frequency = 0.014
    erosion_noise.fractal_octaves = 4
    detail_noise.seed=1819
    detail_noise.frequency=0.034
    detail_noise.fractal_octaves=3
    horizon_noise.seed = 6128
    horizon_noise.frequency = 0.0019
    horizon_noise.fractal_octaves = 5
    mountain_noise.seed=20017
    mountain_noise.frequency=0.013
    mountain_noise.fractal_octaves=4
    mountain_fine.seed=20031
    mountain_fine.frequency=0.037
    mountain_fine.fractal_octaves=3
    load_source_data()
    build_light()
    build_terrain()
    build_backdrop()
    build_river()
    build_meadow()
    build_rocks()
    river_detail=RiverDetail.new()
    river_detail.name="StreamDetail"
    add_child(river_detail)
    river_detail.populate(self,stone_material)
    river_material.set_shader_parameter("stream_features",river_detail.feature_texture)
    terrain_detail=TerrainDetail.new()
    terrain_detail.name="TerrainGravel"
    add_child(terrain_detail)
    terrain_detail.populate(self,stone_material)
    alpine_detail=AlpineDetail.new()
    alpine_detail.name="AlpineScree"
    add_child(alpine_detail)
    alpine_detail.populate(self,stone_material)
    woodland = Woodland.new()
    woodland.name = "Woodland"
    add_child(woodland)
    woodland.populate(self)
    wild_meadow = WildMeadow.new()
    wild_meadow.name = "WildMeadow"
    add_child(wild_meadow)
    wild_meadow.populate(self)
    build_contact_shadows()
    setup_projected_lighting()
    build_camera()
    rain_field = RainField.new()
    rain_field.name = "LocalRain"
    add_child(rain_field)
    rain_field.build()
    clock_running = not ("--capture" in OS.get_cmdline_user_args() or "--freeze-clock" in OS.get_cmdline_user_args()) and DisplayServer.get_name()!="headless"
    set_season(1,true)
    set_weather(0,true)
    refresh_projected_shadows(true)
    set_graphics_profile(0 if "--low-graphics" in OS.get_cmdline_user_args() else (2 if "--high-graphics" in OS.get_cmdline_user_args() else (0 if OS.has_feature("mobile") else 1)))
    print("REBORN ready: ", NX * NZ * 2, " terrain triangles; ", grass_count, " grass clumps")

# Extra settlement roads are opt-in for the immersion scene only.
func paved_strength(_x: float,_z: float) -> float: return 0.0
func town_access(_x: float,_z: float) -> bool: return false

func road_x(z: float) -> float:
    return 27.0 + 16.0*sin(z*0.012) + 6.0*sin(z*0.027)

func road_distance(x: float,z: float) -> float:
    var tangent := 16.0*0.012*cos(z*0.012)+6.0*0.027*cos(z*0.027)
    return (x-road_x(z))/sqrt(1.0+tangent*tangent)

func road_spacing(z: float) -> float:
    return 1.13+0.10*sin(z*0.035)

func road_width(z: float) -> float:
    return 2.30+0.22*sin(z*0.037)+0.12*sin(z*0.093)

func road_profile(x: float,z: float) -> float:
    var d := absf(road_distance(x,z))
    var spacing := road_spacing(z)
    var rut := 1.0-smoothstep(0.14,0.53,absf(d-spacing))
    var crown := 0.16*(1.0-smoothstep(0.0,2.55,d))
    var rut_depth := 0.10+0.055*(0.5+0.5*sin(z*0.11+0.8))
    var corrugation := 0.025*sin(z*0.68)*rut
    var shoulder := 0.045*sin(z*0.19+road_distance(x,z)*2.0)*smoothstep(1.7,2.3,d)
    return crown-rut*rut_depth+corrugation+shoulder

func grid_x(ix: int,z: float) -> float:
    var regular := lerpf(-HALF_X,HALF_X,float(ix)/NX)
    var left := ROAD_GRID_CENTER-ROAD_GRID_HALF
    var right := ROAD_GRID_CENTER+ROAD_GRID_HALF
    var center := road_x(z)
    var focused: float
    if ix<left:
        focused=lerpf(-HALF_X,center-ROAD_GRID_WIDTH,float(ix)/left)
    elif ix>right:
        focused=lerpf(center+ROAD_GRID_WIDTH,HALF_X,float(ix-right)/(NX-right))
    else:
        focused=lerpf(center-ROAD_GRID_WIDTH,center+ROAD_GRID_WIDTH,float(ix-left)/(right-left))
    # Match the existing backdrop vertices at the ends of the valley.
    var interior := 1.0-smoothstep(HALF_Z-65.0,HALF_Z,absf(z))
    return lerpf(regular,focused,interior)

func river_x(z: float) -> float:
    return -43.0 + 19.0*sin(z*0.009) + 7.0*sin(z*0.021)

func water_y(z: float) -> float:
    return 1.3 + z * 0.003

# Sample the intersection of the current triangular ground with the water plane.
func river_shore_x(z: float,side: float) -> float:
    var center := river_x(z)
    var level := water_y(z)+0.012
    var low := 0.0
    var high := RIVER_HALF_WIDTH
    for i in range(14):
        var mid := (low+high)*0.5
        if surface_height(center+side*mid,z)<level:
            low=mid
        else:
            high=mid
    return center+side*(low+high)*0.5

# Bounded, layered watershed relief. No change inside existing road/river or edge corridors.
func mountain_relief(x: float,z: float) -> float:
    var rd:=absf(road_distance(x,z))
    var river_dist:=absf(x-river_x(z))
    var protect:=smoothstep(23.0,50.0,rd)*smoothstep(23.0,50.0,river_dist)
    var seam: float=(1.0-smoothstep(HALF_X-50.0,HALF_X,absf(x)))*(1.0-smoothstep(HALF_Z-58.0,HALF_Z,absf(z)))
    var foothill := smoothstep(65.0,220.0,absf(x+8.0+21.0*sin(z*0.007)))
    if protect*seam*foothill<0.00001:
        return 0.0
    var warp := mountain_noise.get_noise_2d(x+64.0,z-112.0)*29.0
    var spine := 1.0-absf(mountain_noise.get_noise_2d(x*0.78+warp,z*1.25))
    var ravine := pow(1.0-absf(mountain_fine.get_noise_2d(x*0.88,z*0.67+warp+185.0)),6.0)
    var strata:=sin(z*0.041+x*0.024+warp*0.09)*sin(x*0.037)
    return protect*seam*foothill*(24.0*spine*spine-17.0*ravine+5.5*strata+3.4*mountain_fine.get_noise_2d(x,z)-10.0)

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
    # Domain-warped drainage-like cuts interrupt the symmetrical hill profile.
    var warp := 19.0*hills.get_noise_2d(x+274.0,z-318.0)
    var channel := pow(1.0-clampf(absf(erosion_noise.get_noise_2d(x+warp,z-warp)),0.0,1.0),5.0)
    var cut := channel*side*13.0
    var shoulder := erosion_noise.get_noise_2d(x-88.0,z+134.0)*side*6.0
    var meadow := water_y(z)+3.8+3.4*hills.get_noise_2d(x,z)+detail.get_noise_2d(x,z)*0.5
    # Low rolling hummocks and shallow drainage swales away from both corridors.
    var lowland := (1.0-side)*smoothstep(14.0,32.0,dist)
    meadow += lowland*(0.72*erosion_noise.get_noise_2d(x*1.8,z*1.8)+0.38*sin(x*0.11+z*0.071)*sin(z*0.078-x*0.09))
    var ground := meadow + side*maxf(12.0,ridge+spur+detail.get_noise_2d(x,z)*6.0)+shoulder-cut
    var rd := absf(road_distance(x,z))
    # Local rock ribs and low talus relief: fade out at the river, road and old seams.
    var protected_blend := smoothstep(20.0,48.0,rd)*smoothstep(20.0,45.0,dist)
    var boundary_fade := (1.0-smoothstep(HALF_X-36.0,HALF_X,absf(x)))*(1.0-smoothstep(HALF_Z-48.0,HALF_Z,absf(z)))
    var relief := detail_noise.get_noise_2d(x,z)
    var ribs := sin(x*0.062+z*0.031+relief*2.7)*sin(z*0.049-x*0.034)
    ground += protected_blend*boundary_fade*(0.30*relief+side*(2.8*relief+1.7*ribs))
    ground += mountain_relief(x,z)
    var road_level := water_y(z)+4.1+4.5*hills.get_noise_2d(road_x(z),z)+0.22*sin(z*0.049)
    var width := road_width(z)
    ground = lerpf(road_level+road_profile(x,z),ground,smoothstep(width,9.5,rd))
    return lerpf(water_y(z)-1.3,ground,smoothstep(4.0,12.0,dist))

# Interpolate the exact triangles of the rendered mesh, not the analytic height.
# Small plants and stones then sit on the surface rather than float or sink.
func surface_height(x: float,z: float) -> float:
    if terrain_heights.size() != (NX+1)*(NZ+1):
        return height_at(x,z)
    # Locate the sheared grid cell by its interpolated row edges.
    # The same diagonal as build_terrain determines the barycentric triangle.
    var fz := clampf((z+HALF_Z)/(2.0*HALF_Z)*NZ,0.0,float(NZ))
    var iz := mini(int(fz),NZ-1)
    var v := fz-iz
    var stride := NX+1
    var row := iz*stride
    x = clampf(x,-HALF_X,HALF_X)
    var lo := 0
    var hi := NX
    while hi-lo>1:
        var mid := (lo+hi)/2
        var edge := lerpf(terrain_x_samples[row+mid],terrain_x_samples[row+stride+mid],v)
        if x<edge:
            hi=mid
        else:
            lo=mid
    var ia := row+lo
    var ib := ia+1
    var ic := ia+stride
    var id := ic+1
    var ax := terrain_x_samples[ia]
    var bx := terrain_x_samples[ib]
    var cx := terrain_x_samples[ic]
    var dx := terrain_x_samples[id]
    var a := terrain_heights[ia]
    var b := terrain_heights[ib]
    var c := terrain_heights[ic]
    var d := terrain_heights[id]
    var diagonal := lerpf(bx,cx,v)
    if x<=diagonal:
        var u := (x-lerpf(ax,cx,v))/(bx-ax)
        return a+(b-a)*u+(c-a)*v
    var u := (lerpf(bx,dx,v)-x)/(dx-cx)
    return d+(c-d)*u+(b-d)*(1.0-v)

# Approximate the local tangent of the exact rendered triangles.
# Small support samples retain alignment even on the sheared road grid.
func surface_normal(x: float,z: float,span: float=0.45) -> Vector3:
    var dx := (surface_height(x+span,z)-surface_height(x-span,z))/(2.0*span)
    var dz := (surface_height(x,z+span)-surface_height(x,z-span))/(2.0*span)
    return Vector3(-dx,1.0,-dz).normalized()

func rock_basis(x: float,z: float,yaw_angle: float,scale: Vector3,blend: float=0.85) -> Basis:
    var normal := Vector3.UP.lerp(surface_normal(x,z),blend).normalized()
    return (Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,yaw_angle)).scaled_local(scale)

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

# Bounded thermal slope relaxation on fictional terrain. Preserve road/river corridors
# and boundary samples so the backdrop remains connected. Not hydraulic simulation.
func erosion_allowed(ix: int,iz: int) -> bool:
    if ix<3 or iz<3 or ix>NX-3 or iz>NZ-3:
        return false
    var z := lerpf(-HALF_Z,HALF_Z,float(iz)/NZ)
    var x := grid_x(ix,z)
    return absf(x-road_x(z))>19.0 and absf(x-river_x(z))>18.0

func relax_terrain() -> void:
    var stride := NX+1
    var count := terrain_heights.size()
    var original := terrain_heights.duplicate()
    var eligible := PackedByteArray()
    eligible.resize(count)
    for iz in range(3,NZ-2):
        for ix in range(3,NX-2):
            if erosion_allowed(ix,iz):
                eligible[iz*stride+ix]=1
    var dz := 2.0*HALF_Z/NZ
    erosion_moved = 0.0
    for pass_index in range(5):
        var delta := PackedFloat32Array()
        delta.resize(count)
        # Pairwise conservative transfer along two grid axes. No boundary leaks.
        for iz in range(3,NZ-2):
            for ix in range(3,NX-2):
                var a := iz*stride+ix
                if eligible[a]==0:
                    continue
                for axis in range(2):
                    var b := a+(1 if axis==0 else stride)
                    if eligible[b]==0:
                        continue
                    var span_x := terrain_x_samples[b]-terrain_x_samples[a]
                    var span := absf(span_x) if axis==0 else Vector2(span_x,dz).length()
                    var threshold := span*0.43
                    var diff := terrain_heights[a]-terrain_heights[b]
                    var transfer := minf(maxf(absf(diff)-threshold,0.0)*0.14,0.23)
                    if diff<0.0:
                        transfer = -transfer
                    delta[a] -= transfer
                    delta[b] += transfer
                    erosion_moved += absf(transfer)
        for i in range(count):
            terrain_heights[i] += delta[i]
    erosion_peak_delta=0.0
    for i in range(count):
        erosion_peak_delta=maxf(erosion_peak_delta,absf(terrain_heights[i]-original[i]))
    print("REBORN slope relaxation: moved=",erosion_moved," peak delta=",erosion_peak_delta)

func build_terrain() -> void:
    var s := SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    terrain_heights.clear()
    terrain_x_samples.clear()
    for iz in range(NZ+1):
        var z := lerpf(-HALF_Z,HALF_Z,float(iz)/NZ)
        for ix in range(NX+1):
            var x := grid_x(ix,z)
            var h := height_at(x,z)
            terrain_x_samples.append(x)
            terrain_heights.append(h)
    relax_terrain()
    for iz in range(NZ+1):
        var z := lerpf(-HALF_Z,HALF_Z,float(iz)/NZ)
        for ix in range(NX+1):
            var idx := iz*(NX+1)+ix
            s.add_vertex(Vector3(terrain_x_samples[idx],terrain_heights[idx],z))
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
    # Avoid self-shadow acne on the sheared terrain; it still receives tree/rock shadows.
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.mesh = terrain_mesh
    terrain_material = ShaderMaterial.new()
    terrain_material.shader = LAND_SHADER
    terrain_material.set_shader_parameter("grain",grain_texture())
    terrain_material.set_shader_parameter("has_photos",photo_ready)
    terrain_material.set_shader_parameter("has_surface_detail",material_detail_ready)
    for role in ["grass","road","rock"]:
        var texture := photo_texture(role)
        if texture != null:
            terrain_material.set_shader_parameter(role+"_photo",texture)
        var packed := detail_texture(role)
        if packed!=null:
            terrain_material.set_shader_parameter(role+"_detail",packed)
    node.material_override = terrain_material
    add_child(node)

func cached_texture(role: String, suffix: String, cache: Dictionary) -> ImageTexture:
    if cache.has(role):
        return cache[role] as ImageTexture
    var path := "res://generated/"+role+suffix
    var image: Image
    # Exported projects store imported images in their PCK, not as raw files.
    if FileAccess.file_exists(path):
        image=Image.new()
        if image.load(ProjectSettings.globalize_path(path))!=OK or image.is_empty():
            image=null
    if (image==null or image.is_empty()) and ResourceLoader.exists(path, "Texture2D"):
        var imported := ResourceLoader.load(path, "Texture2D") as Texture2D
        if imported != null:
            image=imported.get_image()
    if image==null or image.is_empty():
        return null
    if image.is_compressed() and image.decompress()!=OK:
        return null
    if not image.has_mipmaps():
        image.generate_mipmaps()
    var texture := ImageTexture.create_from_image(image)
    cache[role]=texture
    return texture

func photo_texture(role: String) -> ImageTexture:
    return cached_texture(role,".jpg",diffuse_textures)

func detail_texture(role: String) -> ImageTexture:
    return cached_texture(role,"_detail.png",detail_textures)

func load_source_data() -> void:
    if not FileAccess.file_exists("res://generated/manifest.json"):
        print("REBORN sources absent: procedural fallback")
        return
    var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
    if not data is Dictionary or not data.has("materials"):
        return
    photo_ready=true
    material_detail_ready=true
    for role in ["grass","road","rock"]:
        var entry: Dictionary=data.materials.get(role,{})
        if entry.get("license","")!="CC0" or photo_texture(role)==null:
            photo_ready=false
        var packed := detail_texture(role)
        var provenance: Dictionary=entry.get("surface_detail",{})
        if packed==null or packed.get_width()!=512 or packed.get_height()!=512 or not provenance.has("normal"):
            material_detail_ready=false
        else:
            material_detail_sources[role]=provenance
    print("REBORN data: photo=",photo_ready," packed surface=",material_detail_ready," provenance=",material_detail_sources.keys())

func horizon_height(x: float,z: float) -> float:
    # Multiple broad ridge systems with asymmetric serration and branching ravines.
    var broad := horizon_noise.get_noise_2d(x,z)
    var displacement := horizon_noise.get_noise_2d(x+1987.0,z-1531.0)*165.0
    var ridge := 1.0-absf(horizon_noise.get_noise_2d(x*1.38+displacement,z*1.14+z*0.05))
    var ridge2 := 1.0-absf(horizon_noise.get_noise_2d(x*2.43-821.0,z*1.83+displacement+911.0))
    var ravine := pow(1.0-absf(mountain_noise.get_noise_2d(x*0.25+displacement,z*0.28)),5.0)
    var range_weight := smoothstep(95.0,690.0,absf(x+185.0*sin(z*0.0018)))
    var macro := smoothstep(0.30,0.83,0.52+0.58*horizon_noise.get_noise_2d(x*0.58-700.0,z*0.58+600.0))
    var pass_floor := 30.0+38.0*(0.5+0.5+broad)
    var mass := 92.0+118.0*broad+105.0*macro+175.0*pow(ridge,3.1)+48.0*ridge2*ridge2-52.0*ravine
    return pass_floor+range_weight*maxf(36.0,mass)

func build_backdrop() -> void:
    # Four connected strips extend the fictional world without external elevation data.
    var s := SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    var edges := [Vector2(-HALF_X,-HALF_Z),Vector2(HALF_X,-HALF_Z),Vector2(HALF_X,HALF_Z),Vector2(-HALF_X,HALF_Z)]
    var outer := [Vector2(-2400,-2400),Vector2(2400,-2400),Vector2(2400,2400),Vector2(-2400,2400)]
    const RINGS := 16
    var base := 0
    for side in range(4):
        var steps := NX if side%2==0 else NZ
        var nxt := (side+1)%4
        for row in range(RINGS+1):
            var t := float(row)/RINGS
            for col in range(steps+1):
                var u := float(col)/steps
                var inner: Vector2 = edges[side].lerp(edges[nxt],u)
                var far: Vector2 = outer[side].lerp(outer[nxt],u)
                var pos := inner.lerp(far,t)
                var h := lerpf(height_at(inner.x,inner.y),horizon_height(pos.x,pos.y),smoothstep(0.0,0.22,t))
                s.add_vertex(Vector3(pos.x,h,pos.y))
        for row in range(RINGS):
            for col in range(steps):
                var a := base+row*(steps+1)+col
                var b := a+1
                var c := a+steps+1
                var d := c+1
                s.add_index(a)
                s.add_index(c)
                s.add_index(b)
                s.add_index(b)
                s.add_index(c)
                s.add_index(d)
        base += (steps+1)*(RINGS+1)
    s.generate_normals()
    var node := MeshInstance3D.new()
    node.name = "MountainBackdrop"
    node.mesh = s.commit()
    # Separate material: no authored road or river painted on distant mountains.
    var material := terrain_material.duplicate() as ShaderMaterial
    backdrop_material = material
    material.set_shader_parameter("paint_tracks",false)
    node.material_override = material
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    backdrop_triangles = 4*(NX+NZ)*RINGS
    add_child(node)

func build_river() -> void:
    # Match the rendered terrain, not the analytic height, for depth and shoreline.
    # Opaque depth tint avoids screen-copy refraction and transparent sorting on GL.
    var s := SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    river_depth_samples.clear()
    for row in range(RIVER_ROWS+1):
        var z := lerpf(-HALF_Z,HALF_Z,float(row)/RIVER_ROWS)
        var cx := river_x(z)
        for col in range(RIVER_COLS+1):
            var transverse := lerpf(-RIVER_HALF_WIDTH,RIVER_HALF_WIDTH,float(col)/RIVER_COLS)
            var x := cx+transverse
            var level := water_y(z)+0.012
            var depth := level-surface_height(x,z)
            s.set_uv(Vector2(depth,transverse/RIVER_HALF_WIDTH))
            s.add_vertex(Vector3(x,level,z))
    for row in range(RIVER_ROWS):
        for col in range(RIVER_COLS):
            var a := row*(RIVER_COLS+1)+col
            var b := a+1
            var c := a+RIVER_COLS+1
            var d := c+1
            s.add_index(a)
            s.add_index(b)
            s.add_index(c)
            s.add_index(b)
            s.add_index(d)
            s.add_index(c)
    s.generate_normals()
    river_mesh = s.commit()
    # SurfaceTool can reorder indexed vertices. Cache in final mesh order.
    var river_uvs: PackedVector2Array=river_mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
    for uv in river_uvs:
        river_depth_samples.append(uv.x)
    var material := ShaderMaterial.new()
    material.shader = WATER_SHADER
    river_material = material
    var gravel := photo_texture("road")
    material.set_shader_parameter("has_gravel",gravel!=null)
    if gravel!=null:
        material.set_shader_parameter("bed_photo",gravel)
    var packed := detail_texture("road")
    material.set_shader_parameter("has_bed_detail",packed!=null)
    if packed!=null:
        material.set_shader_parameter("bed_detail",packed)
    var node := MeshInstance3D.new()
    node.name = "River"
    node.mesh = river_mesh
    node.material_override = material
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(node)
    print("REBORN river: ",RIVER_ROWS*RIVER_COLS*2," triangles; depth from rendered ground")

# Two shared tuft meshes. Near blades taper and arc, far blades use only two triangles.
func grass_tuft(far: bool) -> ArrayMesh:
    var blade := SurfaceTool.new()
    blade.begin(Mesh.PRIMITIVE_TRIANGLES)
    var count := 4 if far else 8
    for i in range(count):
        var angle := float(i)*TAU/count+0.31*sin(float(i)*7.2)
        var direction := Vector3(cos(angle),0,sin(angle))
        var cross := Vector3(-direction.z,0,direction.x)
        var h := 0.14+0.022*float(i%8)
        if far:
            h=0.19+0.035*float(i)
        var foot := direction*(0.023+0.008*float(i%3))
        var tip := foot+direction*(0.085+0.018*float(i%6))+Vector3.UP*h
        var mid := foot+direction*0.032+Vector3.UP*h*0.64
        var width := 0.0055+0.0025*float(i%3)
        var left := foot-cross*width
        var right := foot+cross*width
        var ml := mid-cross*width*0.65
        var mr := mid+cross*width*0.65
        var points: Array[Vector3] = [left,right,ml,right,mr,ml,ml,mr,tip]
        if far:
            var ridge := mid
            points=[left,right,ridge,left,ridge,tip]
        var tint_base := Color(0.25,0.32,0.13).lerp(Color(0.46,0.43,0.22),float(i%3)/2.0)
        var tint_tip := Color(0.54,0.65,0.32).lerp(Color(0.73,0.67,0.37),float(i%3)/2.0)
        for p in points:
            blade.set_normal((Vector3.UP*0.80+direction*0.20).normalized())
            blade.set_color(tint_base.lerp(tint_tip,clampf(p.y/h,0.0,1.0)))
            blade.add_vertex(p)
    var mesh := blade.commit()
    mesh.surface_set_material(0,grass_material)
    return mesh

func build_meadow() -> void:
    grass_material = ShaderMaterial.new()
    grass_material.shader = GRASS_SHADER
    var meshes: Array[ArrayMesh] = [grass_tuft(false),grass_tuft(true)]
    grass_near_triangles=meshes[0].surface_get_array_len(0)/3
    grass_far_triangles=meshes[1].surface_get_array_len(0)/3
    var rng := RandomNumberGenerator.new()
    rng.seed = 8341
    var transforms: Array[Transform3D] = []
    var colors: Array[Color] = []
    # Layer dense road-verge patches, open steppe, river meadows and woodland floor.
    for i in range(MAX_GRASS):
        var z := rng.randf_range(-135.0,140.0)
        var side := -1.0 if i%2==0 else 1.0
        var x := road_x(z)+side*rng.randf_range(2.6,45.0)
        if i<15000:
            z=rng.randf_range(-65.0,120.0)
            x=road_x(z)+side*rng.randf_range(2.4,10.0)
        elif i<23000:
            z=rng.randf_range(-125.0,120.0)
            x=river_x(z)+side*rng.randf_range(12.0,26.0)
        elif i<26500:
            z=rng.randf_range(-25.0,71.0)
            x=rng.randf_range(-128.0,-76.0)
        if i>=30000:
            z=rng.randf_range(-165.0,155.0)
            x=side*rng.randf_range(80.0,168.0)
            if surface_normal(x,z).y<0.65:
                continue
        if absf(x-road_x(z))<2.25 or absf(x-river_x(z))<10.0 or town_access(x,z):
            continue
        var h := surface_height(x,z)
        if h<water_y(z)+0.35:
            continue
        var patch := detail.get_noise_2d(x*0.66,z*0.66)
        if patch<-0.17 and rng.randf()<0.60:
            continue
        var moisture := 1.0-smoothstep(12.0,65.0,absf(x-river_x(z)))
        var factor := rng.randf_range(0.55,1.18)*lerpf(0.93,1.12,moisture)
        var width := rng.randf_range(0.86,1.42)*factor
        var b := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(width,factor,width))
        transforms.append(Transform3D(b,Vector3(x,h-0.012,z)))
        grass_max_height=maxf(grass_max_height,0.298*factor)
        var dry := clampf(0.48+detail.get_noise_2d(x*0.4+19.0,z*0.4)*1.35-moisture*0.40,0.0,1.0)
        var tint := Color(0.84,0.95,0.82).lerp(Color(1.0,0.92,0.72),dry)
        colors.append(tint*Color(rng.randf_range(0.83,1.03),1.0,1.0,1.0))
    # Spatial cells use identical padded AABBs for near/far LOD selection.
    var cells: Dictionary = {}
    grass_count=transforms.size()
    grass_origins.clear()
    for i in range(transforms.size()):
        var p := transforms[i].origin
        grass_origins.append(p)
        var key := Vector2i(int(floor(p.x/GRASS_CELL)),int(floor(p.z/GRASS_CELL)))
        if not cells.has(key):
            cells[key]=[]
        cells[key].append(i)
    var group := Node3D.new()
    group.name="MeadowGrass"
    add_child(group)
    for key in cells:
        var center := Vector3((float(key.x)+0.5)*GRASS_CELL,0,(float(key.y)+0.5)*GRASS_CELL)
        var indices: Array = cells[key]
        var bounds := AABB()
        var base_bounds := meshes[0].get_aabb().merge(meshes[1].get_aabb())
        var origins := PackedVector3Array()
        for k in range(indices.size()):
            var tr := transforms[int(indices[k])]
            origins.append(tr.origin)
            tr.origin -= center
            var transformed := tr*base_bounds
            bounds=transformed if k==0 else bounds.merge(transformed)
        for lod in range(2):
            var multi := MultiMesh.new()
            multi.transform_format=MultiMesh.TRANSFORM_3D
            multi.use_colors=true
            multi.mesh=meshes[lod]
            multi.instance_count=indices.size()
            multi.custom_aabb=bounds.grow(0.25)
            for k in range(indices.size()):
                var index: int = indices[k]
                var tr := transforms[index]
                tr.origin -= center
                multi.set_instance_transform(k,tr)
                multi.set_instance_color(k,colors[index])
            var node := MultiMeshInstance3D.new()
            node.name="Grass_%d_%d_%d" % [key.x,key.y,lod]
            node.multimesh=multi
            node.position=center
            node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            if lod==0:
                node.visibility_range_end=GRASS_NEAR_END
                grass_batches.append(node)
                grass_batch_origins.append(origins)
            else:
                node.visibility_range_begin=GRASS_NEAR_END
                node.visibility_range_end=GRASS_FAR_END
                grass_far_batches.append(node)
            group.add_child(node)
    print("REBORN grass LOD: ",grass_count," clumps, ",grass_batches.size()," near/far cells, triangles ",grass_near_triangles,"/",grass_far_triangles)

func build_rocks() -> void:
    stone_material=ShaderMaterial.new()
    stone_material.shader=STONE_SHADER
    var photo := photo_texture("rock")
    var packed := detail_texture("rock")
    stone_material.set_shader_parameter("has_photo",photo!=null)
    stone_material.set_shader_parameter("has_detail",packed!=null)
    if photo!=null:
        stone_material.set_shader_parameter("rock_photo",photo)
    if packed!=null:
        stone_material.set_shader_parameter("rock_detail",packed)
    var meshes: Array[ArrayMesh]=[]
    var groups: Array[Array]=[[],[],[]]
    for i in range(3):
        var mesh := StoneMesh.make(722+i)
        mesh.surface_set_material(0,stone_material)
        meshes.append(mesh)
        rock_triangles=maxi(rock_triangles,mesh.surface_get_array_len(0)/3)
    var rng := RandomNumberGenerator.new()
    rng.seed = 611
    for i in range(320):
        var z := rng.randf_range(-180.0,180.0)
        var x := river_x(z)+rng.randf_range(8.0,16.0)*(1.0 if i%2==0 else -1.0)
        if i>210:
            x = road_x(z)+rng.randf_range(3.2,8.0)*(1.0 if i%2==0 else -1.0)
        if absf(x-road_x(z))<2.8 or absf(x-river_x(z))<7.5 or town_access(x,z):
            continue
        var size := rng.randf_range(0.10,0.58)
        var angle := rng.randf_range(0,TAU)
        var lean := rng.randf_range(-0.22,0.22)
        var dims := Vector3(size*rng.randf_range(1.1,1.8),size*rng.randf_range(0.50,0.92),size)
        var b := rock_basis(x,z,angle,dims,0.92).rotated(Vector3.RIGHT,lean*0.30)
        var p := Vector3(x,surface_height(x,z),z)
        groups[i%3].append(Transform3D(b,p))
        rock_origins.append(p)
    rock_count=rock_origins.size()
    for i in range(3):
        var multi := MultiMesh.new()
        multi.transform_format=MultiMesh.TRANSFORM_3D
        multi.mesh=meshes[i]
        multi.instance_count=groups[i].size()
        for k in range(groups[i].size()):
            multi.set_instance_transform(k,groups[i][k])
        var node := MultiMeshInstance3D.new()
        node.name="RiverbankRocks_%d"%i
        node.multimesh=multi
        node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(node)
    print("REBORN angular rocks: ",rock_count," rocks, ",rock_triangles," triangles per rock")

# Bake a small, local AO-like map once; the low-end renderer needs just one texture sample.
# Tree shadows use a consistent sun direction. This is a stylised static approximation.
func build_contact_shadows() -> void:
    const SIZE := 512
    var map := Image.create(SIZE,SIZE,false,Image.FORMAT_R8)
    map.fill(Color.WHITE)
    for p in woodland.tree_origins:
        # Contact-only shade stays valid as the sun moves.
        stamp_shadow(map,p,2.7,0.34)
    for p in woodland.shrub_origins:
        stamp_shadow(map,p,1.2,0.18)
    for p in woodland.outcrop_origins:
        stamp_shadow(map,p,2.6,0.22)
    map.generate_mipmaps()
    contact_shadow_texture = ImageTexture.create_from_image(map)
    terrain_material.set_shader_parameter("contact_shadow",contact_shadow_texture)
    terrain_material.set_shader_parameter("has_contact_shadow",true)

func stamp_shadow(map: Image,p: Vector3,radius: float,strength: float) -> void:
    var size := map.get_width()
    var cx := (p.x+HALF_X)/(2.0*HALF_X)*float(size-1)
    var cy := (p.z+HALF_Z)/(2.0*HALF_Z)*float(size-1)
    var rx := radius/(2.0*HALF_X)*float(size-1)
    var ry := radius/(2.0*HALF_Z)*float(size-1)
    for y in range(maxi(0,int(floor(cy-ry))),mini(size,int(ceil(cy+ry))+1)):
        for x in range(maxi(0,int(floor(cx-rx))),mini(size,int(ceil(cx+rx))+1)):
            var d := Vector2((float(x)-cx)/rx,(float(y)-cy)/ry).length()
            if d>=1.0:
                continue
            var weight := 1.0-smoothstep(0.0,1.0,d)
            var value := maxf(0.58,map.get_pixel(x,y).r-strength*weight)
            map.set_pixel(x,y,Color(value,value,value))

func build_light() -> void:
    var cloud_noise := FastNoiseLite.new()
    cloud_noise.seed=6817
    cloud_noise.frequency=0.016
    cloud_noise.fractal_octaves=4
    cloud_noise.fractal_gain=0.55
    var cloud_image := cloud_noise.get_seamless_image(256,256,false,false,0.17)
    cloud_image.generate_mipmaps()
    cloud_noise_texture=ImageTexture.create_from_image(cloud_image)
    sky_material = ShaderMaterial.new()
    sky_material.shader = SKY_SHADER
    sky_material.set_shader_parameter("cloud_noise",cloud_noise_texture)
    var sky := Sky.new()
    sky.sky_material = sky_material
    sky.radiance_size = Sky.RADIANCE_SIZE_64
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.75,0.83,0.96)
    environment.ambient_light_energy = 0.48
    environment.fog_enabled = true
    environment.fog_light_color = Color(0.67,0.73,0.79)
    environment.fog_density = 0.00072
    environment.fog_sky_affect = 0.0
    var world_environment := WorldEnvironment.new()
    world_environment.environment = environment
    scene_environment = environment
    add_child(world_environment)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-43,-125,0)
    sun.light_color = Color(1.0,0.95,0.84)
    sun.light_energy = 1.2
    # Local shadows are opt-in for higher-capability hardware.
    quality_shadows = "--quality-shadows" in OS.get_cmdline_user_args()
    sun.shadow_enabled = quality_shadows
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    sun.directional_shadow_max_distance = 72.0
    sun.directional_shadow_split_1 = 0.32
    sun.directional_shadow_fade_start = 0.8
    sun.directional_shadow_blend_splits = true
    sun.shadow_bias = 0.14
    sun.shadow_normal_bias = 1.15
    sun_light = sun
    add_child(sun)

func setup_projected_lighting() -> void:
    projected_shadows.initialize()
    for material in [terrain_material,backdrop_material,grass_material,river_material,stone_material]:
        material.set_shader_parameter("cloud_noise",cloud_noise_texture)
    for material in [terrain_material,grass_material]:
        material.set_shader_parameter("solar_shadow",projected_shadows.texture)

func refresh_projected_shadows(force: bool=false) -> void:
    if quality_shadows or direct_sun<0.07:
        return
    projected_shadows.refresh(self,solar_direction,lerpf(1.0,0.24,smoothstep(0.24,0.75,snow_cover)),force)

func set_graphics_profile(mode: int) -> void:
    graphics_profile=clampi(mode,0,GRAPHICS_PRESETS.size()-1)
    var preset: Array=GRAPHICS_PRESETS[graphics_profile]
    var density:=float(preset[7])
    for i in range(grass_batches.size()):
        var near: MultiMeshInstance3D=grass_batches[i]
        var far: MultiMeshInstance3D=grass_far_batches[i]
        near.visibility_range_end=float(preset[0])
        far.visibility_range_begin=float(preset[0])
        far.visibility_range_end=float(preset[1])
        var visible_count:=maxi(1,int(ceil(near.multimesh.instance_count*density)))
        near.multimesh.visible_instance_count=visible_count
        far.multimesh.visible_instance_count=visible_count
    woodland.set_lod_ranges(float(preset[2]),float(preset[3]))
    for node in terrain_detail.batches:
        node.visibility_range_end=float(preset[4])
    for node in river_detail.batches:
        node.visibility_range_end=float(preset[5])
    for node in alpine_detail.batches:
        node.visibility_range_end=float(preset[6])
        node.multimesh.visible_instance_count=maxi(1,int(ceil(node.multimesh.instance_count*density)))
    terrain_material.set_shader_parameter("detail_range",float(preset[8]))
    stone_material.set_shader_parameter("detail_range",float(preset[8])*0.69)
    river_material.set_shader_parameter("fine_water",graphics_profile>0)
    if is_instance_valid(clock_label):
        set_world_hour(world_hour)

func set_quality_shadows(enabled: bool) -> void:
    quality_shadows=enabled
    set_world_hour(world_hour)
    if not enabled:
        refresh_projected_shadows(true)

# Fictional local time, not a real latitude/date astronomical model.
# Positive X is east; the light and both shaders share the same solar direction.
func set_world_hour(hour: float) -> void:
    world_hour = fposmod(hour,24.0)
    var phase := (world_hour-6.0)*TAU/24.0
    solar_direction = Vector3(cos(phase),sin(phase)*0.82,-0.44).normalized()
    var elevation := solar_direction.y
    # Indirect sky light begins before the solar disc rises. Keep direct sunlight separate.
    daylight = smoothstep(-0.20,0.13,elevation)
    var direct := smoothstep(-0.015,0.22,elevation)
    var warmth := (1.0-smoothstep(0.04,0.48,elevation))*smoothstep(-0.19,-0.02,elevation)
    var solar_color := Color(1.0,0.97,0.90).lerp(Color(1.0,0.68,0.40),warmth)
    sun_light.look_at(sun_light.global_position-solar_direction,Vector3.UP)
    sun_light.light_color = solar_color
    var cloud_cover := weather_state.x
    var precipitation := weather_state.y
    snow_fraction = 1.0-smoothstep(-1.0,2.0,season_state.w)
    var rain := precipitation*(1.0-snow_fraction)
    var mist := weather_state.z
    var wind := weather_state.w
    var filtered_direct := direct*(1.0-0.82*cloud_cover)
    direct_sun = filtered_direct
    sun_light.light_energy = 1.34*filtered_direct
    sun_light.shadow_enabled = quality_shadows and filtered_direct>0.08
    var solar_mask := 0.0 if quality_shadows else smoothstep(0.035,0.22,elevation)*filtered_direct*1.0
    cloud_shadow_strength = filtered_direct*0.74
    cloud_phase_offset=Vector2(sin(world_hour*TAU/24.0),cos(world_hour*TAU/24.0))*0.30
    for material in [terrain_material,backdrop_material,grass_material,river_material,sky_material,stone_material]:
        material.set_shader_parameter("cloud_offset",cloud_phase_offset)
        material.set_shader_parameter("cloud_cover",cloud_cover)
        material.set_shader_parameter("cloud_strength",cloud_shadow_strength)
        material.set_shader_parameter("sun_direction",solar_direction)
    for material in [terrain_material,grass_material]:
        material.set_shader_parameter("solar_shadow_strength",solar_mask)
    var sky_horizon := Color(0.68,0.78,0.88).lerp(Color(0.89,0.64,0.45),warmth*0.62)
    var fog := Color(0.042,0.065,0.12).lerp(sky_horizon,daylight)
    var grey_sky := Color(0.045,0.055,0.08).lerp(Color(0.64,0.69,0.72),daylight)
    fog = fog.lerp(grey_sky,clampf(cloud_cover*0.75+mist*0.25,0.0,1.0))
    var sky_fill := Color(0.74,0.84,0.98).lerp(Color(0.78,0.81,0.92),warmth)
    scene_environment.ambient_light_color = Color(0.47,0.59,0.85).lerp(sky_fill,daylight)
    # Readable twilight terrain without turning night into daytime.
    scene_environment.ambient_light_energy = lerpf(0.13,0.46,daylight)+0.18*warmth*daylight
    scene_environment.fog_light_color = fog
    scene_environment.fog_density = lerpf(0.00036,0.00048,daylight)+0.00010*warmth+mist*0.010+precipitation*0.0018
    sky_material.set_shader_parameter("sun_direction",solar_direction)
    sky_material.set_shader_parameter("daylight",daylight)
    sky_material.set_shader_parameter("twilight",warmth)
    sky_material.set_shader_parameter("cloud_cover",cloud_cover)
    sky_material.set_shader_parameter("mist",mist)
    sky_material.set_shader_parameter("rain_amount",precipitation)
    river_material.set_shader_parameter("sun_direction",solar_direction)
    river_material.set_shader_parameter("daylight",daylight)
    river_material.set_shader_parameter("sun_strength",filtered_direct)
    river_material.set_shader_parameter("twilight",warmth)
    river_material.set_shader_parameter("rain_amount",rain)
    river_material.set_shader_parameter("wind_strength",wind)
    river_material.set_shader_parameter("reflection_tint",Vector3(fog.r,fog.g,fog.b))
    terrain_material.set_shader_parameter("weather_wetness",ground_wetness)
    stone_material.set_shader_parameter("weather_wetness",ground_wetness)
    stone_material.set_shader_parameter("snow_cover",snow_cover)
    backdrop_material.set_shader_parameter("weather_wetness",ground_wetness*0.6)
    grass_material.set_shader_parameter("wind_strength",wind)
    for material in [terrain_material,backdrop_material,grass_material]:
        material.set_shader_parameter("season_dryness",season_state.x)
        material.set_shader_parameter("snow_cover",snow_cover)
    river_material.set_shader_parameter("ice_cover",season_state.z)
    woodland.apply_season(season_state.x,snow_cover)
    wild_meadow.visible = snow_cover<0.42
    if is_instance_valid(rain_field):
        rain_field.set_conditions(precipitation,wind,snow_fraction)
    if is_instance_valid(clock_label):
        var mins := int(world_hour*60.0)%1440
        clock_label.text = "%02d:%02d  |  %s  |  %s%s  |  %s %.0f C  |  %s" % [mins/60,mins%60,"Time running" if clock_running else "Time paused","Snow" if weather_mode==2 and snow_fraction>0.5 else WEATHER_NAMES[weather_mode]," (auto)" if auto_weather else "",SEASON_NAMES[season_mode],season_state.w,"Quality shadows" if quality_shadows else "Projected shadows"]
        clock_label.text += "  |  "+GRAPHICS_NAMES[graphics_profile]

# Seasons are authored visual presets, not a meteorological or ice-physics model.
func set_season(mode: int,instant: bool=false) -> void:
    season_mode = clampi(mode,0,SEASON_PRESETS.size()-1)
    season_target = SEASON_PRESETS[season_mode]
    if instant:
        season_state = season_target
        snow_cover = season_state.y
        var liquid := smoothstep(-1.0,2.0,season_state.w)
        ground_wetness = weather_state.y*liquid
        set_world_hour(world_hour)

func advance_season(delta: float) -> void:
    season_accumulator += delta
    if season_accumulator<0.25:
        return
    var elapsed := season_accumulator
    season_accumulator = 0.0
    var previous := season_state
    var previous_snow := snow_cover
    season_state = season_state.lerp(season_target,1.0-exp(-elapsed*0.45))
    if season_state.distance_to(season_target)<0.001:
        season_state = season_target
    var falling_snow := weather_state.y*(1.0-smoothstep(-1.0,2.0,season_state.w))
    var target_snow := clampf(season_state.y+falling_snow*0.12,0.0,1.0)
    snow_cover = move_toward(snow_cover,target_snow,elapsed*(0.10 if target_snow>snow_cover else 0.055))
    if previous!=season_state or absf(previous_snow-snow_cover)>0.00001:
        set_world_hour(world_hour)

# Weather targets interpolate independently from the time-of-day clock.
func set_weather(mode: int, instant: bool=false) -> void:
    weather_mode = clampi(mode,0,WEATHER_PRESETS.size()-1)
    weather_target = WEATHER_PRESETS[weather_mode]
    auto_weather_elapsed = 0.0
    if instant:
        weather_state = weather_target
        ground_wetness = weather_state.y*smoothstep(-1.0,2.0,season_state.w)
        set_world_hour(world_hour)

func advance_weather(delta: float) -> void:
    if auto_weather:
        auto_weather_elapsed += delta
        if auto_weather_elapsed>=90.0:
            set_weather((weather_mode+1)%WEATHER_PRESETS.size())
    weather_accumulator += delta
    if weather_accumulator<0.25:
        return
    var elapsed := weather_accumulator
    weather_accumulator = 0.0
    var before := weather_state
    var old_wet := ground_wetness
    weather_state = weather_state.lerp(weather_target,1.0-exp(-elapsed*0.8))
    if weather_state.distance_to(weather_target)<0.001:
        weather_state = weather_target
    # Rain wets soil quickly, drying is intentionally slower.
    var liquid_target := weather_state.y*smoothstep(-1.0,2.0,season_state.w)
    var rate := 0.22 if liquid_target>ground_wetness else 0.035
    ground_wetness = move_toward(ground_wetness,liquid_target,elapsed*rate)
    if before!=weather_state or absf(old_wet-ground_wetness)>0.00001:
        set_world_hour(world_hour)

func advance_clock(delta: float) -> void:
    if not clock_running:
        return
    clock_accumulator += delta
    if clock_accumulator>=0.25:
        var elapsed := clock_accumulator
        clock_accumulator = 0.0
        set_world_hour(world_hour+elapsed/REAL_SECONDS_PER_HOUR)

func build_camera() -> void:
    camera = Camera3D.new()
    camera.name = "LandscapeCamera"
    camera.fov = 76.0
    camera.near = 0.15
    camera.far = 4200.0
    camera.position = Vector3(road_x(95.0)-1.0,0,95.0)
    camera.position.y = surface_height(camera.position.x,camera.position.z)+height_offset
    camera.rotation = Vector3(pitch,yaw,0)
    add_child(camera)
    camera.make_current()
    var ui := CanvasLayer.new()
    add_child(ui)
    var label := Label.new()
    label.position = Vector2(12,12)
    label.text = "REBORN 2.0  |  World Overhaul\nWASD: move   Arrows / RMB: look   Space: view height\n1: Dawn  2: Day  3: Sunset  4: Night  T: Pause time\n5: Clear  6: Cloudy  7: Rain  8: Fog  Y: Auto weather\nF1: Spring  F2: Summer  F3: Autumn  F4: Winter  L: Shadow mode\nF5: Low  F6: Balanced  F7: High"
    label.text += "\nFictional world | Poly Haven CC0 materials" if photo_ready else "\nFictional world | Procedural materials"
    label.visible = not ("--capture" in OS.get_cmdline_user_args())
    label.add_theme_color_override("font_shadow_color",Color(0,0,0,0.8))
    label.add_theme_constant_override("shadow_offset_x",2)
    label.add_theme_constant_override("shadow_offset_y",2)
    ui.add_child(label)
    clock_label = Label.new()
    clock_label.position = Vector2(12,158)
    clock_label.visible = label.visible
    clock_label.add_theme_color_override("font_shadow_color",Color.BLACK)
    ui.add_child(clock_label)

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
        elif event.keycode in [KEY_1,KEY_2,KEY_3,KEY_4]:
            var hours := {KEY_1:6.25,KEY_2:12.75,KEY_3:17.75,KEY_4:0.0}
            clock_accumulator = 0.0
            set_world_hour(float(hours[event.keycode]))
        elif event.keycode in [KEY_5,KEY_6,KEY_7,KEY_8]:
            auto_weather = false
            set_weather(int(event.keycode-KEY_5))
            set_world_hour(world_hour)
        elif event.keycode in [KEY_F1,KEY_F2,KEY_F3,KEY_F4]:
            set_season(int(event.keycode-KEY_F1))
            set_world_hour(world_hour)
        elif event.keycode in [KEY_F5,KEY_F6,KEY_F7]:
            set_graphics_profile(int(event.keycode-KEY_F5))
        elif event.keycode == KEY_Y:
            auto_weather = not auto_weather
            auto_weather_elapsed = 0.0
            set_world_hour(world_hour)
        elif event.keycode == KEY_T:
            clock_running = not clock_running
            clock_accumulator = 0.0
            set_world_hour(world_hour)
        elif event.keycode == KEY_L:
            set_quality_shadows(not quality_shadows)
        elif event.keycode == KEY_ESCAPE:
            mouse_look = false
            Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(delta: float) -> void:
    if not is_instance_valid(camera):
        return
    advance_clock(delta)
    advance_weather(delta)
    advance_season(delta)
    refresh_projected_shadows()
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
    camera.position.y = lerpf(camera.position.y,surface_height(camera.position.x,camera.position.z)+height_offset,minf(delta*8.0,1.0))
    if is_instance_valid(rain_field):
        rain_field.follow(camera.global_position)

