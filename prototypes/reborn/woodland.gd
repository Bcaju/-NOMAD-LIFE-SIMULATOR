extends Node3D
# Fictional, seeded woodland. Shared low-poly meshes, no downloaded tree models.
const MAX_TREES := 260
const MAX_SHRUBS := 420
const MAX_OUTCROPS := 110
var tree_origins := PackedVector3Array()
var shrub_origins := PackedVector3Array()
var outcrop_origins := PackedVector3Array()
var foliage_atlas: ImageTexture
var bare_atlas: ImageTexture
var foliage_materials: Array[StandardMaterial3D] = []
var applied_dryness := -1.0
var applied_snow := -1.0
var foliage_batches := 0
var foliage_near_triangles := 0
var foliage_far_triangles := 0
var foliage_near_instances := 0
var foliage_far_instances := 0
const TREE_CELL := 64.0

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

# Draw a small original needle-spray atlas, with transparent gaps rather than solid pyramids.
func ink_line(img: Image,a: Vector2,b: Vector2,tint: Color,width: int) -> void:
    var steps := maxi(1,int(ceil(a.distance_to(b))))
    for i in range(steps+1):
        var p := a.lerp(b,float(i)/steps)
        for dy in range(-width,width+1):
            for dx in range(-width,width+1):
                var x := int(round(p.x))+dx
                var y := int(round(p.y))+dy
                if x>=0 and y>=0 and x<img.get_width() and y<img.get_height():
                    img.set_pixel(x,y,tint)

func make_foliage_atlas(bare: bool=false) -> ImageTexture:
    var img := Image.create(256,128,false,Image.FORMAT_RGBA8)
    img.fill(Color(0.19,0.31,0.10,0.0))
    var rng := RandomNumberGenerator.new()
    rng.seed = 91762
    var root := Vector2(8,64)
    var tip := Vector2(245,61)
    ink_line(img,root,tip,Color(0.31,0.25,0.13),1)
    for i in range(23):
        var t := 0.08+0.88*float(i)/22.0
        var center := root.lerp(tip,t)
        var spread := (1.0-t)*42.0+5.0
        for sign_value in [-1.0,1.0]:
            var end := center+Vector2(rng.randf_range(12.0,28.0),sign_value*spread*rng.randf_range(0.68,1.04))
            ink_line(img,center,end,Color(0.33,0.24,0.16) if bare else Color(0.27,0.34,0.14),0)
            for k in range(9):
                var q := center.lerp(end,float(k)/9.0)
                var needle := Vector2(rng.randf_range(5.0,15.0),sign_value*rng.randf_range(3.0,10.0))
                var tint := Color(0.17,0.29,0.095).lerp(Color(0.49,0.59,0.27),rng.randf())
                if not bare:
                    ink_line(img,q,q+needle,tint,0)
                    ink_line(img,q,q+Vector2(needle.x*0.65,-needle.y*0.52),tint.darkened(0.12),0)
    img.generate_mipmaps()
    return ImageTexture.create_from_image(img)

func spray_card(s: SurfaceTool,root: Vector3,tip: Vector3,side: Vector3,width: float,tint: Color) -> void:
    var a := root-side*width*0.50
    var b := root+side*width*0.50
    var c := tip-side*width*0.16
    var d := tip+side*width*0.16
    var points := [a,b,c,b,d,c]
    var uvs := [Vector2(0,0),Vector2(0,1),Vector2(1,0),Vector2(0,1),Vector2(1,1),Vector2(1,0)]
    for i in range(6):
        s.set_uv(uvs[i])
        s.set_color(tint)
        s.set_normal(Vector3.UP)
        s.add_vertex(points[i])

func tree_mesh(seed_value: int, far: bool=false) -> ArrayMesh:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value
    var trunk := SurfaceTool.new()
    trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
    tapered_section(trunk,Vector3.ZERO,7.2,0.20,0.035,5 if far else 8,Color(0.34,0.27,0.18),0.2)
    trunk.generate_normals()
    var bark := StandardMaterial3D.new()
    bark.vertex_color_use_as_albedo = true
    bark.cull_mode = BaseMaterial3D.CULL_DISABLED
    bark.roughness = 1.0
    var mesh := trunk.commit()
    mesh.surface_set_material(0,bark)
    var leaves := SurfaceTool.new()
    leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
    var layers := 6 if far else 10
    for layer in range(layers):
        var fraction := float(layer)/float(layers-1)
        var y := lerpf(1.5,7.3,fraction)
        var radius := lerpf(2.05,0.28,pow(fraction,0.86))
        var count := 4 if far else (8 if layer<6 else 6)
        for k in range(count):
            var angle := TAU*float(k)/count+layer*1.19+rng.randf_range(-0.25,0.25)
            var direction := Vector3(cos(angle),0,sin(angle))
            var side := Vector3(-direction.z,0,direction.x)
            var length := radius*rng.randf_range(0.75,1.20)
            var root := Vector3(0,y,0)+direction*0.06
            var tip := root+direction*length+Vector3.UP*rng.randf_range(-0.28,0.17)
            var width := length*0.70+0.10
            var shade := rng.randf_range(0.72,1.0)
            var tint := Color(shade,shade,shade*0.91)
            spray_card(leaves,root,tip,side,width,tint)
            spray_card(leaves,root,tip,Vector3.UP,width*0.78,tint)
            if not far:
                var fork := root.lerp(tip,0.35)
                var fork_tip := root.lerp(tip,0.84)+side*length*0.32+Vector3.UP*0.10
                spray_card(leaves,fork,fork_tip,side,width*0.55,tint)
    mesh = leaves.commit(mesh)
    var needles := StandardMaterial3D.new()
    needles.albedo_texture = foliage_atlas
    needles.vertex_color_use_as_albedo = true
    needles.cull_mode = BaseMaterial3D.CULL_DISABLED
    needles.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
    needles.alpha_scissor_threshold = 0.32
    needles.roughness = 1.0
    mesh.surface_set_material(1,needles)
    foliage_materials.append(needles)
    return mesh

func apply_season(dryness: float,snow: float) -> void:
    if absf(applied_dryness-dryness)<0.001 and absf(applied_snow-snow)<0.001:
        return
    applied_dryness = dryness
    applied_snow = snow
    for material in foliage_materials:
        # Larch-like deciduous conifers lose needles in winter.
        material.albedo_texture = bare_atlas if snow>0.55 else foliage_atlas
        material.albedo_color = Color.WHITE.lerp(Color(1.0,0.66,0.31),dryness*0.83) if snow<=0.55 else Color(0.82,0.81,0.79)

func mesh_triangles(mesh: ArrayMesh) -> int:
    var total := 0
    for i in range(mesh.get_surface_count()):
        total += mesh.surface_get_array_len(i)/3
    return total

func place_tree_lod(label: String,transforms: Array[Transform3D]) -> void:
    # Share cells between model variants instead of submitting two batches per variant.
    # Each cell selects a deterministic silhouette, while individual scale and yaw vary.
    var near_meshes: Array[ArrayMesh] = [tree_mesh(23,false),tree_mesh(71,false)]
    var far_meshes: Array[ArrayMesh] = [tree_mesh(23,true),tree_mesh(71,true)]
    for model in near_meshes:
        foliage_near_triangles = maxi(foliage_near_triangles,mesh_triangles(model))
    for model in far_meshes:
        foliage_far_triangles = maxi(foliage_far_triangles,mesh_triangles(model))
    var cells: Dictionary = {}
    for tr in transforms:
        var key := Vector2i(int(floor(tr.origin.x/TREE_CELL)),int(floor(tr.origin.z/TREE_CELL)))
        if not cells.has(key):
            cells[key] = []
        cells[key].append(tr)
    for key in cells:
        var center := Vector3((float(key.x)+0.5)*TREE_CELL,0,(float(key.y)+0.5)*TREE_CELL)
        var variant := posmod(key.x+key.y,2)
        # Identical AABB for near/far prevents different visibility-range centres.
        var shared_bounds := AABB()
        var first := true
        for item in cells[key]:
            var transform: Transform3D = item
            transform.origin -= center
            var local_bounds := transform * near_meshes[variant].get_aabb().merge(far_meshes[variant].get_aabb())
            shared_bounds = local_bounds if first else shared_bounds.merge(local_bounds)
            first = false
        for lod in range(2):
            var multi := MultiMesh.new()
            multi.transform_format = MultiMesh.TRANSFORM_3D
            multi.mesh = near_meshes[variant] if lod==0 else far_meshes[variant]
            var batch: Array = cells[key]
            multi.instance_count = batch.size()
            multi.custom_aabb = shared_bounds
            for i in range(batch.size()):
                var tr: Transform3D = batch[i]
                tr.origin -= center
                multi.set_instance_transform(i,tr)
            var node := MultiMeshInstance3D.new()
            node.name = "%s_%d_%d_%d" % [label,key.x,key.y,lod]
            node.multimesh = multi
            node.position = center
            node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            if lod==0:
                node.visibility_range_end = 110.0
                foliage_near_instances += batch.size()
            else:
                node.visibility_range_begin = 110.0
                foliage_far_instances += batch.size()
            add_child(node)
            foliage_batches += 1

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
    foliage_atlas = make_foliage_atlas()
    bare_atlas = make_foliage_atlas(true)
    trees_a.append_array(trees_b)
    place_tree_lod("Larch",trees_a)
    print("REBORN tree LOD: ",foliage_batches," batches, near=",foliage_near_instances,", far=",foliage_far_instances)
    place_batch("RiverShrubs",shrub_mesh(),bushes)
    place_batch("SlopeOutcrops",rock,stones)
    print("REBORN woodland: ",tree_origins.size()," trees, ",shrub_origins.size()," shrubs, ",outcrop_origins.size()," outcrops")
