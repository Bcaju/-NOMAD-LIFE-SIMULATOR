extends Node3D

const SurfaceProfile = preload("res://scripts/world/surfaces/surface_profile.gd")

func surface_at(x: float, z: float) -> int:
    if trip_road and x >= -457 and x <= -26 and absf(z-trip_center(x)) <= 1.65:
        return 0
    return SurfaceProfile.classify(x, z)

const MAP_SIZE := 20000.0
const CHUNK_SIZE := 100.0
const CHUNK_COUNT := 200
const RESOLUTION := 25

var mountains := FastNoiseLite.new()
var hills := FastNoiseLite.new()
var details := FastNoiseLite.new()

var chunks: Dictionary = {}
var material: ShaderMaterial
var vehicle: Node3D
var previous_chunk := Vector2i(-999, -999)
var previous_radius := -1
var previous_quality := -1
var grass_material := ShaderMaterial.new()
var shared_rock := SphereMesh.new()
var shared_blade := PrismMesh.new()

var tuft:ArrayMesh
var khangai:RefCounted

# One shared, double-sided fan of tapered blades for all valley chunks.
func make_tuft() -> ArrayMesh:
    var st:=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in 12:
        var a:=i*2.39996
        var outwards:=Vector3(cos(a),0,sin(a))
        var root:=outwards*(.035+.024*i)
        var width:=Vector3(-outwards.z,0,outwards.x)*.032
        st.set_uv(Vector2(0,1))
        st.add_vertex(root-width-Vector3.UP*.065)
        st.add_vertex(root+width-Vector3.UP*.065)
        st.set_uv(Vector2(0,0))
        st.add_vertex(root+outwards*.14+Vector3.UP*(.23+.12*cos(3.*a)))
    st.generate_normals()
    var mat:=ShaderMaterial.new()
    var shader:=Shader.new()
    shader.code="""shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
varying float warmth;
void vertex(){
    vec2 p=MODEL_MATRIX[3].xz;
    warmth=.5+.5*sin(dot(p,vec2(.42,.27)));
    float gust=sin(TIME*1.65+dot(p,vec2(.18,.32)));
    VERTEX.x+=max(VERTEX.y,0.)*(.15+.24*gust);
    NORMAL=vec3(0.,1.,0.);
}
void fragment(){
    vec3 tip=mix(vec3(.29,.43,.105),vec3(.62,.54,.22),warmth);
    ALBEDO=mix(tip,vec3(.075,.119,.032),UV.y);
}"""
    mat.shader=shader
    st.set_material(mat)
    return st.commit()

# Leave the track, crossing, service yard and lake shores at their original grades.
func valley_rise(x:float,z:float) -> float:
    if x< -820 or x> -40 or absf(z)>500: return 0.
    var lateral:=absf(z-trip_center(x))
    var mask:=smoothstep(46.,175.,lateral)*(1.-smoothstep(330.,500.,absf(z)))
    mask*=smoothstep(40.,155.,-x)*(1.-smoothstep(570.,820.,-x))
    mask*=smoothstep(22.,86.,absf(x+360.-12.*sin(z*.015)))
    mask*=smoothstep(48.,100.,Vector2(x+120,z-220).length())
    if mask<=0.: return 0.
    var fold:=hills.get_noise_2d(x*.75,z*.52)
    var crest:=1.-absf(mountains.get_noise_2d(x*1.7+fold*55.,z*2.))
    return mask*(19.+36.*crest*crest+fold*12.)

var ford_water:ShaderMaterial
var trip_road:=false
func _ready() -> void:
    trip_road=get_tree().get_meta("showroom_launch",{}).get("kind","")=="ikhtamir"
    if trip_road: tuft=make_tuft()
    if trip_road: khangai=preload("res://scripts/world/terrain/khangai.gd").new()
    SurfaceProfile.Roads.build()
    # Cache the grade at both ends. A shared junction has one elevation.
    for edge in SurfaceProfile.Roads.links:
        grades.append(Vector2(base_height(edge.x,edge.y),base_height(edge.z,edge.w)))
    build_atlas_index()
    var sway := Shader.new()
    sway.code = """shader_type spatial;
    render_mode diffuse_lambert, specular_disabled;
    void vertex(){
        VERTEX.x += max(0.0,VERTEX.y)*sin(TIME*2.1+MODEL_MATRIX[3].x)*0.4;
    }
    void fragment(){
        ALBEDO=mix(vec3(0.16,0.23,0.09),vec3(0.57,0.60,0.26),1.0-UV.y);
    }"""
    grass_material.shader = sway
    shared_rock.radial_segments=6
    shared_rock.rings=3
    shared_rock.material=StandardMaterial3D.new()
    shared_rock.material.albedo_color=Color(0.42,0.40,0.36)
    shared_blade.size=Vector3(0.22,0.35,0.18)
    shared_blade.material=grass_material
    mountains.seed = 2026
    mountains.frequency = 0.0025
    mountains.fractal_octaves = 2

    hills.seed = 2027
    hills.frequency = 0.008
    hills.fractal_octaves = 2

    details.seed = 2028
    details.frequency = 0.045
    details.fractal_octaves = 2

    material = ShaderMaterial.new()
    material.shader = preload(
        "res://assets/textures/terrain/steppe.gdshader"
    )

    # One mipmapped tile shared by the ground and all visible river chunks.
    var grain:=FastNoiseLite.new()
    grain.seed=1180
    grain.frequency=0.069
    grain.fractal_octaves=4
    var tile:=grain.get_seamless_image(256,256)
    tile.generate_mipmaps()
    var grain_map:=ImageTexture.create_from_image(tile)
    material.set_shader_parameter("grain_map",grain_map)
    if trip_road:
        ford_water=ShaderMaterial.new()
        ford_water.shader=preload("res://assets/textures/terrain/ford.gdshader")
        ford_water.set_shader_parameter("grain_map",grain_map)
    material.set_shader_parameter("autumn_trip",trip_road)
    material.set_shader_parameter("soum_links",SurfaceProfile.Roads.texture)
    material.set_shader_parameter("link_stride",SurfaceProfile.Roads.stride)
    material.set_shader_parameter("waterways",ImageTexture.create_from_image(SurfaceProfile.Geo.paths))
    update_chunks(Vector3(
        road_center(-40.0), 0.0, -40.0
    ))

    print("TERRAIN V3 READY")
    print("Map: 20000 x 26000 meters")

func road_center(z: float) -> float:
    return (
        sin(z * 0.005) * 40.0
        + sin(z * 0.012) * 12.0
    )

func natural_height(x: float, z: float) -> float:
    var mass:=mountains.get_noise_2d(x,z)
    var fold:=hills.get_noise_2d(x,z)
    var relief:=smoothstep(85.,230.,absf(x))*smoothstep(.1,.62,mass)
    var height:=mass*35.+fold*8.+details.get_noise_2d(x,z)*.6+relief*16.
    if relief>0.:
        # Broad ridges with secondary spurs. Same field drives collision and visuals.
        var ridge:=1.-absf(hills.get_noise_2d(x*1.9+fold*46.,z*1.35))
        var spur:=1.-absf(hills.get_noise_2d(z*3.1,x*2.6))
        height+=relief*(ridge*ridge*(10.+spur*6.)-3.)
    return height

var grades:=PackedVector2Array()

func terrain_height(x:float,z:float) -> float:
    var base:=base_height(x,z)
    var blend:=smoothstep(460,620,maxf(absf(x),absf(z)))
    if blend==0 or grades.is_empty(): return base
    var p:=Vector2(x,z)
    var key:=SurfaceProfile.Roads.tile(p)
    if not SurfaceProfile.Roads.tiles.has(key): return base
    var weight:=0.0
    var total:=0.0
    var nearest:=24.0
    for id in SurfaceProfile.Roads.tiles[key]:
        var edge:Vector4=SurfaceProfile.Roads.links[id]
        var a:=Vector2(edge.x,edge.y)
        var ab:=Vector2(edge.z,edge.w)-a
        var t:=clampf((p-a).dot(ab)/ab.length_squared(),0,1)
        var gap:=p.distance_to(a+ab*t)
        if gap>=24: continue
        var factor:=1.0-smoothstep(5,24,gap)
        weight+=factor
        total+=lerpf(grades[id].x,grades[id].y,t)*factor
        nearest=minf(nearest,gap)
    if weight<=0: return base
    return lerpf(base,total/weight,blend*(1.0-smoothstep(6,24,nearest)))

func base_height(x: float, z: float) -> float:
    var center := road_center(z)
    var distance := SurfaceProfile.road_distance(x, z)
    if z >= -120.0 and z <= 230.0:
        var branch := center + 65.0 * sin((z + 120.0) * 0.009)
        if absf(x - branch) < absf(x - center):
            center = branch

    var road_height := (
        mountains.get_noise_2d(center, z) * 35.0
        + hills.get_noise_2d(center, z) * 4.0
    )

    var rise:=valley_rise(x,z) if trip_road else 0.
    var height := lerpf(road_height, natural_height(x, z)+rise, smoothstep(4.0, 55.0, distance))
    var lake_distance := Vector2(x + 120.0, z - 220.0).length()
    height = lerpf(-4.0, height, smoothstep(22.0, 48.0, lake_distance))
    if z >= -400.0 and z <= 400.0:
        var river_x := -360.0 + 12.0 * sin(z * 0.015)
        var bed := lerpf(-4.15,-5.0,smoothstep(4,16,absf(z-90)))
        height = lerpf(bed, height, smoothstep(4.0, 18.0, absf(x - river_x)))
    # Grade the embankments too. A short blend here used to leave a cliff at each end.
    var approach:=maxf(0.,absf(x+360.)-18.)
    if approach<155. and absf(z)<31.:
        var weight:=(1.-smoothstep(5.,31.,absf(z)))*(1.-smoothstep(75.,155.,approach))
        var roadbed:=-2.49-.082*approach*smoothstep(0.,24.,approach)
        height=lerpf(height,roadbed,weight)
    height += 135.0 * smoothstep(2650.0, 3600.0, -z) * (1.0 - smoothstep(3700.0, 4750.0, -z))
    # A winding seasonal wash east of the northern pass, clear of the road.
    if z < -3150 and z > -3980 and x > 85 and x < 360:
        var channel:=205.0+sin(z*0.014)*43.0
        var banks:=1.0-smoothstep(4,32,absf(x-channel))
        height-=5.8*banks*smoothstep(3150,3250,-z)*(1.0-smoothstep(3880,3980,-z))
    # A level service yard, eased into the hills outside the marked bays.
    var edge := maxf(absf(x-20)-20,maxf(-z-116,z+56))
    edge=minf(edge,maxf(maxf(22-x,x-100),maxf(-z-148,z+48)))
    if edge < 25:
        var grade := mountains.get_noise_2d(20,-80)*35.0 + hills.get_noise_2d(20,-80)*4.0
        height = lerpf(grade,height,smoothstep(0,25,edge))
    if x<0 and x> -34 and absf(z+76)<12:
        var grade := mountains.get_noise_2d(20,-80)*35.0 + hills.get_noise_2d(20,-80)*4.0
        height=lerpf(height,grade,smoothstep(-26,0,x)*(1-smoothstep(3,12,absf(z+76))))
    # Ease the spawn into a level stopping area without moving old saves.
    var start_distance := Vector2(x+13.5,z+40).length()
    if start_distance<30:
        var start_x := road_center(-40)
        var start_grade := mountains.get_noise_2d(start_x,-40)*35.0+hills.get_noise_2d(start_x,-40)*4.0
        height = lerpf(start_grade,height,smoothstep(12,30,start_distance))
    # Flat ground for the valley camp, with a smooth join to the trunk road.
    var valley:=Vector2(x-24,z-14905).length()
    if valley<86:
        var grade:=mountains.get_noise_2d(24,14905)*35.0+hills.get_noise_2d(24,14905)*4.0
        height=lerpf(grade,height,smoothstep(31,86,valley))
    if z>10000:
        height+=smoothstep(10000,10500,z)*smoothstep(85,350,absf(x))*maxf(0.0,0.52+mountains.get_noise_2d(x,z))*110
    # Grade both approaches only in the isolated trip. Keep the wet riverbed.
    if trip_road and x < 0 and x > -520:
        var track:=trip_center(x)
        var blend:=smoothstep(0,8,-x)*(1-smoothstep(480,520,-x))
        var grade:=-4.15+minf(7.0,maxf(0,absf(x+348)-5)*0.115)
        if x > -240:
            var start:=mountains.get_noise_2d(20,-80)*35.+hills.get_noise_2d(20,-80)*4.
            grade=lerpf(start,grade,smoothstep(26,240,-x))
        grade+=trail_relief(x,z-track)
        height=lerpf(height,grade,blend*(1-smoothstep(10,32,absf(z-track))))
    return SurfaceProfile.Geo.height(x,z,height)

func _process(_delta: float) -> void:
    if not is_instance_valid(vehicle):
        var scene := get_tree().current_scene

        if scene != null:
            vehicle = scene.get_node_or_null("UAZ") as Node3D

    if is_instance_valid(vehicle):
        update_chunks(vehicle.global_position)

func get_chunk_position(pos: Vector3) -> Vector2i:
    return Vector2i(
        floori((pos.x + MAP_SIZE * 0.5) / CHUNK_SIZE),
        floori((pos.z + MAP_SIZE * 0.5) / CHUNK_SIZE)
    )

func update_chunks(pos: Vector3) -> void:
    var center := get_chunk_position(pos)

    var distance := float(
        Settings.values["render_distance"]
    )

    if OS.has_feature("mobile"): distance=minf(distance,360.0)
    if Settings.values["performance_mode"]:
        distance = 100.0

    var radius := clampi(
        ceili(distance / CHUNK_SIZE), 1, 9
    )

    var quality := int(Settings.values["terrain_quality"])
    if Settings.values["performance_mode"]:
        quality = 0
    if center == previous_chunk and radius == previous_radius and quality == previous_quality:
        return

    if previous_quality!=quality and (previous_quality==0 or quality==0):
        for previous in chunks.values(): previous.queue_free()
        chunks.clear()
    previous_chunk = center
    previous_radius = radius
    previous_quality = quality

    var required: Dictionary = {}

    for z in range(center.y - radius, center.y + radius + 1):
        for x in range(center.x - radius, center.x + radius + 1):
            if x < 0 or x >= CHUNK_COUNT:
                continue

            if z < 0 or z >= CHUNK_COUNT+60:
                continue

            var key := Vector2i(x, z)
            required[key] = true

            var ring := maxi(absi(x - center.x), absi(z - center.y))
            var resolution := RESOLUTION if ring <= 1 else (5 if quality <= 1 else 25)
            # Keep the two banks of the z=100 mesh seam at the same sample spacing.
            if key.x==96 and (key.y in [99,100] or (trip_road and key.y==101)): resolution=RESOLUTION
            if not chunks.has(key):
                chunks[key] = create_chunk(key, resolution)
            var body: StaticBody3D = chunks[key]
            var visual := body.get_node("TerrainVisual") as MeshInstance3D
            if int(visual.get_meta("resolution", 0)) != resolution:
                visual.mesh = build_mesh(key, resolution)
                visual.set_meta("resolution", resolution)
                # Promote the collision surface before the player reaches this tile.
                body.get_node("Ground").shape = visual.mesh.create_trimesh_shape()

    for key in chunks.keys():
        if not required.has(key):
            chunks[key].queue_free()
            chunks.erase(key)

    if not OS.is_debug_build(): return
    print("Active chunks: ", chunks.size())
    var triangles := 0
    for body in chunks.values():
        var n: int = body.get_node("TerrainVisual").get_meta("resolution")
        triangles += n * n * 2
    print("Active visual triangles: ", triangles)

func create_chunk(key: Vector2i, resolution: int) -> StaticBody3D:
    var body := StaticBody3D.new()

    body.name = "Chunk_%d_%d" % [key.x, key.y]

    var origin_x := key.x * CHUNK_SIZE - MAP_SIZE * 0.5
    var origin_z := key.y * CHUNK_SIZE - MAP_SIZE * 0.5

    body.position = Vector3(origin_x, 0.0, origin_z)

    var mesh := build_mesh(key, resolution)

    var visual := MeshInstance3D.new()
    visual.name = "TerrainVisual"
    visual.set_meta("resolution", resolution)
    visual.mesh = mesh
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    body.add_child(visual)

    var collision := CollisionShape3D.new()
    collision.name = "Ground"
    collision.shape = mesh.create_trimesh_shape()
    body.add_child(collision)

    add_child(body)
    add_wayposts(body,key)
    preload("res://scripts/world/terrain/roadside.gd").build(self,body,key)
    if trip_road: khangai.scatter(self,body,key.x*1009+key.y,Settings.values.performance_mode or OS.has_feature("mobile"))
    if trip_road or not Settings.values.performance_mode: add_river(body,key-Vector2i(95,95))
    if not Settings.values.performance_mode: decorate_chunk(body, key)

    return body

func build_mesh(key: Vector2i, resolution: int) -> ArrayMesh:
    var origin_x := key.x * CHUNK_SIZE - MAP_SIZE * 0.5
    var origin_z := key.y * CHUNK_SIZE - MAP_SIZE * 0.5
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    var step := CHUNK_SIZE / float(resolution)

    for z in range(resolution + 1):
        for x in range(resolution + 1):
            var lx := x * step
            var lz := z * step

            var wx := origin_x + lx
            var wz := origin_z + lz

            var height := terrain_height(wx, wz)
            # Match fine-grid edges to coarse-grid interpolation to avoid LOD cracks.
            var ford_edge:=trip_road and key.x==96 and is_equal_approx(wz,100.) and absf(wx+348.)<16.
            var deck_edge:=key.x==96 and is_zero_approx(wz) and wx> -400. and wx< -300.
            if not ford_edge and not deck_edge and resolution == RESOLUTION and (x == 0 or x == resolution or z == 0 or z == resolution):
                var along := lz if x == 0 or x == resolution else lx
                var lo := floorf(along / 20.0) * 20.0
                var hi := minf(lo + 20.0, CHUNK_SIZE)
                var t := (along - lo) / 20.0
                if x == 0 or x == resolution:
                    height = lerpf(terrain_height(wx, origin_z + lo), terrain_height(wx, origin_z + hi), t)
                else:
                    height = lerpf(terrain_height(origin_x + lo, wz), terrain_height(origin_x + hi, wz), t)

            # The road query returns deck level for spawning. The mesh under
            # the separate bridge collider follows the channel instead.
            if absf(wz)<31. and absf(wx+360.)<22.:
                var bank:=absf(wx+360.-12.*sin(wz*.015))
                height=lerpf(height,-5.,(1.-smoothstep(5.,10.,bank))*(1.-smoothstep(22.,31.,absf(wz))))
            var normal := Vector3(
                terrain_height(wx - 0.5, wz)
                - terrain_height(wx + 0.5, wz),
                1.0,
                terrain_height(wx, wz - 0.5)
                - terrain_height(wx, wz + 0.5)
            ).normalized()

            surface.set_normal(normal)

            surface.add_vertex(
                Vector3(lx, height, lz)
            )

    for z in range(resolution):
        for x in range(resolution):
            var a := z * (resolution + 1) + x
            var b := a + 1
            var c := a + resolution + 1
            var d := c + 1

            surface.add_index(a)
            surface.add_index(b)
            surface.add_index(c)

            surface.add_index(b)
            surface.add_index(d)
            surface.add_index(c)

    return surface.commit()


func decorate_chunk(body: StaticBody3D, key: Vector2i) -> void:
    var rng := RandomNumberGenerator.new()
    key -= Vector2i(95, 95)
    rng.seed = 2026 + key.x * 101 + key.y
    var origin := body.position
    var rocks := MultiMesh.new()
    rocks.transform_format = MultiMesh.TRANSFORM_3D
    rocks.mesh=shared_rock
    var transforms: Array[Transform3D] = []
    for i in range(12):
        var x := rng.randf_range(5.0, 95.0)
        var z := rng.randf_range(5.0, 95.0)
        var wx := origin.x + x
        var wz := origin.z + z
        if trip_road and -465<wx and wx< -26 and absf(wz-trip_center(wx))<4: continue
        if wx>20 and wx<100 and wz> -148 and wz< -48: continue
        if SurfaceProfile.road_distance(wx, wz) < 8.0 or SurfaceProfile.paved(wx,wz):
            continue
        var size := rng.randf_range(0.3, 1.1)
        transforms.append(Transform3D(Basis(Vector3.UP, fmod(x+z,TAU)).scaled(Vector3(size*1.36, size * (0.42+0.28*absf(sin(z))), size*0.82)), Vector3(x, terrain_height(wx, wz), z)))
    rocks.instance_count = transforms.size()
    for i in range(transforms.size()):
        rocks.set_instance_transform(i, transforms[i])
    var scatter := MultiMeshInstance3D.new()
    scatter.multimesh = rocks
    scatter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    scatter.visibility_range_end = 120.0
    body.add_child(scatter)
    var grass := MultiMesh.new()
    grass.transform_format = MultiMesh.TRANSFORM_3D
    grass.mesh=tuft if trip_road else shared_blade
    var plants: Array[Transform3D] = []
    var samples:int=12 if OS.has_feature("mobile") else [36,74,135,216][Settings.values.quality]
    if trip_road: samples=64 if OS.has_feature("mobile") else samples*2
    for i in range(samples):
        var x := rng.randf_range(4.0, 96.0)
        var z := rng.randf_range(4.0, 96.0)
        if trip_road:
            if absf(origin.x+x+360.-12.*sin((origin.z+z)*.015))<7: continue
            if Vector2(origin.x+x+120,origin.z+z-220).length()<28: continue
        if surface_at(origin.x + x, origin.z + z) != 1:
            continue
        plants.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*rng.randf_range(0.7,1.45)), Vector3(x, terrain_height(origin.x + x, origin.z + z) + (0.0 if trip_road else 0.12), z)))
    # Sparse verge bands share the same draw call as open pasture.
    if trip_road and origin.x>=-500 and origin.x<0 and absf(origin.z)<=200:
        var spacing:=3 if OS.has_feature("mobile") else 1
        for i in range(0,100,spacing):
            var x:=i+rng.randf_range(.1,.9)
            var wx:=origin.x+x
            if wx< -450 or wx> -37: continue
            for side in [-1.,1.]:
                var wz:float=trip_center(wx)+side*rng.randf_range(2.15,4.7)
                if wz<origin.z or wz>=origin.z+100: continue
                if absf(wx+360.-12.*sin(wz*.015))<9 or SurfaceProfile.paved(wx,wz): continue
                var basis:=Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*rng.randf_range(.8,1.5))
                plants.append(Transform3D(basis,Vector3(x,terrain_height(wx,wz),wz-origin.z)))
                if not OS.has_feature("mobile") and not Settings.values.performance_mode:
                    # Wind-swept clumps on the outer edge, never towards the wheel track.
                    for j in 2:
                        var dz:float=side*(.23+.29*j)
                        if wz+dz<origin.z or wz+dz>=origin.z+100 or SurfaceProfile.paved(wx,wz+dz): continue
                        if absf(wx+360.-12.*sin((wz+dz)*.015))<9: continue
                        var tuft_pos:=Vector3(x,terrain_height(wx,wz+dz),wz+dz-origin.z)
                        plants.append(Transform3D(basis.rotated(Vector3.UP,2.4+j).scaled(Vector3.ONE*(.68+j*.21)),tuft_pos))
    grass.instance_count = plants.size()
    for i in range(plants.size()):
        grass.set_instance_transform(i, plants[i])
    var vegetation := MultiMeshInstance3D.new()
    vegetation.multimesh = grass
    vegetation.visibility_range_end = 70.0
    vegetation.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    body.add_child(vegetation)
    if key == Vector2i(3, 7):
        var lake := CylinderMesh.new()
        lake.top_radius = 23.0
        lake.bottom_radius = 23.0
        lake.height = 0.1
        lake.radial_segments = 32
        add_landmark(body, lake, Vector3(80.0, -2.8, 20.0), Color(0.19, 0.40, 0.48))
    if key == Vector2i(6, 5):
        var x := 50.0
        var z := 50.0
        var base := Vector3(x, terrain_height(origin.x + x, origin.z + z), z)
        var wall := CylinderMesh.new()
        wall.top_radius = 3.0
        wall.bottom_radius = 3.0
        wall.height = 1.8
        wall.radial_segments = 16
        add_landmark(body, wall, base + Vector3.UP * 0.9, Color(0.88, 0.84, 0.73))
        var roof := CylinderMesh.new()
        roof.top_radius = 0.45
        roof.bottom_radius = 3.1
        roof.height = 1.2
        roof.radial_segments = 16
        add_landmark(body, roof, base + Vector3.UP * 2.4, Color(0.92, 0.89, 0.80))
        var door := BoxMesh.new()
        door.size = Vector3(0.9, 1.5, 0.15)
        add_landmark(body, door, base + Vector3(0, 0.75, 3.0), Color(0.55, 0.23, 0.09))
        for i in range(7):
            var post := BoxMesh.new()
            post.size = Vector3(0.16, 1.1, 0.16)
            var px := x + float(i) * 2.0 - 6.0
            var pz := z + 8.0
            add_landmark(body, post, Vector3(px, terrain_height(origin.x + px, origin.z + pz) + 0.55, pz), Color(0.38, 0.25, 0.14))

func add_landmark(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color) -> void:
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.material_override = mat
    visual.position = pos
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(visual)

const Atlas=preload("res://scripts/frontier/atlas.gd")
var window_glass:=StandardMaterial3D.new()
var sites_by_chunk:={}

func build_atlas_index() -> void:
    for region in Atlas.DATA:
        for place in Atlas.DATA[region][1]:
            var p:=Atlas.locate(place)
            var key:=get_chunk_position(Vector3(p.x,0,p.y))
            if not sites_by_chunk.has(key): sites_by_chunk[key]=[]
            sites_by_chunk[key].append([region,place[0],p])

# Broad rolls sampled by the same 4 m grid for visuals and collision.
func trail_relief(x:float,side:float) -> float:
    var weight:=smoothstep(40.,64.,-x)*(1.-smoothstep(308.,326.,-x))*(1.-smoothstep(3.,9.,absf(side)))
    if weight==0.: return 0.
    return weight*(.077*sin(.36*x+.21*side)+.043*sin(.61*x-.27*side))

# Keep the wet patches aligned with steppe.gdshader.
func rut_water(x:float,z:float) -> float:
    if not trip_road or x<=-457 or x>=-26: return 0.
    var side:=z-trip_center(x)
    var gap:=absf(absf(side)-.81+.08*sin(.57*x))
    if gap>=.44 or SurfaceProfile.paved(x,z): return 0.
    return (1.-smoothstep(.08,.44,gap))*smoothstep(.16,.62,sin(x*.39+signf(side)*.9)+.28*sin(x*.81))

func trip_center(x:float) -> float:
    if x > -240:
        var t:=clampf((-x-26.)/214.,0.,1.)
        return -76.+122.8*smoothstep(0.,1.,t)+96.3*t*t*(t-1.)+5.*sin(TAU*t)*sin(PI*t)
    return 90.0 + maxf(0,-x-348)*0.18 - maxf(0,x+336)*0.45

func show_waypost(p:Vector2) -> bool:
    if not trip_road: return true
    var x:=clampf(p.x,-457.,-26.)
    return Vector2(x,trip_center(x)).distance_to(p)>220.

func add_wayposts(body:StaticBody3D,key:Vector2i) -> void:
    if not sites_by_chunk.has(key): return
    for site in sites_by_chunk[key]:
        var p:Vector2=site[2]
        var local:=Vector3(p.x,terrain_height(p.x,p.y),p.y)-body.position
        # The standalone valley overlays the national map. Keep unrelated
        # province labels out of sight of the route without removing houses.
        if show_waypost(p):
            var signboard:=Label3D.new()
            signboard.text=site[0]+"\n"+site[1]
            signboard.billboard=BaseMaterial3D.BILLBOARD_ENABLED
            signboard.position=local+Vector3.UP*4
            signboard.pixel_size=0.023
            signboard.font_size=32
            signboard.outline_size=10
            signboard.visibility_range_end=160
            body.add_child(signboard)
        var seed_value:int=absi(str(site[0],site[1]).hash())
        var town:bool=site[0]=="Улаанбаатар"
        var count:=4 if Settings.values.performance_mode else (8 if town else 4+seed_value%3)
        for i in count:
            var q:=p+Vector2(17 if i%2 else -17,13*(floori(i/2.0)-1)+seed_value%5)
            if trip_road and -475<q.x and q.x< -25 and absf(q.y-trip_center(q.x))<13: continue
            if SurfaceProfile.Roads.near(q,10): continue
            if SurfaceProfile.road_distance(q.x,q.y)<12 or SurfaceProfile.paved(q.x,q.y): continue
            var floor_y:=terrain_height(q.x,q.y)
            if SurfaceProfile.water_depth(Vector3(q.x,floor_y,q.y))>0: continue
            var house:=Vector3(q.x,floor_y,q.y)-body.position
            var base:=BoxMesh.new()
            var levels:=1+((seed_value+i)%4 if town else int(i==0))
            var extra:=3.0*(levels-1)
            base.size=Vector3(7,5+extra,6)
            var palette:=[Color("#d1b990"),Color("#e1dcca"),Color("#b77956"),Color("#96aeb1")]
            add_landmark(body,base,house+Vector3.UP*(0.6+extra/2),palette[(seed_value+i)%4])
            var solid:=CollisionShape3D.new()
            solid.shape=BoxShape3D.new()
            solid.shape.size=base.size
            solid.position=house+Vector3.UP*(0.6+extra/2)
            body.add_child(solid)
            var roof:=PrismMesh.new()
            roof.size=Vector3(7.6,1.95,6.5)
            add_landmark(body,roof,house+Vector3.UP*(4+extra),Color("#804130") if i%2 else Color("#29576a"))
            var door:=BoxMesh.new()
            door.size=Vector3(1.1,2.5,0.2)
            add_landmark(body,door,house+Vector3(0,1,3),Color("#453428"))
            if i<3:
                var plaque:=Label3D.new()
                plaque.text=["СУРГУУЛЬ","ЭМНЭЛЭГ","ДЭЛГҮҮР"][i]
                plaque.position=house+Vector3(0,2.78,3.12)
                plaque.pixel_size=0.014
                plaque.visibility_range_end=85
                body.add_child(plaque)
            for level in levels:
                for side in [-2,2]:
                    var window:=BoxMesh.new()
                    window.size=Vector3(1.5,1.2,0.14)
                    add_landmark(body,window,house+Vector3(side,1.9+level*3,3),Color("#416078"))
                    body.get_child(-1).material_override=window_glass

func add_river(body:StaticBody3D,key:Vector2i) -> void:
    var origin:=body.position
    if key.x == 1 and key.y >= 1 and key.y <= 8:
        var strip := SurfaceTool.new()
        strip.begin(Mesh.PRIMITIVE_TRIANGLES)
        for i in range(10):
            var z0 := float(i) * 10.0
            var z1 := z0 + 10.0
            var x0 := -360.0 + 12.0 * sin((origin.z + z0) * 0.015) - origin.x
            var x1 := -360.0 + 12.0 * sin((origin.z + z1) * 0.015) - origin.x
            var a := Vector3(x0 - 4.0, -3.8, z0)
            var b := Vector3(x0 + 4.0, -3.8, z0)
            var c := Vector3(x1 - 4.0, -3.8, z1)
            var d := Vector3(x1 + 4.0, -3.8, z1)
            for point in [a, b, c, b, d, c]:
                strip.set_normal(Vector3.UP)
                strip.add_vertex(point)
        add_landmark(body, strip.commit(), Vector3.ZERO, Color(0.19, 0.40, 0.48))
        body.get_child(-1).name="RiverSurface"
        if trip_road:
            body.get_child(-1).material_override=ford_water
