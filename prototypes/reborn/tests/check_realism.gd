extends SceneTree
const SCENE=preload("res://immersion.tscn")
const Geometry=preload("res://vehicle_geometry.gd")
var failures:=0
var checks:=0
var world: Node3D
var car: RigidBody3D

func _initialize() -> void:
    call_deferred("run")

func check(condition: bool,message: String) -> void:
    checks+=1
    if not condition:
        failures+=1
        push_error(message)

func matches(parent: Node,name_hint: String) -> Array[Node]:
    var out: Array[Node]=[]
    for child in parent.get_children():
        if str(child.get_meta("detail_label",str(child.name))).begins_with(name_hint):
            out.append(child)
        out.append_array(matches(child,name_hint))
    return out

func mesh_stats(parent: Node) -> Vector2i:
    var counts:=Vector2i.ZERO
    if parent is MeshInstance3D and parent.mesh!=null:
        counts.x=1
        var m: Mesh=parent.mesh
        for i in range(m.get_surface_count()):
            var arrays: Array=m.surface_get_arrays(i)
            var n: int=arrays[Mesh.ARRAY_INDEX].size() if arrays[Mesh.ARRAY_INDEX]!=null else 0
            counts.y+=int((n if n>0 else arrays[Mesh.ARRAY_VERTEX].size())/3.0)
    if parent is MultiMeshInstance3D and parent.multimesh!=null:
        var multi: MultiMesh=parent.multimesh
        var m: Mesh=multi.mesh
        counts.x=1
        if m!=null:
            for i in range(m.get_surface_count()):
                var arrays: Array=m.surface_get_arrays(i)
                var n: int=arrays[Mesh.ARRAY_INDEX].size() if arrays[Mesh.ARRAY_INDEX]!=null else 0
                counts.y+=multi.instance_count*int((n if n>0 else arrays[Mesh.ARRAY_VERTEX].size())/3.0)
    for child in parent.get_children():
        counts+=mesh_stats(child)
    return counts

func run() -> void:
    var m:=Geometry.rounded_box(Vector3(0.5,0.28,0.8),0.08)
    var arrays:=m.surface_get_arrays(0)
    var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
    var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
    var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
    check(vertices.size()>100 and indices.size()>600,"Rounded geometry has subdivided bevels")
    check(normals.size()==vertices.size(),"Analytic normals supplied")
    var valid:=true
    for i in range(vertices.size()):
        if not vertices[i].is_finite() or not normals[i].is_finite() or absf(normals[i].length()-1.0)>0.001:
            valid=false
    check(valid,"Finite unit bevel normals")
    var box_bounds:=m.get_aabb()
    check(box_bounds.size.distance_to(Vector3(0.5,0.28,0.8))<0.002,"Beveled geometry preserves AABB")
    var correct_winding:=true
    for i in range(0,indices.size(),3):
        var a: Vector3=vertices[indices[i]]
        var b: Vector3=vertices[indices[i+1]]
        var c: Vector3=vertices[indices[i+2]]
        var normal: Vector3=normals[indices[i]]
        if (c-a).cross(b-a).dot(normal)<=0.0:
            correct_winding=false
    check(correct_winding,"Bevel winding is outward")
    world=SCENE.instantiate()
    root.add_child(world)
    car=world.vehicle
    world.clock_running=false
    car.override_controls=true
    car.test_controls=Vector3(0,0,1)
    for i in range(90):
        await physics_frame
    var model: Node3D=car.model
    check(model.paint.clearcoat_enabled and model.paint.metallic>0.25,"Layered painted finish")
    check(model.dash.normal_enabled and model.rubber.normal_enabled and model.seat.normal_enabled,"Normal microtexture on cabin, seat and tires")
    check(model.grain.get_size()==Vector2(128,128),"Bounded procedural normal texture")
    check(model.detail_count>=65,"Rounded vehicle detail meshes")
    check(matches(model.shell,"Continuous wheel arch").size()==4,"Four continuous wheel arch meshes")
    check(matches(model.shell,"Machined headlamp bezel").size()==2,"Headlight assemblies")
    check(matches(model.shell,"Rear reverse lens").size()==2 and matches(model.shell,"Rear indicator lens").size()==2,"Independent rear lens materials")
    check(matches(model.panels["hood"],"Pressed bonnet shoulder").size()==2,"Bonnet contours move with hinge")
    check(matches(model.panels["cargo"],"Cargo upper window frame").size()==1,"Cargo glass frame moves with hinge")
    for key in ["driver","passenger","rear_left","rear_right"]:
        check(matches(model.panels[key],"Door upholstery insert").size()==1 and matches(model.panels[key],"Inside door pull").size()==1,"Attached door trim "+key)
    check(matches(model.shell,"Climate rotary knob").size()==3 and matches(model.shell,"Driver pedal").size()==2,"Cabin detail systems")
    check(matches(model.shell,"Seat fabric inset").size()==2,"Two detailed seats")
    var stats:=mesh_stats(model)
    var traveler_stats:=mesh_stats(world.player)
    print("Realism geometry: vehicle nodes ",stats.x,", triangles ",stats.y,"; traveler nodes ",traveler_stats.x,", triangles ",traveler_stats.y)
    check(stats.x<680 and stats.y<250000,"Bounded vehicle geometry")
    check(traveler_stats.x<120 and traveler_stats.y<95000,"Bounded traveler geometry")
    check(world.player.knees.size()==2 and world.player.elbows.size()==2 and world.player.boots.size()==2,"Articulated knees elbows and boots")
    check(world.try_exit(),"Exit on actual terrain")
    world.player.motion_override=true
    world.player.test_motion=Vector2(-1,0)
    var moved_joint:=false
    var start: Vector3=world.player.global_position
    for i in range(75):
        await physics_frame
        if absf(world.player.knees[0].rotation.x)>0.15 or absf(world.player.knees[1].rotation.x)>0.15:
            moved_joint=true
    check(moved_joint and world.player.global_position.distance_to(start)>2.0,"Animated knee cycle during actual movement")
    print("REBORN Realism checks: ","PASS" if failures==0 else "FAIL"," (",checks," checks)")
    car.engine_running=false
    car.engine_audio.update_engine(0.1,0,0,false,false)
    await process_frame
    # Give the audio mixer real wall time to release voices before freeing the scene.
    OS.delay_msec(150)
    await process_frame
    world.queue_free()
    await process_frame
    OS.delay_msec(100)
    await process_frame
    quit(0 if failures==0 else 1)
