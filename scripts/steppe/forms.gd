extends RefCounted

# Bake solid-colour parts into a single indexed surface per moving group.
var st:=SurfaceTool.new()
var primitives:={}
var meshes:={}
var paint:=StandardMaterial3D.new()

func _init() -> void:
    paint.vertex_color_use_as_albedo=true
    paint.roughness=0.86
    st.begin(Mesh.PRIMITIVE_TRIANGLES)

func part(kind:String,p:Vector3,d:Vector3,c:Color,r:=Vector3.ZERO,sway:=false) -> void:
    if not primitives.has(kind):
        var mesh:PrimitiveMesh
        if kind=="oval":
            var ball:=SphereMesh.new()
            ball.radial_segments=10
            ball.rings=5
            mesh=ball
        elif kind=="box":
            mesh=BoxMesh.new()
        else:
            var drum:=CylinderMesh.new()
            drum.radial_segments=12
            drum.height=1
            drum.bottom_radius=0.5
            drum.top_radius=0.04 if kind=="cone" else (0.33 if kind=="coat" else 0.5)
            mesh=drum
        primitives[kind]=mesh.get_mesh_arrays()
    var arrays:Array=primitives[kind]
    var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
    var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
    var rot:=Basis.from_euler(r)
    st.set_color(c)
    for i in arrays[Mesh.ARRAY_INDEX]:
        if sway: st.set_color(Color(c,1.-clampf(points[i].y+.5,0.,1.)))
        st.set_normal(rot*(normals[i]/d).normalized())
        st.add_vertex(p+rot*(points[i]*d))

func oval(p:Vector3,d:Vector3,c:Color,x:=0.0) -> void:
    part("oval",p,d,c,Vector3(x,0,0))

func box(p:Vector3,d:Vector3,c:Color,z:=0.0) -> void:
    part("box",p,d,c,Vector3(0,0,z))

func finish(parent:Node3D,key:String,limit:=90.0) -> MeshInstance3D:
    if not meshes.has(key):
        st.index()
        meshes[key]=st.commit()
    st.clear()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var item:=MeshInstance3D.new()
    item.mesh=meshes[key]
    item.material_override=paint
    item.visibility_range_end=limit
    item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(item)
    return item
