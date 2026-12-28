extends Node3D

# LC80, metres. +Z front, +X driver. UV.x is a material channel.
const BODY := 1
const WINDOW := 2
const CHROME := 3
const HEAD := 4
const FOG := 5
const BRAKE := 6
const INK := Color("#15191e")
const RUBBER := Color("#25282b")
const STEEL := Color("#444b53")
const EDGE := Color("#76808a")
const SILVER := Color("#bdc5cc")
const WARM := Color("#ffe2a5")
const Z := Vector3.BACK
const X := Vector3.RIGHT
const Y := Vector3.UP
var shader := ShaderMaterial.new()
var st:SurfaceTool
var tires:ShaderMaterial
const FINISHES_LC:=[Color("#c6ac90"),Color("#eeeadd"),Color("#123b33")]
const CLADDING:=[Color("#554f4d"),Color("#333333"),Color("#adb1b0")]
var grade:=0

func factory_color() -> Color:
    return FINISHES_LC[grade]

# Replace only geometry that varies. Keep the actual hinges, lights and wheel physics.
func set_grade(choice:int) -> void:
    if choice==grade or choice not in [0,1,2]: return
    grade=choice
    build_shell()
    replace_mesh(get_node("Shell"))
    for key in ["Door","Passenger"]:
        begin()
        door(1 if key=="Door" else -1)
        replace_mesh(panels[key].get_node("Panel"))
    begin()
    tire()
    st.index()
    var new_rim:=st.commit()
    st=null
    for wheel in wheels: wheel.mesh=new_rim

func build_shell() -> void:
    begin()
    chassis()
    nose()
    rear()

func replace_mesh(target:MeshInstance3D) -> void:
    st.index()
    target.mesh=st.commit()
    st=null
    # Pane positions are identical for all three grades.
    panes=null

var wheels:Array[MeshInstance3D]=[]
var panels := {}
var lc_glass_material:=StandardMaterial3D.new()
var panes:SurfaceTool
var axles:Array[Node3D]=[]
var shocks:Array[Node3D]=[]

# Keep transparent panes separate from the opaque body and on their own hinges.
func configure_glass() -> void:
    lc_glass_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    lc_glass_material.cull_mode=BaseMaterial3D.CULL_DISABLED
    lc_glass_material.albedo_color=Color(.085,.135,.17,.54)
    lc_glass_material.roughness=.13
    lc_glass_material.metallic=.18

func lc_window(a:Vector3,b:Vector3,c:Vector3,d:Vector3) -> void:
    pipe([a,b,c,d,a],.026,INK)
    if panes==null:
        panes=SurfaceTool.new()
        panes.begin(Mesh.PRIMITIVE_TRIANGLES)
    panes.set_normal((c-a).cross(b-a).normalized())
    for point in [a,b,c,a,c,d]: panes.add_vertex(point)

func suspension() -> void:
    for i in [0,2]:
        begin()
        tube(-X*.98,X*.98,.071,INK)
        tube(-X*.18,X*.18,.144,STEEL)
        axles.append(finish(self,"Axle"+str(i)))
    begin()
    tube(Vector3.ZERO,Y*.64,.038,Color("#92512b"))
    tube(Y*.64,Y,.022,SILVER,CHROME)
    var first:=finish(self,"Damper0")
    shocks.append(first)
    for i in range(1,4):
        var copy:=MeshInstance3D.new()
        copy.name="Damper"+str(i)
        copy.mesh=first.mesh
        copy.material_override=shader
        add_child(copy)
        shocks.append(copy)
    update_suspension()

func update_suspension() -> void:
    for i in [0,2]:
        var a:=to_local(wheels[i].global_position)
        var b:=to_local(wheels[i+1].global_position)
        axles[i>>1].position=(a+b)*.5
        axles[i>>1].rotation.z=atan2(a.y-b.y,a.x-b.x)
        for j in [i,i+1]:
            var foot:=a.lerp(b,.15 if j==i else .85)
            shocks[j].position=foot
            shocks[j].scale.y=maxf(.06,.42-foot.y)

var car
var home
var contact := MeshInstance3D.new()
var last_light := -1
var last_signal := -1
var last_brake := false

func begin() -> void:
    st=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)

func finish(parent:Node3D,label:String,origin:=Vector3.ZERO) -> MeshInstance3D:
    st.index()
    var item:=MeshInstance3D.new()
    item.name=label
    item.mesh=st.commit()
    item.material_override=shader
    item.position=-origin
    parent.add_child(item)
    if panes!=null:
        var glass:=MeshInstance3D.new()
        glass.name="Glazing"
        glass.mesh=panes.commit()
        glass.position=-origin
        glass.material_override=lc_glass_material
        glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        parent.add_child(glass)
        panes=null
    st=null
    return item

func face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,out:Vector3,tint:Color,kind:=0) -> void:
    var n:Vector3=(c-a).cross(b-a).normalized()
    if n.is_zero_approx(): return
    var flip:=n.dot(out)<0
    st.set_normal(-n if flip else n)
    st.set_color(tint)
    st.set_uv(Vector2(kind,0))
    for v in ([a,c,b,a,d,c] if flip else [a,b,c,a,c,d]):
        st.add_vertex(v)

func box(p:Vector3,size_:Vector3,col:Color,kind:=0,rot:=Basis.IDENTITY) -> void:
    var half:=size_*0.5
    for i in 3:
        var j:=(i+1)%3
        var k:=(i+2)%3
        var u:=rot[j]*half[j]
        var v:=rot[k]*half[k]
        for side in [-1,1]:
            var axis:Vector3=rot[i]*side
            var q:=p+axis*half[i]
            face(q-u-v,q+u-v,q+u+v,q-u+v,axis,col,kind)

func frame(axis:Vector3) -> Basis:
    var z:=axis.normalized()
    var x:=(Y if absf(z.y)<0.98 else X).cross(z).normalized()
    return Basis(x,z.cross(x),z)

func tube(a:Vector3,b:Vector3,r:float,col:Color,kind:=0,steps:=10) -> void:
    var f:=frame(b-a)
    for i in steps:
        var u:=f.x*cos(TAU*i/steps)+f.y*sin(TAU*i/steps)
        var v:=f.x*cos(TAU*(i+1)/steps)+f.y*sin(TAU*(i+1)/steps)
        face(a+u*r,a+v*r,b+v*r,b+u*r,u+v,col,kind)
        face(a,a+u*r,a+v*r,a,-f.z,col,kind)
        face(b,b+u*r,b+v*r,b,f.z,col,kind)

func pipe(points:Array,r:float,col:Color,kind:=0) -> void:
    for i in points.size()-1:
        var dir:Vector3=(points[i+1]-points[i]).normalized()
        tube(points[i]-dir*r*0.22,points[i+1]+dir*r*0.22,r,col,kind,8)

func oval(p:Vector3,axis:Vector3,rx:float,ry:float,r:float,col:Color,kind:=0,steps:=24) -> void:
    var f:=frame(axis)
    for i in steps:
        var u:=f.x*cos(TAU*i/steps)+f.y*sin(TAU*i/steps)
        var v:=f.x*cos(TAU*(i+1)/steps)+f.y*sin(TAU*(i+1)/steps)
        var a:=p+f.x*rx*cos(TAU*i/steps)+f.y*ry*sin(TAU*i/steps)
        var b:=p+f.x*rx*cos(TAU*(i+1)/steps)+f.y*ry*sin(TAU*(i+1)/steps)
        face(a-u*r,b-v*r,b+v*r,a+u*r,axis,col,kind)
        face(a+u*r,b+v*r,b+v*r-axis*r*2,a+u*r-axis*r*2,u+v,col,kind)

# Rounded rectangles with a rolled lip, used for lenses, mirrors and equipment.
func soft(p:Vector3,size_:Vector3,r:float,col:Color,kind:=0,rot:=Basis.IDENTITY) -> void:
    var prev:Array[Vector3]=[]
    var depth:=minf(size_.z*0.32,r*0.47)
    for layer in [Vector2(-0.5,depth),Vector2(-0.5+depth/size_.z,0),Vector2(0.5-depth/size_.z,0),Vector2(0.5,depth)]:
        var row:Array[Vector3]=[]
        for j in 4:
            var corner:=Vector3((size_.x/2-r)*(1 if j in [0,3] else -1),(size_.y/2-r)*(1 if j<2 else -1),size_.z*layer.x)
            for i in 4:
                var angle:float=PI*0.5*(j+i/3.0)
                row.append(p+rot*(corner+Vector3(cos(angle),sin(angle),0)*(r-layer.y)))
        for i in 16:
            var j:=(i+1)%16
            if not prev.is_empty():
                face(prev[i],prev[j],row[j],row[i],(row[i]+row[j])*0.5-p-rot.z*layer.x*size_.z,col,kind)
            if absf(layer.x)==0.5:
                var center:Vector3=p+rot.z*size_.z*layer.x
                face(center,row[i],row[j],center,rot.z*layer.x,col,kind)
        prev=row

func build(vehicle,world) -> void:
    car=vehicle
    home=world
    configure_glass()
    shader.shader=preload("res://scripts/vehicles/expedition.gdshader")
    build_shell()
    finish(self,"Shell")
    for key in ["Door","Passenger","Boot","Hood"]:
        var pivot:=Node3D.new()
        pivot.name=key
        pivot.position={"Passenger":Vector3(-0.957,0.6,0.956),"Door":Vector3(0.957,0.6,0.956),"Boot":Vector3(0,1.372,-2.115),"Hood":Vector3(0,0.803,1.09)}[key]
        panels[key]=pivot
        add_child(pivot)
        begin()
        match key:
            "Door": door(1)
            "Passenger": door(-1)
            "Boot": hatch()
            "Hood": bonnet()
        finish(pivot,"Panel",pivot.position)
    begin()
    tire()
    var first:=finish(car.get_node("FrontLeft"),"TrailWheel")
    tires=shader.duplicate()
    first.material_override=tires
    wheels.append(first)
    for key in ["FrontRight","RearLeft","RearRight"]:
        var copy:=MeshInstance3D.new()
        copy.name="TrailWheel"
        copy.mesh=first.mesh
        copy.material_override=tires
        car.get_node(key).add_child(copy)
        if key.ends_with("Right"): copy.rotation.y=PI
        wheels.append(copy)
    suspension()
    var plane:=PlaneMesh.new()
    plane.size=Vector2(3,6)
    contact.mesh=plane
    contact.material_override=ShaderMaterial.new()
    contact.material_override.shader=preload("res://scripts/vehicles/lc80_shadow.gdshader")
    contact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    contact.hide()
    add_child(contact)
    visibility_changed.connect(sync_wheels)
    sync_wheels()

func sync_wheels() -> void:
    for wheel in wheels:
        if is_instance_valid(wheel): wheel.visible=is_visible_in_tree()

func _process(_delta:float) -> void:
    if not is_visible_in_tree(): return
    var daylight:=smoothstep(0.18,0.32,minf(home.sun_time,1.0-home.sun_time))
    shader.set_shader_parameter("daylight",daylight)
    tires.set_shader_parameter("daylight",daylight)
    shader.set_shader_parameter("impact",car.transmission.damage*0.01)
    update_suspension()
    var ground:=0.0
    var count:=0
    for rim in wheels:
        var hub:=rim.get_parent() as VehicleWheel3D
        # VehicleWheel3D may reverse its local X when suspension updates.
        var sign_axle:=signf(hub.position.x)
        rim.rotation.y=PI if hub.transform.basis.x.x*sign_axle>0 else 0.0
        if hub.is_in_contact():
            ground+=to_local(hub.get_contact_point()).y
            count+=1
    var squash:=clampf(0.021+(2.2-float(car.transmission.pressure))*0.018,0.009,0.048)
    tires.set_shader_parameter("compression",squash if count==4 else 0.0)
    tires.set_shader_parameter("dirt",shader.get_shader_parameter("dirt"))
    contact.visible=count==4
    if count==4: contact.position.y=ground*0.25+0.026
    for key in panels:
        panels[key].rotation=home.garage.panels[key].rotation
    var light:=int(car.headlights)+int(car.high_beam)
    if last_light!=light:
        shader.set_shader_parameter("lamps",[0.0,0.88,1.5][light])
        last_light=light
    var signal_state:int=car.indicator if Time.get_ticks_msec()%1000<500 else 0
    if signal_state!=last_signal:
        shader.set_shader_parameter("turn_left",float(signal_state in [1,3]))
        shader.set_shader_parameter("turn_right",float(signal_state in [2,3]))
        last_signal=signal_state
    var braking:bool=car.brake>0.5
    if last_brake!=braking:
        shader.set_shader_parameter("braking",float(braking))
        last_brake=braking

# Cross sections from tailgate to windshield. The gutter stays below the
# crown so the aperture and door pivots retain their factory positions.
func roof_crown() -> void:
    var previous:Array[Vector3]=[]
    for station in [Vector3(-2.165,.747,1.362),Vector3(-2.125,.822,1.402),Vector3(-2.04,.858,1.426),Vector3(-1.52,.864,1.444),Vector3(-.64,.866,1.452),Vector3(.32,.862,1.441),Vector3(.63,.846,1.419),Vector3(.727,.802,1.38),Vector3(.761,.754,1.346)]:
        var row:Array[Vector3]=[]
        for u in [-1.,-.987,-.951,-.88,-.67,-.36,0.,.36,.67,.88,.951,.987,1.]:
            var edge:=pow(absf(u),24.)
            var height:=lerpf(station.z-.036*u*u,1.318,edge)
            row.append(Vector3(station.y*u,height,station.x))
        if not previous.is_empty():
            for k in row.size()-1:
                face(previous[k],row[k],row[k+1],previous[k+1],Y,Color.WHITE,BODY)
        else:
            roof_end(row,-Z)
        previous=row
    roof_end(previous,Z)
    face(previous.front(),previous.back(),Vector3(.747,1.318,-2.165),Vector3(-.747,1.318,-2.165),-Y,INK)

func roof_end(row:Array[Vector3],direction:Vector3) -> void:
    for k in row.size()-1:
        var a:=row[k]
        var b:=row[k+1]
        face(a,b,Vector3(b.x,1.314,b.z),Vector3(a.x,1.314,a.z),direction,Color.WHITE,BODY)

func chassis() -> void:
    box(Vector3(0,0.07,0),Vector3(1.54,0.48,4.34),INK)
    box(Vector3(0,0.35,0),Vector3(1.76,0.27,4.35),RUBBER)
    box(Vector3(0,0.699,-0.49),Vector3(1.78,0.091,3.23),INK)
    # Sloping windshield, rain gutter and roof crown.
    lc_window(Vector3(-.887,.773,1.16),Vector3(-.835,1.332,.756),Vector3(.835,1.332,.756),Vector3(.887,.773,1.16))
    soft(Vector3(0,.784,.94),Vector3(1.742,.13,.32),.05,Color("#403931"))
    var column:=Vector3(.428,.875,.632)
    tube(column,column+Z*.24,.038,INK)
    oval(column,Z,.183,.183,.019,RUBBER)
    tube(column-X*.17,column+X*.17,.018,INK)
    tube(column,column-Y*.17,.018,INK)
    soft(column,Vector3(.165,.092,.059),.025,INK)
    tube(Vector3(0,1.318,.69),Vector3(0,1.217,.634),.013,INK)
    soft(Vector3(0,1.205,.624),Vector3(.258,.077,.04),.018,RUBBER)
    roof_crown()
    for i in [-1,1]:
        var s:=float(i)
        var side:=X*s
        pipe([Vector3(s*0.862,1.336,-2.112),Vector3(s*0.862,1.336,0.709),Vector3(s*0.908,0.781,1.156)],0.024,STEEL)
        tube(Vector3(s*0.834,1.339,0.74),Vector3(s*0.897,0.761,1.165),0.051,Color.WHITE,BODY)
        tube(Vector3(s*0.922,0.75,-2.127),Vector3(s*0.838,1.343,-2.072),0.094,Color.WHITE,BODY)
        # Three windows with distinct beltline and a narrow divider in the rear glass.
        for pair in [[-2.07,-1.113],[-1.108,-0.126]]:
            var a:float=pair[0]
            var b:float=pair[1]
            lc_window(Vector3(s*.95,.754,a),Vector3(s*.867,1.326,a),Vector3(s*.867,1.326,b),Vector3(s*.95,.754,b))
        for z in [-1.112,-0.115]:
            box(Vector3(s*0.906,1.048,z),Vector3(0.064,0.615,0.086),INK,0,Basis(Z,s*0.14))
        box(Vector3(s*0.925,1.053,-1.788),Vector3(0.042,0.526,0.027),RUBBER,0,Basis(Z,s*0.14))
        belt(i,-2.206,-1.117)
        belt(i,-1.105,-0.123)
        belt(i,0.862,2.177)
        handle(i,-0.914)
        box(Vector3(s*0.935,0.085,-0.478),Vector3(0.094,0.429,0.7),Color.WHITE,BODY)
        box(Vector3(s*0.982,0.083,-0.478),Vector3(0.047,0.305,0.706),Color.WHITE if grade==1 else CLADDING[grade],BODY if grade==1 else 0)
        for end in [-1,1]:
            var z:float=end*1.35
            var prev:Array[Vector3]=[]
            for segment in 29:
                var a:=PI*segment/28
                var radial:=Vector3(0,sin(a),cos(a))
                var center:=Vector3(0,-0.17,z)
                var row:Array[Vector3]=[]
                for profile in [Vector2(0.751,0.458),Vector2(1.049,0.458),Vector2(1.075,0.469),Vector2(1.086,0.484),Vector2(1.085,0.512),Vector2(1.071,0.537),Vector2(1.039,0.561),Vector2(0.978,0.578)]:
                    # Crown is widest above the tire and tapers at the sill.
                    var taper:=maxf(0.,profile.x-.98)*.46*absf(cos(a))
                    var width:float=profile.x-taper
                    if grade==1: width=minf(width,.997)
                    row.append(center+side*width+radial*profile.y)
                row.append(Vector3(s*0.973,0.423,row[-1].z))
                if segment:
                    for k in row.size()-1:
                        var out:=side if k in [2,3,7] else (-radial if k==0 else side+radial)
                        var flare:=grade!=1 and k>=2 and k<7
                        var color:Color=INK if k<2 else (CLADDING[grade] if flare else Color.WHITE)
                        face(prev[k],prev[k+1],row[k+1],row[k],out,color,0 if k<2 or flare else BODY)
                prev=row
            box(Vector3(s*0.908,0.119,end*2.044),Vector3(0.155,0.457,0.335),Color.WHITE,BODY)
            box(Vector3(s*0.929,-0.261,z-0.469),Vector3(0.272,0.326,0.052),RUBBER)
        if grade!=1:
            box(Vector3(s*1.012,-0.152,0),Vector3(0.211,0.068,1.761),CLADDING[grade])
            for j in 3: tube(Vector3(s*(0.966+0.051*j),-0.112,-0.84),Vector3(s*(0.966+0.051*j),-0.112,0.84),0.009,EDGE)
            tube(Vector3(s*1.108,-0.134,-0.842),Vector3(s*1.108,-0.134,0.842),0.021,SILVER,CHROME)
        for seat in [0.047,-0.936]:
            soft(Vector3(s*0.428,0.702,seat),Vector3(0.629,0.642,0.146),0.095,RUBBER)
            soft(Vector3(s*0.428,1.047,seat),Vector3(0.286,0.168,0.125),0.047,INK)
    for x in [-0.374,0.393]:
        pipe([Vector3(x-0.258,0.842,1.183),Vector3(x,0.864,1.156),Vector3(x+0.341,0.871,1.147)],0.012,INK)
    # Fixed washer jets, rain deflectors and side trim.
    for side in [-1,1]:
        tube(Vector3(side*0.878,1.322,-2.074),Vector3(side*0.878,1.322,0.727),0.016,INK)
        tube(Vector3(side*0.868,1.332,0.727),Vector3(side*0.922,0.797,1.158),0.017,INK)
        box(Vector3(side*0.994,0.647,1.174),Vector3(0.019,0.031,0.214),SILVER,CHROME)
        box(Vector3(side*0.981,0.192,-0.048),Vector3(0.014,0.025,1.574),RUBBER)
        box(Vector3(side*0.859,0.765,-0.44),Vector3(0.066,0.019,2.412),RUBBER)

func belt(s:int,a:float,b:float) -> void:
    var row:=[Vector2(0.973,0.298),Vector2(0.988,0.427),Vector2(0.985,0.636),Vector2(0.969,0.705),Vector2(0.94,0.753),Vector2(0.845,0.761)]
    for j in row.size()-1:
        var p:=Vector3(s*row[j].x,row[j].y,a)
        var q:=Vector3(s*row[j+1].x,row[j+1].y,a)
        face(p,q,q+Z*(b-a),p+Z*(b-a),X*s+Y*0.42,Color.WHITE,BODY)
    box(Vector3(s*0.977,0.702,(a+b)/2),Vector3(0.012,0.012,b-a),STEEL)
    box(Vector3(s*0.984,0.365,(a+b)/2),Vector3(0.022,0.044,b-a),RUBBER)
    box(Vector3(s*0.997,0.379,(a+b)/2),Vector3(0.006,0.007,b-a),SILVER,CHROME)

func handle(s:int,z:float) -> void:
    soft(Vector3(s*0.993,0.591,z),Vector3(0.183,0.067,0.02),0.023,INK,0,Basis(Y,PI/2))
    box(Vector3(s*1.009,0.605,z),Vector3(0.019,0.024,0.142),EDGE,CHROME)

func mirror_cap(center:Vector3,dims:Vector3,tint:Color,channel:int) -> void:
    var cap=preload("res://scripts/vehicles/mirror_cap.gd")
    for i in range(0,cap.INDEX.size(),3):
        var a:Vector3=center+cap.POINTS[cap.INDEX[i]]*dims
        var b:Vector3=center+cap.POINTS[cap.INDEX[i+1]]*dims
        var c:Vector3=center+cap.POINTS[cap.INDEX[i+2]]*dims
        face(a,b,c,a,(a+b+c)/3-center,tint,channel)

func door(s:int) -> void:
    belt(s,-0.109,0.853)
    box(Vector3(s*0.932,0.096,0.372),Vector3(0.108,0.426,0.952),Color.WHITE,BODY)
    box(Vector3(s*0.981,0.103,0.372),Vector3(0.047,0.326,0.945),Color.WHITE if grade==1 else CLADDING[grade],BODY if grade==1 else 0)
    for z in [-0.114,0.857]:
        box(Vector3(s*0.974,0.301,z),Vector3(0.021,0.781,0.009),INK)
    handle(s,0.037)
    if grade!=1:
        var badge:=Vector3(s*.995,.445,.185)
        for sign_z in [-1.,1.]:
            var slant:Vector3=Z*sign_z*.022
            tube(badge-Y*.021,badge+Y*.021+slant,.004,WARM,0,6)
            var cross_at:=badge-Z*s*.064
            tube(cross_at-Y*.021-slant,cross_at+Y*.021+slant,.004,WARM,0,6)
    # Inner door card, padded armrest and recessed chrome pull.
    box(Vector3(s*0.866,0.389,0.37),Vector3(0.043,0.582,0.924),INK)
    box(Vector3(s*0.828,0.439,0.36),Vector3(0.087,0.063,0.46),Color("#574b41"))
    box(Vector3(s*0.836,0.589,0.59),Vector3(0.026,0.033,0.132),SILVER,CHROME)
    lc_window(Vector3(s*.943,.748,-.091),Vector3(s*.852,1.322,-.091),Vector3(s*.851,1.322,.73),Vector3(s*.944,.748,1.139))
    tube(Vector3(s*0.94,0.813,0.876),Vector3(s*1.134,0.894,0.853),0.037,INK)
    mirror_cap(Vector3(s*1.142,0.966,0.851),Vector3(0.257,0.174,0.126),INK if grade==1 else SILVER,0 if grade==1 else CHROME)
    soft(Vector3(s*1.142,0.968,0.785),Vector3(0.23,0.144,0.012),0.034,SILVER,CHROME)

func bonnet() -> void:
    const Hood=preload("res://scripts/vehicles/lc80_hood.gd")
    for i in range(0,Hood.QUADS.size(),4):
        var a:Vector3=Hood.POINTS[Hood.QUADS[i]]
        var b:Vector3=Hood.POINTS[Hood.QUADS[i+1]]
        var c:Vector3=Hood.POINTS[Hood.QUADS[i+2]]
        var d:Vector3=Hood.POINTS[Hood.QUADS[i+3]]
        face(a,b,c,d,Y+Z*.25+X*a.x,Color.WHITE,BODY)
        face(a-Y*.009,b-Y*.009,c-Y*.009,d-Y*.009,-Y-Z*.25-X*a.x,STEEL)
    for side in [-1,1]:
        pipe([Vector3(side*.78,.767,1.14),Vector3(side*.74,.735,1.81),Vector3(side*.73,.68,2.16)],.022,STEEL)
        tube(Vector3(side*.73,.68,2.16),Vector3(0,.76,1.4),.018,STEEL)
    tube(Vector3(-.74,.68,2.16),Vector3(.74,.68,2.16),.02,STEEL)

# Sweep the bumper cross section around both wings in the shell batch.
func wrap_bumper() -> void:
    for sign_x in [-1.,1.]:
        var previous:Array[Vector3]=[]
        # Lateral offset, forward reach and outward normal angle.
        for station in [Vector3(0,2.396,0),Vector3(.48,2.395,.01),Vector3(.828,2.383,.07),Vector3(.906,2.368,.32),Vector3(.974,2.329,.76),Vector3(1.02,2.266,1.16),Vector3(1.035,2.21,1.52),Vector3(1.028,1.943,PI/2)]:
            var outward:=Vector3(sign_x*sin(station.z),0,cos(station.z))
            var row:Array[Vector3]=[]
            for section in [Vector2(.253,-.156),Vector2(.253,-.035),Vector2(.241,-.009),Vector2(.216,.0),Vector2(.026,0),Vector2(-.012,-.014),Vector2(-.045,-.068),Vector2(-.045,-.156)]:
                row.append(Vector3(sign_x*station.x,section.x,station.y)+outward*section.y)
            if not previous.is_empty():
                for k in row.size()-1:
                    var normal:=Y if k==0 else (-Y if k==6 else outward)
                    face(previous[k],row[k],row[k+1],previous[k+1],normal,RUBBER if k>=5 else CLADDING[grade])
            previous=row
        for k in 3:
            face(previous[k],previous[k+1],previous[6-k],previous[7-k],-Z,RUBBER)

func nose() -> void:
    # Recessed grille, stacked glass optics and parking indicators.
    for s in [-1,1]:
        soft(Vector3(s*0.841,0.64,1.681),Vector3(0.292,0.166,1.034),0.066,Color.WHITE,BODY)
    soft(Vector3(0,0.426,2.153),Vector3(1.948,0.537,0.161),0.086,Color.WHITE,BODY)
    soft(Vector3(0,0.491,2.243),Vector3(1.087,0.395,0.065),0.057,SILVER,CHROME)
    soft(Vector3(0,0.491,2.273),Vector3(1.038,0.35,0.058),0.038,INK)
    for i in 5:
        var h:=0.362+i*0.064
        box(Vector3(0,h,2.312),Vector3(0.974,0.023,0.031),STEEL)
        box(Vector3(0,h+0.011,2.331),Vector3(0.963,0.006,0.004),SILVER,CHROME)
    for i in 7: box(Vector3((i-3)*0.137,0.491,2.304),Vector3(0.012,0.328,0.013),INK)
    var badge:=Vector3(0,0.495,2.345)
    oval(badge,Z,0.105,0.069,0.008,SILVER,CHROME)
    oval(badge+Z*0.004,Z,0.026,0.062,0.006,SILVER,CHROME)
    oval(badge+Y*0.026+Z*0.006,Z,0.077,0.026,0.006,SILVER,CHROME)
    box(Vector3(0,0.441,1.572),Vector3(1.49,0.334,1.02),INK)
    soft(Vector3(0,.653,1.61),Vector3(.42,.114,.76),.038,STEEL)
    for i in 6:
        box(Vector3(0,.713,1.31+i*.114),Vector3(.37,.015,.025),SILVER)
    box(Vector3(-.513,.658,1.79),Vector3(.265,.096,.369),RUBBER)
    box(Vector3(-.597,.713,1.909),Vector3(.061,.028,.056),Color.DARK_RED)
    tube(Vector3(.47,.669,1.31),Vector3(.47,.669,1.85),.094,INK)
    tube(Vector3(.47,.669,1.48),Vector3(.174,.669,1.48),.049,RUBBER)
    wrap_bumper()
    soft(Vector3(0,0.09,2.4),Vector3(0.937,0.246,0.053),0.034,INK)
    box(Vector3(0,-0.077,2.307),Vector3(1.13,0.122,0.106),STEEL)
    for i in 6: box(Vector3((i-2.5)*0.151,-0.076,2.367),Vector3(0.094,0.054,0.014),INK)
    for side in [-1,1]:
        var s:=float(side)
        var fog:=Vector3(s*0.703,0.113,2.399)
        soft(fog,Vector3(0.236,0.152,0.038),0.021,INK)
        soft(fog+Z*0.017,Vector3(0.197,0.118,0.028),0.017,SILVER,CHROME)
        soft(fog+Z*0.033,Vector3(0.172,0.093,0.015),0.012,WARM,FOG)
        var p:=Vector3(s*0.724,0.536,2.247)
        soft(p,Vector3(0.374,0.252,0.082),0.038,INK)
        soft(p+Z*0.035,Vector3(0.34,0.211,0.045),0.025,SILVER,CHROME)
        soft(p+Z*0.063,Vector3(0.316,0.187,0.022),0.02,WARM,HEAD)
        for j in 10: box(p+Vector3((j-4.5)*0.029,0,0.076),Vector3(0.004,0.168,0.005),Color("#fff1ce"),HEAD)
        soft(p+Vector3(s*0.211,0,-0.013),Vector3(0.084,0.216,0.088),0.026,Color("#f7d19e"),HEAD)
        soft(p+Vector3(0,-0.188,0.002),Vector3(0.34,0.092,0.066),0.019,INK)
        soft(p+Vector3(s*0.049,-0.187,0.038),Vector3(0.213,0.069,0.018),0.014,Color("#dd6819"),7 if s<0 else 8)
        box(p+Vector3(-s*0.105,-0.188,0.038),Vector3(0.092,0.062,0.019),SILVER,CHROME)
        box(Vector3(s*0.995,0.593,1.401),Vector3(0.02,0.048,0.118),Color.DARK_ORANGE)
        box(p+Z*0.084,Vector3(0.015,0.204,0.012),INK)
        for n in [-1,1]:
            oval(p+X*n*0.078+Z*0.083,Z,0.064,0.074,0.006,SILVER,CHROME)
    soft(Vector3(0,0.113,2.435),Vector3(0.442,0.162,0.026),0.013,SILVER)

func rear() -> void:
    soft(Vector3(0,0.041,-2.207),Vector3(2.055,0.208,0.235),0.05,CLADDING[grade])
    for s in [-1,1]:
        var p:=Vector3(s*0.84,0.496,-2.219)
        soft(p,Vector3(0.269,0.482,0.083),0.044,INK)
        for i in 4:
            box(p+Vector3(0,0.164-i*0.109,-0.047),Vector3(0.238,0.095,0.032),[Color.DARK_ORANGE,Color.FIREBRICK,SILVER,Color.MAROON][i],[7 if s<0 else 8,BRAKE,0,0][i])
        box(Vector3(s*0.978,0.537,-2.087),Vector3(0.033,0.274,0.259),Color.MAROON,BRAKE)
    tube(Vector3(-0.694,-0.116,-2.121),Vector3(-0.694,-0.137,-2.374),0.047,STEEL)
    box(Vector3(0,-0.114,-2.308),Vector3(0.126,0.128,0.207),INK)

func hatch() -> void:
    soft(Vector3(0,0.449,-2.208),Vector3(1.437,0.655,0.105),0.047,Color.WHITE,BODY)
    lc_window(Vector3(-.775,.756,-2.218),Vector3(-.775,1.33,-2.117),Vector3(.775,1.33,-2.117),Vector3(.775,.756,-2.218))
    soft(Vector3(0,.48,-2.14),Vector3(1.32,.436,.047),.033,RUBBER)
    box(Vector3(0,.536,-2.108),Vector3(.219,.042,.044),INK)
    for i in 6: box(Vector3(0,0.861+i*0.069,-2.247+i*0.012),Vector3(1.393,0.004,0.005),STEEL)
    tube(Vector3(0,0.784,-2.299),Vector3(0.586,0.869,-2.287),0.012,INK)
    box(Vector3(0,0.639,-2.273),Vector3(1.377,0.109,0.042),RUBBER)
    box(Vector3(0,0.697,-2.29),Vector3(1.351,0.01,0.025),SILVER,CHROME)
    box(Vector3(0,0.45,-2.269),Vector3(0.532,0.163,0.037),INK)
    for side in [-1,1]:
        var x:float=side*0.57
        soft(Vector3(x,1.359,-2.173),Vector3(0.133,0.052,0.075),0.014,RUBBER)
        tube(Vector3(x-0.055,1.347,-2.217),Vector3(x+0.055,1.347,-2.217),0.013,EDGE,CHROME,8)
        box(Vector3(side*0.164,0.532,-2.306),Vector3(0.084,0.022,0.044),SILVER,CHROME)
    box(Vector3(0,1.327,-2.2),Vector3(0.449,0.049,0.061),Color.MAROON,BRAKE)

func tire() -> void:
    # Axial section of one tire. All four wheel nodes and spare share its mesh.
    var profile:=[Vector2(-0.144,0.211),Vector2(-0.161,0.279),Vector2(-0.152,0.356),Vector2(-0.135,0.384),Vector2(-0.101,0.393),Vector2(0.103,0.393),Vector2(0.141,0.377),Vector2(0.158,0.309),Vector2(0.139,0.211)]
    for i in 48:
        var a:=TAU*i/48
        var u:=Vector3(0,cos(a),sin(a))
        var v:=Vector3(0,cos(a+TAU/48),sin(a+TAU/48))
        for j in profile.size()-1:
            var l:Vector2=profile[j]
            var h:Vector2=profile[j+1]
            face(l.x*X+u*l.y,l.x*X+v*l.y,h.x*X+v*h.y,h.x*X+u*h.y,u*(h.x-l.x)-X*(h.y-l.y),RUBBER)
        for s in [-1,1]:
            box(X*s*0.089+u*0.389,Vector3(0.118,0.037,0.036),INK,0,Basis(X,a)*Basis(Y,s*0.28))
        if i%2==0:
            box(u*0.397,Vector3(0.084,0.028,0.067),INK,0,Basis(X,a)*Basis(Y,-0.41))
            box(-X*0.155+u*0.336,Vector3(0.027,0.07,0.044),INK,0,Basis(X,a-0.04))
    tube(-X*0.115,X*0.127,0.223,INK,0,36)
    oval(-X*0.156,-X,0.213,0.213,0.013,EDGE,0,40)
    oval(-X*0.164,-X,0.282,0.282,0.004,STEEL,0,40)
    if grade==1:
        tube(-X*.162,-X*.126,.204,SILVER,0,36)
        for j in 12:
            var angle:=TAU*j/12
            var pos:=Vector3(0,cos(angle),sin(angle))*.154
            tube(pos-X*.17,pos-X*.164,.025,INK,0,9)
    else:
        var spokes:=5 if grade==0 else 6
        for j in spokes:
            var angle:=TAU*j/spokes
            var u:=Vector3(0,cos(angle),sin(angle))
            var v:=X.cross(u)
            var base:=u*.079-X*.173
            var tip:=u*.211-X*.155
            var half:=.048 if grade==0 else .036
            face(base-v*half,tip-v*.034,tip+v*.034,base+v*half,-X,SILVER)
            for direction in [-1.,1.]:
                var inner:Vector3=base+v*half*direction
                var outer:Vector3=tip+v*.034*direction
                face(inner,outer,outer+X*.034,inner+X*.034,v*direction,EDGE)
        oval(-X*.163,-X,.202,.202,.008,SILVER,CHROME,36)
    tube(-X*0.17,-X*0.104,0.099,EDGE,0,24)
    tube(-X*0.192,-X*0.168,0.05,INK,0,16)
    for i in 6:
        var u:=Vector3(0,cos(i*PI/3),sin(i*PI/3))
        tube(-X*0.169+u*0.074,-X*0.19+u*0.074,0.012,SILVER,CHROME,6)
