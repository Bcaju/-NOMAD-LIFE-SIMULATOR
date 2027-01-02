extends Node3D
var terrain_body: StaticBody3D
var tree_count := 0
var rock_count := 0
var border_count := 0

func body_shape(label: String, shape: Shape3D, at: Vector3, layer: int) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.name=label
    body.collision_layer=layer
    body.collision_mask=0
    var collider := CollisionShape3D.new()
    collider.shape=shape
    body.add_child(collider)
    body.position=at
    add_child(body)
    return body

func populate(world: Node3D) -> void:
    # Godot's concave static collision uses the same indexed triangles as the visible valley.
    terrain_body=body_shape("TerrainTriangles",world.terrain_mesh.create_trimesh_shape(),Vector3.ZERO,1)
    for tr: Transform3D in world.woodland.shadow_trees:
        var trunk := CylinderShape3D.new()
        trunk.radius=0.19*tr.basis.x.length()
        trunk.height=3.2*tr.basis.y.length()
        body_shape("TreeTrunk_%d"%tree_count,trunk,tr.origin+Vector3.UP*(trunk.height*0.5-0.10),2)
        tree_count+=1
    # Exact convex hull of the existing two large outcrop variants (not individual pebbles).
    var rock_factory = preload("res://stone_mesh.gd")
    var variants: Array[PackedVector3Array]=[]
    for seed_value in [782,783]:
        variants.append(rock_factory.make(seed_value,false,true).surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
    for tr: Transform3D in world.woodland.shadow_rocks:
        var points := PackedVector3Array()
        for vertex in variants[rock_count%2]:
            points.append(tr.basis*vertex)
        var hull := ConvexPolygonShape3D.new()
        hull.points=points
        body_shape("Outcrop_%d"%rock_count,hull,tr.origin,2)
        rock_count+=1
    # The surrounding visual backdrop is not drivable; inside edge of walls at playable bounds.
    for spec in [
        [Vector3(-world.HALF_X-0.5,75,0),Vector3(1,300,world.HALF_Z*2+2)],
        [Vector3(world.HALF_X+0.5,75,0),Vector3(1,300,world.HALF_Z*2+2)],
        [Vector3(0,75,-world.HALF_Z-0.5),Vector3(world.HALF_X*2+2,300,1)],
        [Vector3(0,75,world.HALF_Z+0.5),Vector3(world.HALF_X*2+2,300,1)]
    ]:
        var wall := BoxShape3D.new()
        wall.size=spec[1]
        body_shape("ValleyBoundary_%d"%border_count,wall,spec[0],2)
        border_count+=1
