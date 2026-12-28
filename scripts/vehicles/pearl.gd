extends Node3D

# Cross sections along +Z, in metres. Wheel physics stays on the shared chassis.
const WHITE := Color("#e3e5e6")
const BLACK := Color("#14181d")
const PANE := Color("#162736")
const GLASS := Color("#263343")
const METAL := Color("#aeb6bf")
const LENS := Color("#cedfeb")
const RED := Color("#bc2332")
var surfaces := {}
var door_faces:={"Door":{},"Passenger":{}}
var hood_faces:={}
var panels:Dictionary={}
var hinges:Dictionary={}
var original_hood:ArrayMesh
var film:=ShaderMaterial.new()

func sync_panels(garage:Dictionary) -> void:
    sync_hatch(garage.Boot.rotation.x)
    for key in panels:
        var part:MeshInstance3D=panels[key]
        var rot:Basis=garage[key].basis
        if part.basis.is_equal_approx(rot): continue
        var hinge:Vector3=hinges[key]
        part.transform=Transform3D(rot,hinge-rot*hinge)

# Keep every panel vertex in chassis coordinates for damage and road deposits.
func block(center:Vector3,size:Vector3,col:Color) -> void:
    for axis in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
        var u:=Vector3(axis.z,axis.x,axis.y)*size*0.5
        var v:=Vector3(axis.y,axis.z,axis.x)*size*0.5
        for sign_ in [-1,1]:
            var n:Vector3=axis*sign_
            var c:=center+n*size*0.5
            quad(col,c-u-v,c+u-v,c+u+v,c-u+v,n)

func cabin_and_motor() -> void:
    block(Vector3(0,-0.31,0.36),Vector3(1.94,0.095,1.27),BLACK)
    block(Vector3(0,0.245,0.99),Vector3(1.82,0.25,0.32),BLACK)
    for side in [-1,1]:
        var x:float=side*0.48
        block(Vector3(x,-0.12,0.21),Vector3(0.59,0.16,0.55),GLASS)
        block(Vector3(x,0.19,-0.054),Vector3(0.56,0.63,0.126),BLACK)
        block(Vector3(x,0.61,-0.054),Vector3(0.31,0.18,0.13),BLACK)
    var trim:=Color("#757676") if second_gen else Color("#42494e")
    block(Vector3(0,.386,.934),Vector3(.45,.078,.18),trim)
    block(Vector3(0,.386,.833),Vector3(.395,.052,.024),BLACK)
    block(Vector3(0,.329,-.94),Vector3(1.59,.52,.169),trim)
    for side in [-1,1]:
        block(Vector3(.526*side,.645,-.94),Vector3(.292,.16,.144),trim)
    var hub:=Vector3(.48,.442,.607)
    for i in 24:
        var a:=TAU*i/24
        var b:=TAU*(i+1)/24
        var u:=Vector3(cos(a),sin(a),0)
        var v:=Vector3(cos(b),sin(b),0)
        quad(BLACK,hub+u*.158,hub+v*.158,hub+v*.194,hub+u*.194,Vector3.BACK)
    block(hub,Vector3(.348,.052,.046),BLACK)
    block(hub,Vector3(.141,.107,.055),trim)
    block(Vector3(0,0.008,1.75),Vector3(1.51,0.09,0.94),BLACK)
    block(Vector3(0.24,0.15,1.74),Vector3(0.63,0.19,0.59),BLACK)
    block(Vector3(-0.36,0.14,1.78),Vector3(0.4,0.18,0.45),METAL)
    for i in (4 if second_gen else 6):
        block(Vector3(0.24,0.252,1.54+i*(0.11 if second_gen else 0.07)),Vector3(0.47,0.014,0.022),METAL)
    block(Vector3(-0.11,0.218,1.81),Vector3(0.19,0.03,0.039),Color("#ee731b"))

var hatch_surfaces := {}
var hatch:MeshInstance3D
var pivot:Vector3

func sync_hatch(angle:float) -> void:
    if is_equal_approx(hatch.rotation.x,angle): return
    var rot:=Basis(Vector3.RIGHT,angle)
    hatch.transform=Transform3D(rot,pivot-rot*pivot)

var rims := []
var second_gen := false
const RUBBER := Color("#242427")

func face(col:Color,a:Vector3,b:Vector3,c:Vector3,out:Vector3) -> void:
    if not surfaces.has(col):
        var builder := SurfaceTool.new()
        builder.begin(Mesh.PRIMITIVE_TRIANGLES)
        surfaces[col]=builder
    var st:SurfaceTool=surfaces[col]
    var n := (c-a).cross(b-a)
    if n.length_squared()<1e-14: return
    if n.dot(out)<0:
        var tmp := b
        b=c
        c=tmp
    for point in [a,b,c]: st.add_vertex(point)

func quad(col:Color,a:Vector3,b:Vector3,c:Vector3,d:Vector3,out:Vector3) -> void:
    face(col,a,b,c,out)
    face(col,a,c,d,out)

func finish(parent:Node3D,two_sided:=false) -> void:
    var mesh := ArrayMesh.new()
    for col in surfaces:
        var st:SurfaceTool=surfaces[col]
        var mat := StandardMaterial3D.new()
        if two_sided: mat.cull_mode=BaseMaterial3D.CULL_DISABLED
        mat.albedo_color=Color("#ededec") if second_gen and col==WHITE else col
        mat.roughness=0.18 if col in [GLASS,LENS,METAL] else 0.39
        mat.metallic=0.53 if col==METAL else 0.12
        if col==WHITE:
            mat.metallic=0.31
            mat.roughness=0.23
        if col==GLASS:
            mat.metallic=0.52
            mat.rim_enabled=true
            mat.rim=0.28
            mat.rim_tint=0.33
        if col==PANE:
            mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
            mat.cull_mode=BaseMaterial3D.CULL_DISABLED
            mat.albedo_color=Color(PANE,.49 if second_gen else .54)
            mat.roughness=.14
            mat.metallic=.21
        mat.emission_enabled=col!=PANE
        mat.emission=mat.albedo_color
        mat.emission_energy_multiplier=0.63 if col in [RED,LENS] else 0.17
        st.set_material(mat)
        st.generate_normals()
        st.index()
        st.commit(mesh)
    var part := MeshInstance3D.new()
    part.mesh=mesh
    parent.add_child(part)
    surfaces.clear()

func point(z:float,x:float,y:float) -> Vector3:
    return Vector3(x,y,z)

func width(z:float) -> float:
    return 1.025-0.18*pow(absf(z)/2.28,8)

func belt(z:float) -> float:
    return 0.445-0.053*z-0.15*pow(maxf(z,0)/2.28,5)

func floor_at(z:float) -> float:
    var dz := absf(absf(z)-1.35)
    return -0.16+sqrt(maxf(0,0.45*0.45-dz*dz)) if dz<0.45 else -0.38

func side_row(z:float,s:float) -> Array:
    var w := width(z)
    var h := belt(z)
    var low := floor_at(z)
    return [point(z,s*(w-0.105),low),point(z,s*(w-0.032),low+0.016),
        point(z,s*w,lerpf(low,h,0.43)),point(z,s*w,lerpf(low,h,0.86)),
        point(z,s*(w-0.042),h),point(z,s*(w-0.155),h+0.028)]

# Z, roof height and glazing width at each station
const ROOF := [[-2.27,0.57,0.68],[-2.05,0.63,0.78],[-1.59,0.81,0.825],
    [-1.12,0.964,0.82],[-0.77,1.036,0.815],[-0.42,1.065,0.81],
    [-0.15,1.058,0.80],[0.12,1.013,0.797],[0.32,0.954,0.795],
    [0.65,0.817,0.812],[0.92,0.68,0.835],[1.29,0.436,0.866],
    [1.74,0.359,0.83],[2.09,0.282,0.766],[2.28,0.221,0.69]]

func roof_row(i:int,s:float) -> Array:
    var r:Array=ROOF[i]
    var z:float=r[0]
    var h:float=r[1]
    if second_gen: h+=[0,0.01,0.04,0.06,0.09,0.09,0.086,0.072,0.058,0.05,0.03,0.02,0,0,0][i]
    var w:float=r[2]
    var row := side_row(z,s)
    var shoulder:Vector3=row[4]
    var edge := point(z,s*w,h)
    return [shoulder,shoulder.lerp(edge,0.09),shoulder.lerp(edge,0.89),edge,
        point(z,s*w*0.92,h+0.031),point(z,s*w*0.62,h+0.048),point(z,0,h+0.058)]

func skin(s:float) -> void:
    var shell:=surfaces
    var door:Dictionary=door_faces["Door" if s>0 else "Passenger"]
    var prev := side_row(-2.27,s)
    for i in range(1,229):
        var z := lerpf(-2.27,2.28,i/228.0)
        var row := side_row(z,s)
        if z> -0.15 and z<=0.92: surfaces=door
        for j in 4:
            quad(WHITE,prev[j],prev[j+1],row[j+1],row[j],Vector3(s,0.15,0))
        surfaces=shell
        if absf(absf(z)-1.35)<0.47:
            var low_a := Vector3(s*0.69,-0.36,prev[0].z)
            var low_b := Vector3(s*0.69,-0.36,row[0].z)
            quad(BLACK,prev[0],row[0],low_b,low_a,Vector3.RIGHT*s)
        quad(BLACK,prev[0],row[0],point(z,0,-0.34),point(z-0.02,0,-0.34),Vector3.DOWN)
        prev=row
    for i in range(1,ROOF.size()):
        var a := roof_row(i-1,s)
        var b := roof_row(i,s)
        for j in 6:
            var color := WHITE
            if j==1 and i>=3 and i<=11: color=PANE
            if j>=4 and (i in [2,3,4,9,10,11]): color=PANE
            if j==0 and i in range(3,12): color=BLACK
            var fixed:=surfaces
            if i<=4 and j>=4: surfaces=hatch_surfaces
            elif i>=12 and j>=4: surfaces=hood_faces
            elif i>=7 and i<=10 and j<=2: surfaces=door
            quad(color,a[j],a[j+1],b[j+1],b[j],Vector3(s,0.22,0) if j<3 else Vector3.UP)
            surfaces=fixed
    for i in [3,6,10]:
        var a := roof_row(i,s)
        var offset := Vector3(s*0.009,0,0)
        var t := Vector3(0,0,0.042 if i==6 else 0.019)
        quad(BLACK,a[1]+offset-t,a[2]+offset-t,a[2]+offset+t,a[1]+offset+t,Vector3.RIGHT*s)
    for z in [-0.91,-0.15,0.92]:
        for j in 3:
            var a := side_row(z,s)
            var d := Vector3(s*0.004,0,0)
            var t := Vector3.BACK*0.007
            quad(BLACK,a[j+1]+d,a[j+2]+d,a[j+2]+d+t,a[j+1]+d+t,Vector3.RIGHT*s)
    for z in [-0.75,0.0]:
        if z==0.0: surfaces=door
        oval(Vector3(s*1.024,belt(z)-0.083,z),Vector3(0.026,0.033,0.104),BLACK)
        oval(Vector3(s*1.044,belt(z)-0.077,z),Vector3(0.025,0.024,0.108),WHITE)
    surfaces=shell
    # Rolled arch lips and rocker joint follow each wheel opening.
    for axle in [-1.35,1.35]:
        for step in 18:
            var a:=PI*step/18
            var b:=PI*(step+1)/18
            var corners:Array[Vector3]=[]
            for pair in [[a,0.45],[b,0.45],[b,0.475],[a,0.475]]:
                var z:float=axle+cos(pair[0])*pair[1]
                corners.append(Vector3(s*(width(z)+0.004),-0.16+sin(pair[0])*pair[1],z))
            quad(WHITE,corners[0],corners[1],corners[2],corners[3],Vector3.RIGHT*s)
    surfaces=door
    block(Vector3(s*0.977,0.019,0.36),Vector3(0.061,0.58,0.961),BLACK)
    block(Vector3(s*0.922,0.144,0.36),Vector3(0.066,0.047,0.42),METAL)
    oval(Vector3(s*1.015,0.489,0.879),Vector3(0.087,0.067,0.065),BLACK)
    var cap=preload("res://scripts/vehicles/mirror_cap.gd")
    var mount:=Vector3(s*1.121,0.56,0.883)
    var dims:=Vector3(0.266,0.144,0.156)
    for i in range(0,cap.INDEX.size(),3):
        var a:Vector3=mount+cap.POINTS[cap.INDEX[i]]*dims
        var b:Vector3=mount+cap.POINTS[cap.INDEX[i+1]]*dims
        var c:Vector3=mount+cap.POINTS[cap.INDEX[i+2]]*dims
        face(WHITE,a,b,c,(a+b+c)/3-mount)
    oval(Vector3(s*1.123,0.555,0.826),Vector3(0.115,0.06,0.054),GLASS)
    surfaces=shell

func oval(p:Vector3,r:Vector3,col:Color) -> void:
    for i in 8:
        var a := PI*i/8-PI/2
        var b := a+PI/8
        for j in 16:
            var q := TAU*j/16
            var u := Vector3(cos(q),0,sin(q))
            var v := Vector3(cos(q+TAU/16),0,sin(q+TAU/16))
            var up := Vector3.UP
            quad(col,p+r*(u*cos(a)+up*sin(a)),p+r*(v*cos(a)+up*sin(a)),p+r*(v*cos(b)+up*sin(b)),p+r*(u*cos(b)+up*sin(b)),u*cos(a+0.19)+up*sin(a+0.19))

func end_panel(front:bool,s:float) -> void:
    var z := 2.28 if front else -2.27
    var out := Vector3.BACK if front else Vector3.FORWARD
    var row := side_row(z,s)
    var roof := roof_row(14 if front else 0,s)
    var chain := row.slice(0,4)+roof
    var center := point(z,0,-0.02)
    if front:
        for j in chain.size()-1: face(WHITE,center,chain[j],chain[j+1],out)
    else:
        var sill:=point(z,s*0.626,0.07)
        var mid:=point(z,0,0.07)
        for j in 8: face(WHITE,sill,chain[j],chain[j+1],out)
        quad(WHITE,center,chain[0],sill,mid,out)
        # Recessed load floor, rear seat and inner wheel housings.
        var inner:=point(-0.83,s*0.626,0.07)
        quad(BLACK,mid,sill,inner,point(-0.83,0,0.07),Vector3.UP)
        quad(BLACK,sill,inner,inner+Vector3.UP*0.5,chain[8],Vector3.LEFT*s)
        quad(BLACK,inner,point(-0.83,0,0.07),point(-0.83,0,0.77),inner+Vector3.UP*0.7,out)
        var fixed:=surfaces
        surfaces=hatch_surfaces
        quad(WHITE,mid,sill,chain[8],point(z,0,chain[8].y),out)
        quad(WHITE,point(z,0,chain[8].y),chain[8],chain[9],chain[10],out)
        quad(GLASS,point(-2.28,0,0.34),point(-2.28,s*0.61,0.34),point(-2.28,s*0.61,0.544),point(-2.28,0,0.544),out)
        surfaces=fixed
    face(WHITE,center,chain[0],point(z,0,-0.38),out)
    if front:
        var x := s*0.667
        var y := 0.161 if second_gen else 0.182
        oval(point(2.335,x,y),Vector3(0.066,0.065,0.013),BLACK)
        oval(point(2.347,x,y),Vector3(0.053,0.052,0.011),METAL)
        oval(point(2.357,x,y),Vector3(0.035,0.035,0.008),GLASS)
        oval(point(2.365,x-0.011,y+0.014),Vector3(0.016,0.016,0.004),Color.WHITE)
        # Continuous dark lens surround from bumper to the outer hood shoulder.
        var heel:=point(2.33,s*0.423,0.081)
        var lower:=point(2.326,s*0.819,0.086)
        var wing:=point(1.79 if second_gen else 1.69,s*1.035,0.38)
        var upper:=point(2.331,s*0.604,0.276)
        var edge:=point(2.319,s*0.829,0.286)
        quad(GLASS,heel,lower,edge,upper,out)
        quad(GLASS,lower,point(2.065,s*1.021,0.175),wing,edge,Vector3.RIGHT*s)
        quad(METAL,heel.lerp(upper,0.15)+out*0.007,lower.lerp(edge,0.15)+out*0.007,edge.lerp(lower,0.22)+out*0.007,upper.lerp(heel,0.14)+out*0.007,out)
        var offset:=Vector3.RIGHT*s*0.009
        quad(LENS,lower.lerp(edge,0.28)+offset,point(2.055,s*1.034,0.211),wing.lerp(edge,0.18)+offset,edge.lerp(lower,0.16)+offset,Vector3.RIGHT*s)
        oval(point(2.345,s*0.767,0.186),Vector3(0.037,0.055,0.012),LENS)
    if front and second_gen:
        quad(BLACK,point(2.291,0,-0.26),point(2.291,s*0.543,-0.26),point(2.291,s*0.598,-0.102),point(2.291,0,-0.102),out)
        quad(GLASS,point(2.293,0,0.073),point(2.293,s*0.405,0.115),point(2.293,s*0.464,0.181),point(2.293,0,0.159),out)
        var tip := point(2.305,s*0.469,0.071)
        var corner := point(2.305,s*0.803,0.109)
        var crown := point(2.305,s*0.783,0.254)
        face(LENS,tip,corner,crown,out)
        face(LENS,corner,crown,point(1.88,s*1.025,0.333),Vector3.RIGHT*s)
        oval(point(2.318,s*0.683,0.152),Vector3(0.066,0.043,0.019),Color.WHITE)
        oval(point(2.294,s*0.706,-0.173),Vector3(0.055,0.055,0.019),METAL)
    elif front:
        quad(BLACK,point(2.288,0,-0.32),point(2.288,s*0.684,-0.32),point(2.288,s*0.524,-0.048),point(2.288,0,-0.048),out)
        for i in 4:
            var y := -0.295+i*0.061
            var x := s*(0.638-i*0.035)
            quad(GLASS,point(2.294,0,y),point(2.294,x,y),point(2.294,x,y+0.009),point(2.294,0,y+0.009),out)
        quad(BLACK,point(2.29,s*0.085,0.123),point(2.29,s*0.126,0.072),point(2.29,s*0.41,0.102),point(2.29,s*0.456,0.148),out)
        quad(GLASS,point(2.29,s*0.682,-0.055),point(2.29,s*0.793,-0.044),point(2.29,s*0.757,-0.237),point(2.29,s*0.728,-0.22),out)
        oval(point(2.291,s*0.742,-0.117),Vector3(0.03,0.061,0.012),LENS)
        var a := point(2.305,s*0.47,0.128)
        var b := point(2.305,s*0.79,0.115)
        var c := point(2.297,s*0.8,0.242)
        var d := point(2.302,s*0.59,0.248)
        var margin := Vector3(0,0.013,0)
        quad(GLASS,a-margin,b-margin,c+margin,d+margin,out)
        var push := Vector3.BACK*0.004
        quad(LENS,a+push,b+push,c+push,d+push,out)
        quad(GLASS,b-margin,c+margin,point(1.77,s*1.021,0.37),point(2.065,s*0.984,0.175),Vector3.RIGHT*s)
        quad(LENS,b+push,c+push,point(1.785,s*1.03,0.367),point(2.065,s*0.992,0.181),Vector3.RIGHT*s)
        quad(GLASS,point(2.3,0,0.27),point(2.3,s*0.59,0.248),point(2.3,s*0.59,0.257),point(2.3,0,0.278),out)
        quad(METAL,point(2.296,0,-0.334),point(2.296,s*0.69,-0.334),point(2.296,s*0.69,-0.319),point(2.296,0,-0.319),out)
        quad(LENS,b,c,point(1.81,s*1.028,0.35),point(2.065,s*0.993,0.197),Vector3.RIGHT*s)
        for x in [0.61,0.738]:
            oval(point(2.307,s*x,0.184),Vector3(0.051,0.048,0.017),METAL)
            oval(point(2.322,s*x,0.187),Vector3(0.03,0.031,0.009),Color.WHITE)
    else:
        quad(RED,point(-2.29,s*0.63,0.05),point(-2.29,s*0.817,0.09),point(-2.29,s*0.788,0.532),point(-2.29,s*0.704,0.51),out)
        quad(LENS,point(-2.3,s*0.668,0.17),point(-2.3,s*0.802,0.19),point(-2.3,s*0.795,0.35),point(-2.3,s*0.695,0.36),out)
        quad(WHITE,point(-2.29,0,-0.08),point(-2.29,s*0.256,-0.08),point(-2.29,s*0.256,0.057),point(-2.29,0,0.057),out)

func build(car:Node3D,older:=false) -> void:
    second_gen=older
    film.shader=preload("res://scripts/vehicles/road_film.gdshader")
    for s in [-1,1]:
        skin(s)
        end_panel(true,s)
        end_panel(false,s)
    oval(Vector3(0,0.129,2.302),Vector3(0.088,0.061,0.016),METAL)
    oval(Vector3(0,0.129,2.308),Vector3(0.077,0.052,0.016),BLACK)
    oval(Vector3(0,0.129,2.321),Vector3(0.014,0.049,0.008),METAL)
    oval(Vector3(0,0.144,2.321),Vector3(0.058,0.009,0.008),METAL)
    for side in [-1,1]:
        var count:=3 if second_gen else 5
        for i in count:
            oval(Vector3(side*0.723,0.354+i*0.032,-2.309),Vector3(0.068,0.011,0.012),RED)
    oval(Vector3(0,1.227 if second_gen else 1.151,-0.68),Vector3(0.018,0.127,0.021),BLACK)
    cabin_and_motor()
    finish(self)
    hinges={"Door":Vector3(1.01,0.4,0.92),"Passenger":Vector3(-1.01,0.4,0.92),"Hood":roof_row(11,1)[6]}
    for key in hinges:
        surfaces=hood_faces if key=="Hood" else door_faces[key]
        finish(self,true)
        panels[key]=get_child(-1)
        panels[key].name=key
    original_hood=panels.Hood.mesh
    surfaces=hatch_surfaces
    pivot=roof_row(4,1)[6]
    oval(Vector3(0,0.579,-2.217),Vector3(0.928,0.032,0.147),WHITE)
    oval(Vector3(0,0.581,-2.365),Vector3(0.248 if second_gen else 0.34,0.014,0.011),RED)
    oval(Vector3(0,0.24,-2.29),Vector3(0.126,0.021,0.025),METAL)
    finish(self,true)
    # Liftgate glass and trim are visible from below when raised.
    hatch=get_child(-1)
    hatch.name="Liftgate"
    for key in ["FrontLeft","FrontRight","RearLeft","RearRight"]:
        var axle := car.get_node(key)
        var rim := Node3D.new()
        axle.add_child(rim)
        rims.append(rim)
        var sign_ := signf(axle.position.x)
        var axis := Vector3.RIGHT*sign_
        rim.position = -axis*0.079
        var p := axis*0.11
        for i in 60:
            var a := TAU*i/60
            var u := Vector3(0,cos(a),sin(a))
            var v := Vector3(0,cos(a+TAU/60),sin(a+TAU/60))
            var profile := [Vector2(0.106,0.244),Vector2(0.111,0.301),Vector2(0.096,0.349),Vector2(0.077,0.365),Vector2(-0.08,0.365),Vector2(-0.108,0.343),Vector2(-0.108,0.01)]
            for k in profile.size()-1:
                var l:Vector2=profile[k]
                var r:Vector2=profile[k+1]
                quad(RUBBER,axis*l.x+u*l.y,axis*l.x+v*l.y,axis*r.x+v*r.y,axis*r.x+u*r.y,axis*(r.y-l.y)+u*(l.x-r.x))
            face(BLACK,p,p+u*0.249,p+v*0.249,axis)
            quad(METAL,p+u*0.23,p+v*0.23,p+v*0.25,p+u*0.25,axis)
            if (i%10<6 if second_gen else i%12<5):
                var o := p+axis*0.004
                quad(WHITE,o+u*0.05,o+v*0.05,o+v*0.238,o+u*0.238,axis)
        oval(p,Vector3(0.019,0.069,0.069),METAL)
        finish(rim)
    visibility_changed.connect(sync_rims)
    sync_rims()

func sync_rims() -> void:
    for rim in rims:
        if is_instance_valid(rim): rim.visible=is_visible_in_tree()

# Reshape only on an impact or repair. Always start with the undamaged shell
# so repeated hits do not accumulate drift or move the suspension hubs.
var original_shell:ArrayMesh
var last_crush:=0

func set_crush(damage:float) -> void:
    var amount:=clampi(roundi(damage),0,100)
    if amount==last_crush: return
    last_crush=amount
    var shell:=get_child(0) as MeshInstance3D
    if original_shell==null: original_shell=shell.mesh
    deform(shell,original_shell,amount)
    deform(panels.Hood,original_hood,amount)

func deform(shell:MeshInstance3D,source:ArrayMesh,amount:int) -> void:
    if amount==0:
        shell.mesh=source
        return
    var bent:=ArrayMesh.new()
    for slot in source.get_surface_count():
        var arrays:=source.surface_get_arrays(slot)
        var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
        for i in points.size():
            var v:=points[i]
            if v.z<1.69: continue
            var crush:=smoothstep(1.69,2.39,v.z)*amount*0.01
            v.z-=crush*(0.15+0.043*sin(v.x*12.0))
            v.y+=crush*0.047*cos(v.x*17.0)
            points[i]=v
        arrays[Mesh.ARRAY_VERTEX]=points
        bent.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
        bent.surface_set_material(slot,source.surface_get_material(slot))
    shell.mesh=bent
