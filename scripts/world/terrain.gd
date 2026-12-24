extends StaticBody3D

@export var terrain_size: float = 512.0
@export var resolution: int = 128
@export var height_scale: float = 32.0

var noise := FastNoiseLite.new()

func _ready() -> void:
    noise.seed = 2026
    noise.frequency = 0.009
    noise.fractal_octaves = 4
    generate_terrain()

func road_center(z: float) -> float:
    return sin(z * 0.015) * 12.0

func terrain_height(x: float, z: float) -> float:
    var hills := noise.get_noise_2d(x, z) * height_scale
    var distance := absf(x - road_center(z))
    var blend := smoothstep(3.0, 22.0, distance)
    return hills * lerpf(0.12, 1.0, blend)

func terrain_color(x: float, z: float) -> Color:
    var distance := absf(x - road_center(z))
    var variation := noise.get_noise_2d(x * 5.0, z * 5.0)

    var grass := Color(0.32, 0.42, 0.18)
    grass = grass.lightened(maxf(variation, 0.0) * 0.15)
    grass = grass.darkened(maxf(-variation, 0.0) * 0.2)

    var dirt := Color(0.48, 0.36, 0.23)
    return dirt.lerp(grass, smoothstep(2.5, 4.5, distance))

func generate_terrain() -> void:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    var step := terrain_size / float(resolution)
    var half := terrain_size * 0.5

    for z in range(resolution + 1):
        for x in range(resolution + 1):
            var px := x * step - half
            var pz := z * step - half

            surface.set_color(terrain_color(px, pz))
            surface.add_vertex(Vector3(
                px,
                terrain_height(px, pz),
                pz
            ))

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
    add_child(visual)

    var collision := CollisionShape3D.new()
    collision.shape = mesh.create_trimesh_shape()
    add_child(collision)

    print("Terrain generated successfully")
