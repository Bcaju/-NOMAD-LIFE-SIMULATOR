extends Node3D
# Small local rain field, one draw batch, no physics or particle collision.
const DROP_COUNT := 640
const RAIN_SHADER = preload("res://rain.gdshader")
var drops: MultiMeshInstance3D
var rain_material: ShaderMaterial
var active_amount := 0.0
var active_snow := 0.0

func build() -> void:
    var s := SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    for axis in [Vector3.RIGHT,Vector3.BACK]:
        var a: Vector3 = -axis*0.014
        var b: Vector3 = axis*0.014
        var c: Vector3 = a+Vector3.UP*0.29
        var d: Vector3 = b+Vector3.UP*0.29
        for p in [a,b,c,b,d,c]:
            s.add_vertex(p)
    var mesh := s.commit()
    var multi := MultiMesh.new()
    multi.transform_format = MultiMesh.TRANSFORM_3D
    multi.use_custom_data = true
    multi.mesh = mesh
    multi.instance_count = DROP_COUNT
    multi.custom_aabb = AABB(Vector3(-13,-9,-13),Vector3(26,18,26))
    var rng := RandomNumberGenerator.new()
    rng.seed = 76034
    for i in range(DROP_COUNT):
        multi.set_instance_transform(i,Transform3D.IDENTITY)
        multi.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
    rain_material = ShaderMaterial.new()
    rain_material.shader = RAIN_SHADER
    drops = MultiMeshInstance3D.new()
    drops.multimesh = multi
    drops.material_override = rain_material
    drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(drops)
    set_conditions(0.0,0.22)

func set_conditions(amount: float,wind: float,snow: float=0.0) -> void:
    active_amount = clampf(amount,0.0,1.0)
    active_snow = clampf(snow,0.0,1.0)
    rain_material.set_shader_parameter("snow_fraction",active_snow)
    rain_material.set_shader_parameter("rain_amount",active_amount)
    rain_material.set_shader_parameter("wind_strength",wind)
    drops.visible = active_amount>0.01
    drops.multimesh.visible_instance_count = int(ceil(DROP_COUNT*active_amount))

func follow(position_world: Vector3) -> void:
    global_position = position_world
