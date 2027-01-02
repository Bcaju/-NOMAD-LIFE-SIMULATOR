extends Node3D
# Original scree fields. Compact instancing, no collisions or shadow casters.
const MAX_STONES := 960
const CELL := 32.0
const DEFAULT_RANGE := 92.0
const StoneMesh=preload("res://stone_mesh.gd")
var origins:=PackedVector3Array()
var radii:=PackedFloat32Array()
var batches: Array[MultiMeshInstance3D]=[]
var mesh_triangles:=0

func populate(world: Node3D,material: ShaderMaterial) -> void:
    var rng:=RandomNumberGenerator.new()
    rng.seed=20081
    var meshes: Array[ArrayMesh]=[StoneMesh.make(2001,true),StoneMesh.make(2002,true)]
    for mesh in meshes:
        mesh.surface_set_material(0,material)
    mesh_triangles=meshes[0].surface_get_array_len(0)/3
    var cells: Dictionary={}
    # Clusters follow the lower foothills, coarse slopes and drainage fans.
    var centers: Array[Vector2]=[Vector2(-112,12),Vector2(-145,-90),Vector2(-164,-159),Vector2(113,-72),Vector2(162,-180),Vector2(-215,-210),Vector2(171,75),Vector2(-132,92)]
    for cluster in range(105):
        var c: Vector2=centers[cluster%centers.size()]
        c+=Vector2(rng.randf_range(-27.0,27.0),rng.randf_range(-36.0,36.0))
        for j in range(rng.randi_range(9,16)):
            if origins.size()>=MAX_STONES:
                break
            var x:=c.x+rng.randf_range(-6.0,6.0)
            var z:=c.y+rng.randf_range(-8.0,8.0)
            var y: float=world.surface_height(x,z)
            var n: Vector3=world.surface_normal(x,z)
            if y<7.5 or n.y<0.51 or absf(x-world.river_x(z))<20.0 or absf(world.road_distance(x,z))<16.0:
                continue
            var size:=rng.randf_range(0.065,0.31)
            if j%9==0:
                size*=1.75
            var dims:=Vector3(size*rng.randf_range(0.95,1.45),size*rng.randf_range(0.62,0.94),size)
            var p:=Vector3(x,y,z)
            var b: Basis=world.rock_basis(x,z,rng.randf()*TAU,dims,0.96)
            var tone:=rng.randf_range(0.74,1.07)
            var key:=Vector2i(int(floor(x/CELL)),int(floor(z/CELL)))
            if not cells.has(key):
                cells[key]=[]
            cells[key].append([Transform3D(b,p-Vector3.UP*size*0.06),Color(tone,tone*0.96,tone*0.93)])
            origins.append(p)
            radii.append(size)
    for key in cells:
        var center:=Vector3((float(key.x)+0.5)*CELL,0,(float(key.y)+0.5)*CELL)
        var mesh:=meshes[posmod(key.x+key.y,2)]
        var entries: Array=cells[key]
        var mult:=MultiMesh.new()
        mult.transform_format=MultiMesh.TRANSFORM_3D
        mult.use_colors=true
        mult.mesh=mesh
        mult.instance_count=entries.size()
        var box:=AABB()
        for i in range(entries.size()):
            var tr: Transform3D=entries[i][0]
            tr.origin-=center
            mult.set_instance_transform(i,tr)
            mult.set_instance_color(i,entries[i][1])
            var aabb: AABB=tr*mesh.get_aabb()
            box=aabb if i==0 else box.merge(aabb)
        mult.custom_aabb=box.grow(0.06)
        var node:=MultiMeshInstance3D.new()
        node.name="Scree_%d_%d"%[key.x,key.y]
        node.multimesh=mult
        node.position=center
        node.visibility_range_end=DEFAULT_RANGE
        node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(node)
        batches.append(node)
    print("REBORN alpine scree: ",origins.size()," stones, ",batches.size()," cells")
