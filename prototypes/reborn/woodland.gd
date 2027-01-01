extends Node3D
# Fictional, seeded woodland. Shared low-poly meshes, no downloaded tree models.
const MAX_TREES := 260
const MAX_SHRUBS := 420
const MAX_OUTCROPS := 110
var tree_origins := PackedVector3Array()
var shrub_origins := PackedVector3Array()
var outcrop_origins := PackedVector3Array()

func triangle(s: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
    # Godot front faces have clockwise winding. Materials are double-sided.
    for p in [a,b,c]:
        s.set_color(tint)
        s.add_vertex(p)

func tapered_section(s: SurfaceTool, center: Vector3, height: float, bottom: float, top: float, sides: int, tint: Color, phase: float) -> void:
    for i in range(sides):
        var a := TAU*float(i)/sides+phase
        var b := TAU*float(i+1)/sides+phase
        var p := center+Vector3(cos(a)*bottom,0,sin(a)*bottom)
        var q := center+Vector3(cos(b)*bottom,0,sin(b)*bottom)
        var r := center+Vector3(cos(a)*top,height,sin(a)*top)
        var t := center+Vector3(cos(b)*top,height,sin(b)*top)
        var color := tint.lightened(0.10*absf(sin(a*3.0)))
        triangle(s,p,q,r,color)
        triangle(s,q,t,r,color)

func tree_mesh(seed_value: int) -> ArrayMesh:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value
    var s := SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    # Eight metre larch-like silhouettes, narrow trunk and staggered irregular branch whorls.
    tapered_section(s,Vector3.ZERO,6.8,0.19,0.045,7,Color(0.29,0.22,0.14),0.2)
    for layer in range(8):
        var y := 1.3+float(layer)*0.77
        var radius := 1.65*(1.0-float(layer)/9.0)
        var branch_count := 7 if layer<4 else 5
        for k in range(branch_count):
            var angle := TAU*float(k)/branch_count+float(layer)*1.13+rng.randf_range(-0.27,0.27)
            var direction := Vector3(cos(angle),0,sin(angle))
            var across := Vector3(-direction.z,0,direction.x)
            var length := radius*rng.randf_range(0.58,1.18)
            var inner := Vector3(0,y+0.30,0)
            var tip := Vector3(0,y-0.25,0)+direction*length
            var middle := inner.lerp(tip,0.56)
            var left := middle-across*length*0.32-Vector3.UP*0.18
            var right := middle+across*length*0.32-Vector3.UP*0.18
            var crown := middle+Vector3.UP*length*0.34
            var tint := Color(0.17,0.27,0.095).lerp(Color(0.39,0.46,0.20),rng.randf())
            triangle(s,inner,left,crown,tint.darkened(0.12))
            triangle(s,inner,crown,right,tint)
            triangle(s,left,tip,crown,tint.darkened(0.18))
            triangle(s,crown,tip,right,tint.lightened(0.06))
            triangle(s,left,right,tip,tint.darkened(0.24))
            # Narrow side sprays break the geometric silhouette without individual needles.
            for twig in range(2):
                var sign_value := -1.0 if twig==0 else 1.0
                var fork := inner.lerp(tip,0.38+0.17*twig)
                var twig_tip := fork+direction*length*0.30+across*sign_value*length*0.32-Vector3.UP*0.08
                var crest := fork.lerp(twig_tip,0.50)+Vector3.UP*length*0.14
                var edge := fork.lerp(twig_tip,0.50)-across*sign_value*length*0.09
                triangle(s,fork,edge,crest,tint.darkened(0.12))
                triangle(s,edge,twig_tip,crest,tint.lightened(0.06))
    tapered_section(s,Vector3(0,6.5,0),0.95,0.29,0.0,7,Color(0.28,0.40,0.14),0.2)
    s.generate_normals()
    var mesh := s.commit()
    var material := StandardMaterial3D.new()
    material.vertex_color_use_as_albedo = true
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    material.roughness = 1.0
    mesh.surface_set_material(0,material)
    return mesh

func shrub_mesh() -> ArrayMesh:
    var s := SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    for k in range(7):
        var a := float(k)*TAU/7.0
        var d := Vector3(cos(a),0,sin(a))
        var side := Vector3(-d.z,0,d.x)
        var tip := d*0.47+Vector3.UP*(0.38+0.08*sin(a*3.0))
        var middle := tip*0.65
        var tint := Color(0.30,0.39,0.16).lightened(0.10*absf(sin(a*7.0)))
        triangle(s,Vector3.ZERO,middle-side*0.12,tip,tint)
        triangle(s,Vector3.ZERO,tip,middle+side*0.12,tint.darkened(0.12))
        triangle(s,middle-side*0.12,middle+Vector3.UP*0.18,tip,tint)
        triangle(s,middle+Vector3.UP*0.18,middle+side*0.12,tip,tint.lightened(0.08))
    s.generate_normals()
    var mesh := s.commit()
    var material := StandardMaterial3D.new()
    material.vertex_color_use_as_albedo = true
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    material.roughness = 1.0
    mesh.surface_set_material(0,material)
    return mesh

func place_batch(label: String,mesh: Mesh,transforms: Array[Transform3D]) -> void:
    if transforms.is_empty():
        return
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
    rng.seed = 45218
    var trees_a: Array[Transform3D] = []
    var trees_b: Array[Transform3D] = []
    var bushes: Array[Transform3D] = []
    var stones: Array[Transform3D] = []
    # Distinct patches on lower slopes, leaving the open valley and road uncluttered.
    var centers := [Vector2(-126,-113),Vector2(-154,-235),Vector2(138,-176),Vector2(178,-295),Vector2(-108,37)]
    for attempt in range(1700):
        if tree_origins.size()>=MAX_TREES:
            break
        var center: Vector2 = centers[attempt%centers.size()]
        var angle := rng.randf()*TAU
        var radius := sqrt(rng.randf())*48.0
        var x := center.x+cos(angle)*radius
        var z := center.y+sin(angle)*radius*1.15
        if absf(x-world.road_x(z))<16.0 or absf(x-world.river_x(z))<16.0:
            continue
        var p := Vector3(x,world.surface_height(x,z),z)
        var crowded := false
        for other in tree_origins:
            if Vector2(other.x-p.x,other.z-p.z).length_squared()<10.0:
                crowded = true
                break
        if crowded:
            continue
        var scale := rng.randf_range(0.60,1.25)
        var width := scale*rng.randf_range(0.71,1.10)
        var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(width,scale,width))
        var tr := Transform3D(basis,p-Vector3.UP*0.10)
        if attempt%2==0:
            trees_a.append(tr)
        else:
            trees_b.append(tr)
        tree_origins.append(p)
    for attempt in range(1000):
        if shrub_origins.size()>=MAX_SHRUBS:
            break
        var z := rng.randf_range(-260.0,130.0)
        var side := -1.0 if attempt%2==0 else 1.0
        var x: float = world.river_x(z)+side*rng.randf_range(10.0,30.0)
        if absf(x-world.road_x(z))<4.0:
            continue
        var p := Vector3(x,world.surface_height(x,z),z)
        var scale := rng.randf_range(0.48,1.35)
        bushes.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale),p-Vector3.UP*0.035))
        shrub_origins.append(p)
    var rock := SphereMesh.new()
    rock.radial_segments = 8
    rock.rings = 4
    var mat := ShaderMaterial.new()
    mat.shader = preload("res://stone.gdshader")
    var photo: Texture2D = world.photo_texture("rock")
    mat.set_shader_parameter("has_photo",photo!=null)
    if photo!=null:
        mat.set_shader_parameter("rock_photo",photo)
    rock.material = mat
    for attempt in range(350):
        if outcrop_origins.size()>=MAX_OUTCROPS:
            break
        var z := rng.randf_range(-380.0,110.0)
        var x := rng.randf_range(115.0,285.0)*(-1.0 if attempt%2==0 else 1.0)
        var y: float = world.surface_height(x,z)
        if y<12.0 or absf(x-world.road_x(z))<12.0 or absf(x-world.river_x(z))<14.0:
            continue
        var p := Vector3(x,y,z)
        var scale := rng.randf_range(0.9,3.5)
        var b := Basis(Vector3.UP,rng.randf()*TAU).rotated(Vector3.RIGHT,rng.randf_range(-0.35,0.35))
        b = b.scaled(Vector3(scale*1.5,scale*0.70,scale))
        stones.append(Transform3D(b,p+Vector3.UP*scale*0.12))
        outcrop_origins.append(p)
    place_batch("LarchA",tree_mesh(23),trees_a)
    place_batch("LarchB",tree_mesh(71),trees_b)
    place_batch("RiverShrubs",shrub_mesh(),bushes)
    place_batch("SlopeOutcrops",rock,stones)
    print("REBORN woodland: ",tree_origins.size()," trees, ",shrub_origins.size()," shrubs, ",outcrop_origins.size()," outcrops")
