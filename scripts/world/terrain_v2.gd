extends StaticBody3D

@export var terrain_size: float = 1000.0
@export var resolution: int = 200
@export var height_scale: float = 110.0

var mountains := FastNoiseLite.new()
var hills := FastNoiseLite.new()
var details := FastNoiseLite.new()

func _ready() -> void:
    mountains.seed = 2026
    mountains.frequency = 0.003
    mountains.fractal_octaves = 3

    hills.seed = 2027
    hills.frequency = 0.012
    hills.fractal_octaves = 3

    details.seed = 2028
    details.frequency = 0.08
    details.fractal_octaves = 2

    generate_terrain()

func road_center(z: float) -> float:
    return (
        sin(z * 0.006) * 55.0
        + sin(z * 0.018) * 18.0
    )

func natural_height(x: float, z: float) -> float:
    var mountain := (
        mountains.get_noise_2d(x, z)
        * height_scale
    )

    var hill := (
        hills.get_noise_2d(x, z) * 18.0
    )

    var detail := (
        details.get_noise_2d(x, z) * 1.5
    )

    return mountain + hill + detail

func terrain_height(x: float, z: float) -> float:
    var center := road_center(z)
    var distance := absf(x - center)

    var road_height := (
        mountains.get_noise_2d(center, z) * 20.0
        + sin(z * 0.009) * 3.0
    )

    var blend := smoothstep(
        5.0, 40.0, distance
    )

    return lerpf(
        road_height,
        natural_height(x, z),
        blend
    )

func terrain_color(x: float, z: float) -> Color:
    var height := terrain_height(x, z)
    var distance := absf(x - road_center(z))
    var variation := details.get_noise_2d(x, z)

    var grass := Color(0.34, 0.43, 0.20)
    var dry_grass := Color(0.49, 0.46, 0.27)
    var dark_grass := Color(0.23, 0.34, 0.15)
    var rock := Color(0.42, 0.40, 0.36)
    var dirt := Color(0.48, 0.37, 0.25)

    var color := grass.lerp(
        dry_grass,
        smoothstep(0.0, 0.7, variation)
    )

    color = color.lerp(
        dark_grass,
        smoothstep(0.0, 0.7, -variation)
    )

    color = color.lerp(
        rock,
        smoothstep(25.0, 65.0, height)
    )

    return dirt.lerp(
        color,
        smoothstep(3.0, 7.0, distance)
    )

var visual: MeshInstance3D
var terrain_material: StandardMaterial3D
var current_quality: int = -1

const QUALITY_LEVELS = [40, 60, 100, 150, 200]

func generate_terrain() -> void:
    var started := Time.get_ticks_msec()

    var collision_mesh := build_mesh(resolution)

    var collision := CollisionShape3D.new()
    collision.shape = collision_mesh.create_trimesh_shape()
    add_child(collision)

    terrain_material = StandardMaterial3D.new()
    terrain_material.vertex_color_use_as_albedo = true
    terrain_material.roughness = 1.0

    visual = MeshInstance3D.new()
    visual.material_override = terrain_material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(visual)

    apply_graphics_settings()
    Settings.changed.connect(apply_graphics_settings)

    print("TERRAIN V2 READY")
    print("Map: ", terrain_size, " x ", terrain_size)
    print("Collision triangles: ", resolution * resolution * 2)
    print("Generation time: ", Time.get_ticks_msec() - started, " ms")

func apply_graphics_settings() -> void:
    var quality := clampi(
        int(Settings.values["terrain_quality"]), 0, 4
    )

    if Settings.values["performance_mode"]:
        quality = 0

    if quality != current_quality:
        current_quality = quality

        var mesh_resolution: int = QUALITY_LEVELS[quality]
        visual.mesh = build_mesh(mesh_resolution)

        print("Terrain quality: ", quality)
        print("Visual triangles: ",
            mesh_resolution * mesh_resolution * 2)

    var filters = [
        BaseMaterial3D.TEXTURE_FILTER_NEAREST,
        BaseMaterial3D.TEXTURE_FILTER_LINEAR,
        BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    ]

    terrain_material.texture_filter = filters[
        clampi(int(Settings.values["texture_filter"]), 0, 2)
    ]

func build_mesh(mesh_resolution: int) -> ArrayMesh:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    var step := terrain_size / float(mesh_resolution)
    var half := terrain_size * 0.5

    for z in range(mesh_resolution + 1):
        for x in range(mesh_resolution + 1):
            var px := x * step - half
            var pz := z * step - half

            surface.set_color(terrain_color(px, pz))

            surface.add_vertex(Vector3(
                px,
                terrain_height(px, pz),
                pz
            ))

    for z in range(mesh_resolution):
        for x in range(mesh_resolution):
            var a := z * (mesh_resolution + 1) + x
            var b := a + 1
            var c := a + mesh_resolution + 1
            var d := c + 1

            surface.add_index(a)
            surface.add_index(b)
            surface.add_index(c)

            surface.add_index(b)
            surface.add_index(d)
            surface.add_index(c)

    surface.generate_normals()

    return surface.commit()
