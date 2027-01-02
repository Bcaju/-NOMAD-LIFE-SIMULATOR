extends Node3D
# Fictional, seeded woodland. Shared low-poly meshes, no downloaded tree models.
const MAX_TREES := 360
const MAX_SHRUBS := 420
const MAX_OUTCROPS := 110
var tree_origins := PackedVector3Array()
var shadow_trees: Array[Transform3D] = []
var shadow_shrubs: Array[Transform3D] = []
var shadow_rocks: Array[Transform3D] = []
var shrub_origins := PackedVector3Array()
var outcrop_origins := PackedVector3Array()
var foliage_atlas: ImageTexture
var bark_atlas: ImageTexture
var tree_near_batches: Array[MultiMeshInstance3D]=[]
var tree_far_batches: Array[MultiMeshInstance3D]=[]
var outcrop_triangles:=0
var bare_atlas: ImageTexture
var shrub_atlas: ImageTexture
var shrub_bare_atlas: ImageTexture
var shrub_material: StandardMaterial3D
var foliage_coverage := 0.0
var bare_coverage := 0.0
var shrub_coverage := 0.0
var shrub_triangles := 0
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
    var base_angle:=atan2(a.z,a.x)
    for p in [a,b,c]:
        var angle:=base_angle+wrapf(atan2(p.z,p.x)-base_angle,-PI,PI)
        s.set_uv(Vector2(angle/TAU*2.0,p.y*0.50))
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

# Soft-edged, elongated leaf/needle clumps. Generated offline at scene initialization.
func ink_leaf(img: Image,center: Vector2,axis: Vector2,tint: Color,width: float) -> void:
    var length := axis.length()
    if length<0.001:
        return
    var d := axis/length
    var side := Vector2(-d.y,d.x)
    var extent := int(ceil(length+width))
    for y in range(maxi(0,int(center.y)-extent),mini(img.get_height(),int(center.y)+extent+1)):
        for x in range(maxi(0,int(center.x)-extent),mini(img.get_width(),int(center.x)+extent+1)):
            var delta := Vector2(x+0.5,y+0.5)-center
            var v := pow(delta.dot(d)/length,2.0)+pow(delta.dot(side)/width,2.0)
            if v<1.0:
                var c := tint
                c.a = 1.0-smoothstep(0.73,1.0,v)
                if c.a>img.get_pixel(x,y).a or c.a>0.95:
                    img.set_pixel(x,y,c)

func alpha_coverage(img: Image) -> float:
    var opaque := 0
    for y in range(img.get_height()):
        for x in range(img.get_width()):
            if img.get_pixel(x,y).a>=0.25:
                opaque+=1
    return float(opaque)/float(img.get_width()*img.get_height())

func make_foliage_atlas(bare: bool=false,broadleaf: bool=false) -> ImageTexture:
    var img := Image.create(512,256,false,Image.FORMAT_RGBA8)
    img.fill(Color(0.30,0.42,0.19,0.0))
    var rng := RandomNumberGenerator.new()
    rng.seed = 82617 if broadleaf else 91762
    var root := Vector2(13,128)
    var tip := Vector2(494,117)
    ink_line(img,root,tip,Color(0.37,0.28,0.19),1 if bare else 2)
    # Each side branch varies in length, angle and overlapping needle clusters.
    for i in range(25):
        var t := 0.055+0.915*float(i)/24.0
        var center := root.lerp(tip,t)+Vector2(0,sin(t*8.0)*5.0)
        var spread := (15.0+88.0*pow(1.0-t,0.68))*(1.0 if broadleaf else 0.80+0.20*sin(t*12.5))
        for side in [-1.0,1.0]:
            var end := center+Vector2(rng.randf_range(22.0,57.0),side*spread*rng.randf_range(0.76,1.08))
            ink_line(img,center,end,Color(0.39,0.30,0.19),0 if bare else 1)
            for k in range(6 if bare else 11):
                var q := center.lerp(end,float(k+1)/(7.0 if bare else 12.0))
                var fork := q+Vector2(rng.randf_range(8.0,23.0),side*rng.randf_range(3.0,14.0))
                ink_line(img,q,fork,Color(0.42,0.32,0.21),0)
                if bare:
                    continue
                for n in range(5 if broadleaf else 8):
                    var leaf_center := q.lerp(fork,rng.randf_range(0.12,1.20))+Vector2(rng.randf_range(-5.0,7.0),rng.randf_range(-6.0,6.0))
                    var angle := rng.randf_range(-1.40,1.40)
                    var leaf_axis := Vector2(cos(angle),sin(angle))*rng.randf_range(6.0,12.0)
                    var dark := Color(0.21,0.35,0.13) if broadleaf else Color(0.13,0.26,0.10)
                    var light := Color(0.54,0.66,0.30) if broadleaf else Color(0.43,0.57,0.25)
                    var tint := dark.lerp(light,rng.randf_range(0.12,0.95))
                    ink_leaf(img,leaf_center,leaf_axis,tint,rng.randf_range(3.5,5.8) if broadleaf else rng.randf_range(1.5,2.8))
    var coverage := alpha_coverage(img)
    if broadleaf and not bare:
        shrub_coverage=coverage
    elif not broadleaf:
        if bare:
            bare_coverage=coverage
        else:
            foliage_coverage=coverage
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
        # Mostly upward shading with a component from the card orientation.
        var n := (tip-root).cross(side).normalized()
        if n.y<0.0:
            n=-n
        s.set_normal((Vector3.UP*0.72+n*0.28).normalized())
        s.add_vertex(points[i])

func branch_tube(s: SurfaceTool,root: Vector3,tip: Vector3,width: float,tint: Color) -> void:
    var direction := (tip-root).normalized()
    var u := direction.cross(Vector3.UP).normalized()
    if u.length()<0.01:
        u=Vector3.RIGHT
    var v := direction.cross(u).normalized()
    for i in range(4):
        var a := TAU*float(i)/4.0
        var b := TAU*float(i+1)/4.0
        var da := u*cos(a)+v*sin(a)
        var db := u*cos(b)+v*sin(b)
        var p := root+da*width
        var q := root+db*width
        var r := tip+da*width*0.17
        var t := tip+db*width*0.17
        var tone := tint.lightened(0.12*float(i%2))
        triangle(s,p,q,r,tone)
        triangle(s,q,t,r,tone)

func make_bark() -> ImageTexture:
    var image:=Image.create(256,512,false,Image.FORMAT_RGB8)
    var noise:=FastNoiseLite.new()
    noise.seed=20341
    noise.frequency=0.012
    noise.fractal_octaves=3
    for y in range(512):
        for x in range(256):
            var u:=float(x)/256.0
            var v:=float(y)/512.0
            # Periodic vertical furrows with slowly changing curvature.
            var phase:=u*TAU*17.0+sin(v*TAU*2.0+u*TAU*3.0)*0.62+sin(v*TAU*5.0+u*TAU*6.0)*0.23
            var groove:=pow(maxf(0.0,cos(phase)),12.0)
            var ridges:=0.5+0.5*sin(phase+0.8)
            var mottling:=noise.get_noise_2d(cos(u*TAU)*62.0+sin(v*TAU)*9.0,sin(u*TAU)*62.0+cos(v*TAU)*9.0)
            var tone:=clampf(0.76+ridges*0.19+mottling*0.15-groove*0.48,0.25,1.0)
            image.set_pixel(x,y,Color(tone,tone*0.97,tone*0.92))
    image.generate_mipmaps()
    return ImageTexture.create_from_image(image)

func tree_mesh(seed_value: int, far: bool=false) -> ArrayMesh:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value
    var trunk := SurfaceTool.new()
    trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
    var lean := Vector3(rng.randf_range(-0.23,0.23),0,rng.randf_range(-0.20,0.20))
    var bark_color := Color(0.38,0.28,0.20)
    # Tapered segmented trunk and exposed lower branches; not a single cylinder.
    if far:
        tapered_section(trunk,Vector3.ZERO,7.2,0.22,0.035,5,bark_color,0.2)
    else:
        for stage in range(4):
            var t := float(stage)/4.0
            var nt := float(stage+1)/4.0
            tapered_section(trunk,Vector3(lean.x*t,7.2*t,lean.z*t),1.8,lerpf(0.25,0.036,t),lerpf(0.25,0.036,nt),8,bark_color.lightened(t*0.07),0.2)
        for k in range(5):
            var a := TAU*float(k)/5.0+0.4
            var d := Vector3(cos(a),0,sin(a))
            branch_tube(trunk,Vector3(0,0.27,0),d*0.43-Vector3.UP*0.04,0.10,bark_color)
    var leaves := SurfaceTool.new()
    leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
    var layers := 7 if far else 12
    for layer in range(layers):
        var fraction := float(layer)/float(layers-1)
        var y := lerpf(1.12,7.34,fraction)
        var radius := lerpf(2.25,0.20,pow(fraction,0.76))*(0.89+0.15*sin(layer*2.7+seed_value))
        var count := 4 if far else (7 if layer<7 else 5)
        for k in range(count):
            var angle := TAU*float(k)/count+layer*1.37+rng.randf_range(-0.49,0.49)
            var direction := Vector3(cos(angle),0,sin(angle))
            var side := Vector3(-direction.z,0,direction.x)
            var length := radius*rng.randf_range(0.73,1.19)
            var root := Vector3(lean.x*fraction,y+rng.randf_range(-0.18,0.18),lean.z*fraction)+direction*0.07
            var tip := root+direction*length+Vector3.UP*(rng.randf_range(-0.43,0.30)+0.24*fraction)
            var width := length*0.64+0.13
            var shade := rng.randf_range(0.68,1.07)*lerpf(0.80,1.10,fraction)
            var tint := Color(shade,shade,shade*0.96)
            spray_card(leaves,root,tip,(side+Vector3.UP*0.24).normalized(),width,tint)
            spray_card(leaves,root,tip,(Vector3.UP+side*0.38).normalized(),width*0.82,tint)
            if not far:
                var fork := root.lerp(tip,0.30)
                var fork_tip := root.lerp(tip,0.84)+side*length*0.48+Vector3.UP*(0.12+0.08*fraction)
                spray_card(leaves,fork,fork_tip,(side-Vector3.UP*0.35).normalized(),width*0.74,tint.lightened(0.10))
                var fork2 := root.lerp(tip,0.38)
                var fork2_tip := root.lerp(tip,0.90)-side*length*0.43+Vector3.UP*(0.16+0.11*fraction)
                spray_card(leaves,fork2,fork2_tip,Vector3.UP,width*0.64,tint)
                if k==0 and layer<6:
                    branch_tube(trunk,root,tip,0.067*(1.0-fraction*0.6),bark_color)
    trunk.generate_normals()
    var bark := StandardMaterial3D.new()
    bark.albedo_texture=bark_atlas
    bark.vertex_color_use_as_albedo = true
    bark.cull_mode = BaseMaterial3D.CULL_DISABLED
    bark.roughness = 0.94
    var mesh := trunk.commit()
    mesh.surface_set_material(0,bark)
    mesh = leaves.commit(mesh)
    var needles := StandardMaterial3D.new()
    needles.albedo_texture = foliage_atlas
    needles.vertex_color_use_as_albedo = true
    needles.cull_mode = BaseMaterial3D.CULL_DISABLED
    needles.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
    needles.alpha_scissor_threshold = 0.29
    needles.roughness = 1.0
    needles.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
    needles.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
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
        material.alpha_scissor_threshold = 0.46 if snow>0.55 else 0.29
        material.albedo_color = Color(0.87,0.92,0.83).lerp(Color(0.94,0.66,0.31),dryness*0.83) if snow<=0.55 else Color(0.82,0.81,0.79)
    if is_instance_valid(shrub_material):
        shrub_material.albedo_texture = shrub_bare_atlas if snow>0.55 else shrub_atlas
        shrub_material.alpha_scissor_threshold = 0.46 if snow>0.55 else 0.29
        shrub_material.albedo_color = Color(0.88,0.92,0.84).lerp(Color(0.95,0.69,0.36),dryness*0.72) if snow<=0.55 else Color(0.84,0.81,0.77)

func mesh_triangles(mesh: ArrayMesh) -> int:
    var total := 0
    for i in range(mesh.get_surface_count()):
        total += mesh.surface_get_array_len(i)/3
    return total

func place_tree_lod(label: String,transforms: Array[Transform3D]) -> void:
    # Share cells between model variants instead of submitting two batches per variant.
    # Each cell selects a deterministic silhouette, while individual scale and yaw vary.
    var near_meshes: Array[ArrayMesh] = [tree_mesh(23,false),tree_mesh(71,false),tree_mesh(137,false)]
    var far_meshes: Array[ArrayMesh] = [tree_mesh(23,true),tree_mesh(71,true),tree_mesh(137,true)]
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
        var variant := posmod(key.x+key.y,3)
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
                node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
                node.visibility_range_end = 110.0
                tree_near_batches.append(node)
                foliage_near_instances += batch.size()
            else:
                node.visibility_range_begin = 110.0
                node.visibility_range_end=760.0
                tree_far_batches.append(node)
                foliage_far_instances += batch.size()
            add_child(node)
            foliage_batches += 1

func set_lod_ranges(near_range: float,far_range: float) -> void:
    for i in range(tree_near_batches.size()):
        tree_near_batches[i].visibility_range_end=near_range
        tree_far_batches[i].visibility_range_begin=near_range
        tree_far_batches[i].visibility_range_end=far_range

func shrub_mesh() -> ArrayMesh:
    var s := SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    var rng := RandomNumberGenerator.new()
    rng.seed = 825
    # Compact, rounded mass with layered foliage cards rather than chunky triangles.
    for k in range(11):
        var a := float(k)*TAU/11.0+0.1*rng.randf()
        var d := Vector3(cos(a),0,sin(a))
        var side := Vector3(-d.z,0,d.x)
        var root := Vector3(0,0.05,0)
        var tip := d*rng.randf_range(0.37,0.70)+Vector3.UP*rng.randf_range(0.43,0.77)
        var tint := Color.WHITE.darkened(rng.randf_range(0.0,0.19))
        spray_card(s,root,tip,side,0.58,tint)
        spray_card(s,root,tip,(Vector3.UP+side*0.2).normalized(),0.47,tint)
        spray_card(s,root.lerp(tip,0.35),tip+side*0.18+Vector3.UP*0.12,side,0.39,tint)
    var mesh := s.commit()
    shrub_material = StandardMaterial3D.new()
    shrub_material.albedo_texture = shrub_atlas
    shrub_material.vertex_color_use_as_albedo = true
    shrub_material.cull_mode = BaseMaterial3D.CULL_DISABLED
    shrub_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
    shrub_material.alpha_scissor_threshold = 0.29
    shrub_material.roughness = 1.0
    shrub_material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
    shrub_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
    mesh.surface_set_material(0,shrub_material)
    shrub_triangles=mesh_triangles(mesh)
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
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    add_child(node)

func populate(world: Node3D) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 45218
    var trees_a: Array[Transform3D] = []
    var trees_b: Array[Transform3D] = []
    var bushes: Array[Transform3D] = []
    var stones: Array[Transform3D] = []
    # Distinct patches on lower slopes, leaving the open valley and road uncluttered.
    var centers := [Vector2(-126,-113),Vector2(-154,-235),Vector2(138,-176),Vector2(178,-295),Vector2(-108,37),Vector2(-94,-22),Vector2(-176,102),Vector2(150,46),Vector2(-208,-320)]
    for attempt in range(1700):
        if tree_origins.size()>=MAX_TREES:
            break
        var center: Vector2 = centers[attempt%centers.size()]
        var angle := rng.randf()*TAU
        var radius := sqrt(rng.randf())*(31.0 if attempt%centers.size()==5 else 42.0)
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
        if world.surface_normal(x,z).y<0.62:
            continue
        var scale := rng.randf_range(0.53,1.48)
        var width := scale*rng.randf_range(0.80,1.24)
        var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(width,scale,width))
        var tr := Transform3D(basis,p-Vector3.UP*0.10)
        if attempt%2==0:
            trees_a.append(tr)
        else:
            trees_b.append(tr)
        tree_origins.append(p)
        shadow_trees.append(tr)
    for attempt in range(1000):
        if shrub_origins.size()>=MAX_SHRUBS:
            break
        var z := rng.randf_range(-260.0,130.0)
        var side := -1.0 if attempt%2==0 else 1.0
        var x: float = world.river_x(z)+side*rng.randf_range(10.0,30.0)
        if absf(x-world.road_x(z))<4.0:
            continue
        var p := Vector3(x,world.surface_height(x,z),z)
        if p.y<world.water_y(z)+0.35:
            continue
        var scale := rng.randf_range(0.65,1.55)
        bushes.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale),p-Vector3.UP*0.035))
        shrub_origins.append(p)
        shadow_shrubs.append(bushes[-1])
    var stone_factory = preload("res://stone_mesh.gd")
    var rock: ArrayMesh = stone_factory.make(782,false,true)
    outcrop_triangles=mesh_triangles(rock)
    rock.surface_set_material(0,world.stone_material)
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
        var angle := rng.randf()*TAU
        # Keep deterministic sampling sequence; align the elongated base to the slope.
        var lean := rng.randf_range(-0.35,0.35)
        var dims := Vector3(scale*1.35,scale*0.82,scale)
        var b: Basis=world.rock_basis(x,z,angle,dims,0.96)
        b=b.rotated(Vector3.RIGHT,lean*0.11)
        # Lower the base into the terrain so its downhill edge does not float.
        stones.append(Transform3D(b,p-Vector3.UP*scale*0.16))
        outcrop_origins.append(p)
        shadow_rocks.append(stones[-1])
    bark_atlas=make_bark()
    foliage_atlas = make_foliage_atlas()
    bare_atlas = make_foliage_atlas(true)
    shrub_atlas = make_foliage_atlas(false,true)
    shrub_bare_atlas = make_foliage_atlas(true,true)
    trees_a.append_array(trees_b)
    place_tree_lod("Larch",trees_a)
    print("REBORN tree LOD: ",foliage_batches," batches, near=",foliage_near_instances,", far=",foliage_far_instances)
    place_batch("RiverShrubs",shrub_mesh(),bushes)
    var alternate: ArrayMesh=stone_factory.make(783,false,true)
    alternate.surface_set_material(0,world.stone_material)
    var a: Array[Transform3D]=[]
    var b: Array[Transform3D]=[]
    for i in range(stones.size()):
        if i%2==0:
            a.append(stones[i])
        else:
            b.append(stones[i])
    place_batch("SlopeOutcropsA",rock,a)
    place_batch("SlopeOutcropsB",alternate,b)
    print("REBORN woodland: ",tree_origins.size()," trees, ",shrub_origins.size()," shrubs, ",outcrop_origins.size()," outcrops")
    print("REBORN alpha coverage: foliage=",foliage_coverage," bare=",bare_coverage," shrubs=",shrub_coverage)

