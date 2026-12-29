extends RefCounted

# Geometry is shared across streamed chunks. Units are metres.
const TYPES:=["Pines","Larches","Willows","Granite","Meadow"]
const RANGE:=[285.,260.,135.,175.,62.]
var meshes:Array[ArrayMesh]=[]

func _init() -> void:
    var mat:=StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo=true
    mat.roughness=1.
    mat.cull_mode=BaseMaterial3D.CULL_DISABLED
    for kind in TYPES.size():
        var st:=SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        st.set_material(mat)
        if kind<2:
            crown(st,Vector3(0,-.7,0),.18,8.,Color("#715033"))
            for j in 6:
                var base:=Vector3(.09*sin(j*2.),1.55+j*1.14,.1*cos(j*2.))
                var tint:=Color("#245638") if kind==0 else Color("#929a38")
                crown(st,base,(2.05-j*.25)*(1.-kind*.19),2.9,tint.lightened(.032*j),j*.71)
        elif kind==2:
            for j in 6:
                var root:=Vector3(cos(j*2.4),0,sin(j*2.4))*.66
                crown(st,root-Vector3.UP*.24,.83,1.68+.47*sin(j*4.),Color("#779348").darkened(j*.05),j)
        elif kind==3:
            for j in 4:
                var base:=Vector3(cos(j*2.4)*j*.72,-.74,sin(j*2.4)*j*.63)
                crown(st,base,2.-j*.28,3.7-j*.72,Color("#948a79").darkened(.06*j),j,.61)
        else:
            for j in 8:
                var root:=Vector3(cos(j*2.4),0,sin(j*2.4))*j*.095
                var h:=.26+.1*sin(j*4.)
                crown(st,root-Vector3.UP*.08,.042,h+.14,Color("#819043"))
                crown(st,root+Vector3.UP*h,.065,.07,Color("#ffd455") if j%3 else Color("#eee3ff"),j,.59)
        st.generate_normals()
        meshes.append(st.commit())

func crown(st:SurfaceTool,p:Vector3,r:float,h:float,tint:Color,phase:=0.,cap:=.035) -> void:
    var count:=5 if r<.1 else 9
    for i in count:
        var a:=phase+TAU*i/count
        var b:=phase+TAU*(i+1)/count
        var u:=Vector3(cos(a),0,sin(a))*r*(1.+.16*sin(5.*a))
        var v:=Vector3(cos(b),0,sin(b))*r*(1.+.16*sin(5.*b))
        var peak:=p+Vector3.UP*h+Vector3.RIGHT*r*.17
        st.set_color(tint.darkened(.27))
        st.add_vertex(p+u)
        st.add_vertex(p+v)
        st.set_color(tint)
        st.add_vertex(peak+u*cap)
        st.add_vertex(peak+u*cap)
        st.set_color(tint.darkened(.27))
        st.add_vertex(p+v)
        st.set_color(tint)
        st.add_vertex(peak+v*cap)
        if cap>.1:
            st.add_vertex(peak+u*cap)
            st.add_vertex(peak+v*cap)
            st.add_vertex(peak+Vector3.UP*h*.095)

func habitat(t,x:float,z:float) -> int:
    if x> -58 or x< -740 or absf(z)>410: return -1
    var gap:=absf(z-t.trip_center(x))
    var bank:=absf(x+360.-12.*sin(z*.015))
    if gap<4 or bank<7 or Vector2(x+120,z-220).length()<32: return -1
    if Vector2(x+457,z-110).length()<42 or (x< -395 and x> -445 and gap<25): return -1
    if t.SurfaceProfile.road_distance(x,z)<9 or t.SurfaceProfile.paved(x,z): return -1
    if bank<17: return 2 if gap>14 else -1
    if gap<16: return 4
    var grove:float=t.hills.get_noise_2d(x*1.65,z*1.65)
    if grove< -.38 and gap>23: return 3
    if grove>-.08 and gap>19: return 0 if grove>.18 else 1
    return -1

func scatter(t,body:StaticBody3D,seed_value:int,light:bool) -> void:
    var o:=body.position
    if o.x>0 or o.x< -800 or absf(o.z)>500: return
    var groups:=[[],[],[],[],[]]
    var rng:=RandomNumberGenerator.new()
    rng.seed=seed_value
    for i in (38 if light else 116):
        var x:=o.x+rng.randf_range(0,100)
        var z:=o.z+rng.randf_range(0,100)
        if i%3==0:
            z=t.trip_center(x)+rng.randf_range(4.,11.)*(1 if i%2 else -1)
            if z<o.z or z>=o.z+100: continue
        var k:=habitat(t,x,z)
        if k<0 or (k==3 and i%4!=0): continue
        var y:float=t.terrain_height(x,z)
        var size:=rng.randf_range(.65,1.32)
        var basis:=Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3(size,size*rng.randf_range(.8,1.2),size))
        groups[k].append(Transform3D(basis,Vector3(x,y,z)-o))
    for k in groups.size():
        if groups[k].is_empty(): continue
        var batch:=MultiMesh.new()
        batch.transform_format=MultiMesh.TRANSFORM_3D
        batch.mesh=meshes[k]
        batch.instance_count=groups[k].size()
        for i in batch.instance_count: batch.set_instance_transform(i,groups[k][i])
        var node:=MultiMeshInstance3D.new()
        node.name=TYPES[k]
        node.multimesh=batch
        node.visibility_range_end=RANGE[k]
        node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        body.add_child(node)
