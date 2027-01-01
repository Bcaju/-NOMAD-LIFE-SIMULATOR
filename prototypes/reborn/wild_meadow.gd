extends Node3D
# Original low-poly wild meadow accents, not botanical scans or a species inventory.
const MAX_FLOWERS := 520
const MAX_SEED_HEADS := 680
var flower_origins := PackedVector3Array()
var seed_origins := PackedVector3Array()

func tri(s: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
    for p in [a,b,c]:
        s.set_normal(Vector3.UP)
        s.set_color(tint)
        s.add_vertex(p)

func stem(s: SurfaceTool,height: float) -> void:
    var green := Color(0.36,0.48,0.19)
    for i in range(2):
        var a := float(i)*PI/2.0
        var d := Vector3(cos(a),0,sin(a))*0.005
        var tip := Vector3(0.022,height,0.008)
        tri(s,-d,d,tip,green)
    for i in range(2):
        var direction := Vector3(1.0 if i==0 else -0.6,0,0.5)
        var start := Vector3(0.006,height*(0.28+0.21*i),0)
        var end := start+direction*0.066+Vector3.UP*0.045
        tri(s,start,start+Vector3(0,0,0.019),end,green.lightened(0.10))

func flower_mesh(petal: Color) -> ArrayMesh:
    var s := SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    const H := 0.20
    stem(s,H)
    var center := Vector3(0.022,H,0.008)
    var disk := Color(0.77,0.57,0.19)
    for i in range(7):
        var a := TAU*float(i)/7.0
        var d := Vector3(cos(a),0,sin(a))
        var side := Vector3(-d.z,0,d.x)
        var inner := center+d*0.008
        var tip := center+d*0.035+Vector3.UP*0.012
        var left := center+d*0.022-side*0.011
        var right := center+d*0.022+side*0.011
        tri(s,inner,left,tip,petal.darkened(0.08))
        tri(s,inner,tip,right,petal)
        tri(s,center+Vector3.UP*0.004,inner,center+Vector3(cos(a+TAU/7.0)*0.008,0,sin(a+TAU/7.0)*0.008),disk)
    return finish(s)

func seed_mesh() -> ArrayMesh:
    var s := SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    const H := 0.29
    stem(s,H)
    for i in range(5):
        var y := H-0.075+0.015*float(i)
        var a := float(i)*2.4
        var d := Vector3(cos(a),0,sin(a))
        var side := Vector3(-d.z,0,d.x)
        var start := Vector3(0.022*y/H,y,0.008*y/H)
        var tip := start+d*0.028+Vector3.UP*0.029
        var color := Color(0.67,0.59,0.31).lightened(0.05*i)
        tri(s,start-side*0.006,start+side*0.006,tip,color)
    return finish(s)

func finish(s: SurfaceTool) -> ArrayMesh:
    var mesh := s.commit()
    var material := StandardMaterial3D.new()
    material.vertex_color_use_as_albedo = true
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    material.roughness = 1.0
    mesh.surface_set_material(0,material)
    return mesh

func place_batch(label: String, mesh: Mesh, transforms: Array[Transform3D]) -> void:
    var multi := MultiMesh.new()
    multi.transform_format = MultiMesh.TRANSFORM_3D
    multi.mesh = mesh
    multi.instance_count = transforms.size()
    for i in range(transforms.size()):
        multi.set_instance_transform(i,transforms[i])
    var node := MultiMeshInstance3D.new()
    node.name = label
    node.multimesh = multi
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(node)

func populate(world: Node3D) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 53812
    var groups: Array[Vector2] = []
    for i in range(19):
        var z := rng.randf_range(-100.0,115.0)
        var x: float = world.road_x(z)+(-1.0 if i%2==0 else 1.0)*rng.randf_range(5.0,29.0)
        groups.append(Vector2(x,z))
    var pale: Array[Transform3D] = []
    var violet: Array[Transform3D] = []
    var seeds: Array[Transform3D] = []
    for i in range(1700):
        if flower_origins.size()>=MAX_FLOWERS:
            break
        var center: Vector2 = groups[i%groups.size()]
        var x := center.x+rng.randf_range(-4.0,4.0)
        var z := center.y+rng.randf_range(-5.0,5.0)
        if absf(x-world.road_x(z))<3.4 or absf(x-world.river_x(z))<12.0:
            continue
        var h: float = world.surface_height(x,z)
        if h<=world.water_y(z)+0.4:
            continue
        var p := Vector3(x,h,z)
        var scale := rng.randf_range(0.62,1.27)
        var tr := Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale),p)
        if i%4==0:
            violet.append(tr)
        else:
            pale.append(tr)
        flower_origins.append(p)
    for i in range(1600):
        if seed_origins.size()>=MAX_SEED_HEADS:
            break
        var z := rng.randf_range(-125.0,130.0)
        var x: float = world.road_x(z)+(-1.0 if i%2==0 else 1.0)*rng.randf_range(3.0,35.0)
        if absf(x-world.river_x(z))<10.0 or world.detail.get_noise_2d(x,z)<-0.12:
            continue
        var h: float = world.surface_height(x,z)
        if h<=world.water_y(z)+0.4:
            continue
        var p := Vector3(x,h,z)
        var scale := rng.randf_range(0.55,1.12)
        seeds.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale),p))
        seed_origins.append(p)
    place_batch("PaleFlowers",flower_mesh(Color(0.89,0.85,0.63)),pale)
    place_batch("VioletFlowers",flower_mesh(Color(0.48,0.32,0.62)),violet)
    place_batch("SeedHeads",seed_mesh(),seeds)
    print("REBORN meadow accents: ",flower_origins.size()," flowers, ",seed_origins.size()," seed heads")
