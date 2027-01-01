extends Node3D
const StoneMesh = preload("res://stone_mesh.gd")
const MAX_PEBBLES := 2400
const CELL := 28.0
const CULL_DISTANCE := 56.0
var origins := PackedVector3Array()
var radii := PackedFloat32Array()
var categories := PackedByteArray()
var batches: Array[MultiMeshInstance3D]=[]
var pebble_triangles := 0
var material: ShaderMaterial

func populate(world: Node3D,shared_material: ShaderMaterial) -> void:
    material=shared_material
    var rng := RandomNumberGenerator.new()
    rng.seed=18901
    var cells: Dictionary={}
    var meshes: Array[ArrayMesh]=[StoneMesh.make(810,true),StoneMesh.make(811,true)]
    for mesh in meshes:
        mesh.surface_set_material(0,material)
    pebble_triangles=meshes[0].surface_get_array_len(0)/3
    # Irregular clusters, not a uniform scatter. Three road verge sections and the riverbank.
    for cluster in range(195):
        var category := 0 if cluster<124 else 1
        var z := rng.randf_range(-210.0,210.0)
        if cluster<30:
            z=rng.randf_range(50.0,92.0)
        elif cluster>=124 and cluster<150:
            z=rng.randf_range(35.0,80.0)
        var side := 1.0 if cluster%2==0 else -1.0
        var center: float
        if category==0:
            center=world.road_x(z)+side*(rng.randf_range(2.0,3.65) if cluster%6!=0 else rng.randf_range(0.06,0.34))
        else:
            center=world.river_x(z)+side*rng.randf_range(8.5,15.5)
        var amount := rng.randi_range(8,19)
        for j in range(amount):
            if origins.size()>=MAX_PEBBLES:
                break
            var pz := z+rng.randf_range(-1.1,1.1)
            var px := center+rng.randf_range(-0.38,0.38)
            var rd := absf(world.road_distance(px,pz))
            if category==0 and (rd>4.4 or (rd>0.47 and rd<1.82)):
                continue
            if category==1 and (absf(px-world.river_x(pz))<8.2 or rd<3.1):
                continue
            var y: float=world.surface_height(px,pz)
            if y<world.water_y(pz)+0.12:
                continue
            var radius := rng.randf_range(0.025,0.12)
            var scale := Vector3(radius*rng.randf_range(0.85,1.25),radius*rng.randf_range(0.45,0.90),radius)
            var transform := Transform3D(world.rock_basis(px,pz,rng.randf()*TAU,scale,0.92),Vector3(px,y,pz))
            var tone := rng.randf_range(0.76,1.04)
            var tint := Color(tone,tone*rng.randf_range(0.90,1.0),tone*rng.randf_range(0.81,0.98))
            var key := Vector2i(int(floor(px/CELL)),int(floor(pz/CELL)))
            if not cells.has(key):
                cells[key]=[]
            cells[key].append([transform,tint])
            origins.append(transform.origin)
            radii.append(radius)
            categories.append(category)
    for key in cells:
        var center := Vector3((float(key.x)+0.5)*CELL,0,(float(key.y)+0.5)*CELL)
        var entries: Array=cells[key]
        var mesh := meshes[posmod(key.x+key.y,2)]
        var multi := MultiMesh.new()
        multi.transform_format=MultiMesh.TRANSFORM_3D
        multi.use_colors=true
        multi.mesh=mesh
        multi.instance_count=entries.size()
        var bounds := AABB()
        for i in range(entries.size()):
            var tr: Transform3D=entries[i][0]
            tr.origin-=center
            multi.set_instance_transform(i,tr)
            multi.set_instance_color(i,entries[i][1])
            var box: AABB=tr*mesh.get_aabb()
            bounds=box if i==0 else bounds.merge(box)
        multi.custom_aabb=bounds.grow(0.04)
        var node := MultiMeshInstance3D.new()
        node.name="Gravel_%d_%d"%[key.x,key.y]
        node.multimesh=multi
        node.position=center
        node.visibility_range_end=CULL_DISTANCE
        node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(node)
        batches.append(node)
    print("REBORN gravel: ",origins.size()," pebbles, ",batches.size()," culled cells, ",pebble_triangles," tris/pebble")
