extends Node3D

const SurfaceProfile = preload("res://scripts/world/surfaces/surface_profile.gd")

func surface_at(x: float, z: float) -> int:
    return SurfaceProfile.classify(x, z)

const MAP_SIZE := 1000.0
const CHUNK_SIZE := 100.0
const CHUNK_COUNT := 10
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

func _ready() -> void:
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

    update_chunks(Vector3(
        road_center(-40.0), 0.0, -40.0
    ))

    print("TERRAIN V3 READY")
    print("Map: 1000 x 1000 meters")

func road_center(z: float) -> float:
    return (
        sin(z * 0.005) * 40.0
        + sin(z * 0.012) * 12.0
    )

func natural_height(x: float, z: float) -> float:
    return (
        mountains.get_noise_2d(x, z) * 35.0
        + hills.get_noise_2d(x, z) * 8.0
        + details.get_noise_2d(x, z) * 0.6
    )

func terrain_height(x: float, z: float) -> float:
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

    return lerpf(
        road_height,
        natural_height(x, z),
        smoothstep(4.0, 55.0, distance)
    )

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

    if Settings.values["performance_mode"]:
        distance = 150.0

    var radius := clampi(
        ceili(distance / CHUNK_SIZE), 1, 9
    )

    var quality := int(Settings.values["terrain_quality"])
    if Settings.values["performance_mode"]:
        quality = 0
    if center == previous_chunk and radius == previous_radius and quality == previous_quality:
        return

    previous_chunk = center
    previous_radius = radius
    previous_quality = quality

    var required: Dictionary = {}

    for z in range(center.y - radius, center.y + radius + 1):
        for x in range(center.x - radius, center.x + radius + 1):
            if x < 0 or x >= CHUNK_COUNT:
                continue

            if z < 0 or z >= CHUNK_COUNT:
                continue

            var key := Vector2i(x, z)
            required[key] = true

            if not chunks.has(key):
                chunks[key] = create_chunk(key)
            var ring := maxi(absi(x - center.x), absi(z - center.y))
            var body: StaticBody3D = chunks[key]
            var visual := body.get_node("TerrainVisual") as MeshInstance3D
            var resolution := RESOLUTION if ring <= 1 else (5 if quality <= 1 else 25)
            if int(visual.get_meta("resolution", 0)) != resolution:
                visual.mesh = build_mesh(key, resolution)
                visual.set_meta("resolution", resolution)

    for key in chunks.keys():
        if not required.has(key):
            chunks[key].queue_free()
            chunks.erase(key)

    print("Active chunks: ", chunks.size())
    var triangles := 0
    for body in chunks.values():
        var n: int = body.get_node("TerrainVisual").get_meta("resolution")
        triangles += n * n * 2
    print("Active visual triangles: ", triangles)

func create_chunk(key: Vector2i) -> StaticBody3D:
    var body := StaticBody3D.new()

    body.name = "Chunk_%d_%d" % [key.x, key.y]

    var origin_x := key.x * CHUNK_SIZE - MAP_SIZE * 0.5
    var origin_z := key.y * CHUNK_SIZE - MAP_SIZE * 0.5

    body.position = Vector3(origin_x, 0.0, origin_z)

    var mesh := build_mesh(key, RESOLUTION)

    var visual := MeshInstance3D.new()
    visual.name = "TerrainVisual"
    visual.set_meta("resolution", RESOLUTION)
    visual.mesh = mesh
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    body.add_child(visual)

    var collision := CollisionShape3D.new()
    collision.shape = mesh.create_trimesh_shape()
    body.add_child(collision)

    add_child(body)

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
            if resolution == RESOLUTION and (x == 0 or x == resolution or z == 0 or z == resolution):
                var along := lz if x == 0 or x == resolution else lx
                var lo := floorf(along / 20.0) * 20.0
                var hi := minf(lo + 20.0, CHUNK_SIZE)
                var t := (along - lo) / 20.0
                if x == 0 or x == resolution:
                    height = lerpf(terrain_height(wx, origin_z + lo), terrain_height(wx, origin_z + hi), t)
                else:
                    height = lerpf(terrain_height(origin_x + lo, wz), terrain_height(origin_x + hi, wz), t)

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

