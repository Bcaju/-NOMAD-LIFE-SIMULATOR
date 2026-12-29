extends RefCounted

# Geometry is shared across streamed chunks. Units are metres.
const TYPES:=["Pines","Larches","Willows","Granite","Meadow"]
const RANGE:=[285.,260.,135.,175.,62.]
var meshes:Array[ArrayMesh]=[]

var canopy:=ShaderMaterial.new()

func _init() -> void:
    canopy.shader=preload("res://assets/textures/terrain/canopy.gdshader")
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
            # Radial sprays with drooping tips and gaps between whorls.
            var tint:=Color("#336c45") if kind==0 else Color("#96a44e")
            for j in 46:
                var t:=j/46.
                var angle:=j*2.39996
                var reach:=(.24+1.95*pow(1.-t,.68))*(.87+.16*sin(j*4.1))
                var axis:=Vector3(cos(angle),0,sin(angle))
                var root:=Vector3(0,1.9+6.35*t,0)
                var tip:=root+axis*reach+Vector3.UP*(.24-.35*reach)
                var mid:=root.lerp(tip,.57)
                var wing:=Vector3(-axis.z,0,axis.x)*reach*(.43 if kind==0 else .32)
                var ridge:=mid+Vector3.UP*(.27+reach*.27)
                var leaf:=tint.lightened(.12*t+.045*sin(angle))
                for side in [-1.,1.]:
                    var edge:Vector3=mid+wing*side
                    st.set_color(leaf.darkened(.32))
                    st.add_vertex(root)
                    st.add_vertex(edge)
                    st.set_color(leaf)
                    st.add_vertex(ridge)
                    st.add_vertex(ridge)
                    st.add_vertex(edge)
                    st.add_vertex(tip)
            crown(st,Vector3(0,7.66,0),.46,1.13,tint.lightened(.16))
        elif kind==2:
            for j in 6:
                var root:=Vector3(cos(j*2.4),0,sin(j*2.4))*.66
                crown(st,root-Vector3.UP*.24,.83,1.68+.47*sin(j*4.),Color("#779348").darkened(j*.05),j)
        elif kind==3:
            # Fractured talus shares the outcrop mesh and its visibility budget.
            for j in 11:
                var r:=.22+.16*cos(j*3.7)
                var foot:=Vector3(cos(j*2.4),0,sin(j*2.4))*(1.95+.64*sin(j*4.6))
                crown(st,foot-Vector3.UP*r*.46,r,r*1.7,Color("#827a70").lightened(.07*sin(j)),j,.57)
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
    if absf(x+360.)<98 and absf(z)<7: return -1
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
    # Populate after the primary pass so a sapling never moves an existing tree.
    if not light:
        for kind in 2:
            var adults:int=groups[kind].size()
            for j in range(0,adults,2):
                var anchor:Vector3=groups[kind][j].origin+o
                for n in 2:
                    var angle:=rng.randf_range(0.,TAU)
                    var p:=anchor+Vector3(cos(angle),0,sin(angle))*rng.randf_range(2.8,5.5)
                    if p.x<o.x or p.x>=o.x+100 or p.z<o.z or p.z>=o.z+100: continue
                    var type:=habitat(t,p.x,p.z)
                    if type!=0 and type!=1: continue
                    p.y=t.terrain_height(p.x,p.z)
                    var scale_:=rng.randf_range(.37,.76)
                    groups[type].append(Transform3D(Basis(Vector3.UP,angle).scaled(Vector3.ONE*scale_),p-o))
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
        if k<2 and not light: node.material_override=canopy
        node.visibility_range_end=RANGE[k]
        node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        body.add_child(node)
