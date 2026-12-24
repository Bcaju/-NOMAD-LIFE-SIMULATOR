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

func generate_terrain() -> void:
    var started := Time.get_ticks_msec()

    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    var step := terrain_size / float(resolution)
    var half := terrain_size * 0.5

    for z in range(resolution + 1):
        for x in range(resolution + 1):
            var px := x * step - half
            var pz := z * step - half

            surface.set_color(
                terrain_color(px, pz)
            )

            surface.add_vertex(
                Vector3(
                    px,
                    terrain_height(px, pz),
                    pz
                )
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

    surface.generate_normals()

    var mesh := surface.commit()

    var material := StandardMaterial3D.new()
    material.vertex_color_use_as_albedo = true
    material.roughness = 1.0

    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(visual)

    var collision := CollisionShape3D.new()
    collision.shape = mesh.create_trimesh_shape()
    add_child(collision)

    print("TERRAIN V2 READY")
    print("Map: ", terrain_size, " x ", terrain_size)
    print("Vertices: ", (resolution + 1) * (resolution + 1))
    print("Triangles: ", resolution * resolution * 2)
    print("Generation time: ", Time.get_ticks_msec() - started, " ms")
