extends Node3D
# Original Trail Pro utility vehicle, geometry authored from dimensions and simple lofts.
const Geometry=preload("res://vehicle_geometry.gd")
const OFFSET:=Vector3(0,0.95,0)
var shell: Node3D
var wheels: Array[Node3D]=[]
var hubs: Array[Node3D]=[]
var dampers: Array[Node3D]=[]
var steer_wheel: Node3D
var speed_needle: Node3D
var rpm_needle: Node3D
var gear_display: Label3D
var speed_display: Label3D
var fuel_display: Label3D
var lamps: Array[SpotLight3D]=[]
var paint: StandardMaterial3D
var dark: StandardMaterial3D
var chrome: StandardMaterial3D
var roof: StandardMaterial3D
var rubber: StandardMaterial3D
var glass: StandardMaterial3D
var lamp_mat: StandardMaterial3D
var rear_mat: StandardMaterial3D
var indicator_materials: Array[StandardMaterial3D]=[]
var seat: StandardMaterial3D
var dash: StandardMaterial3D
var needle_mat: StandardMaterial3D
var suspension_mat: StandardMaterial3D
var inside:=false
var grain: ImageTexture
var rounded_cache: Dictionary={}
var seal: StandardMaterial3D
var bright: StandardMaterial3D
var textile: StandardMaterial3D
var thread: StandardMaterial3D
var lens: StandardMaterial3D
var lens_red: StandardMaterial3D
var lens_amber: StandardMaterial3D
var lens_white: StandardMaterial3D
var detail_count:=0
var panels: Dictionary={}
var panel_targets: Dictionary={}
const PANEL_ORDER:=["driver","passenger","rear_left","rear_right","hood","cargo"]

func hinge(key: String,p: Vector3) -> Node3D:
    var node:=Node3D.new()
    node.name="Hinge_"+key
    node.position=p
    shell.add_child(node)
    panels[key]=node
    panel_targets[key]=false
    return node

func bind_panel(piece: Node3D,pivot: Node3D) -> void:
    var local:=pivot.transform.affine_inverse()*piece.transform
    shell.remove_child(piece)
    pivot.add_child(piece)
    piece.transform=local

func panel_open(key: String) -> bool:
    return bool(panel_targets.get(key,false))

func set_panel(key: String,opened: bool) -> bool:
    if not panels.has(key):
        return false
    panel_targets[key]=opened
    return true

func close_panels() -> void:
    for key in PANEL_ORDER:
        set_panel(key,false)

func panels_closed() -> bool:
    for key in PANEL_ORDER:
        if panel_open(key) or (panels[key] as Node3D).rotation.length()>0.035:
            return false
    return true

func animate_panels(dt: float) -> void:
    for key in PANEL_ORDER:
        var pivot: Node3D=panels[key]
        var angle:=0.0
        if panel_open(key):
            angle=deg_to_rad(-68.0 if key in ["driver","rear_left"] else (62.0 if key in ["passenger","rear_right"] else (58.0 if key=="hood" else 82.0)))
        if key=="hood":
            pivot.rotation.x=move_toward(pivot.rotation.x,angle,dt*2.2)
        else:
            pivot.rotation.y=move_toward(pivot.rotation.y,angle,dt*2.2)

func add_engine_bay() -> void:
    var engine:=mat(Color("#5a6467"),0.63,0.50)
    var cover:=mat(Color("#333e41"),0.79)
    box(shell,"Engine block",Vector3(0,0.99,-1.32),Vector3(0.54,0.39,0.72),engine)
    rounded(shell,"Valve cover",Vector3(0,1.24,-1.32),Vector3(0.43,0.13,0.65),cover)
    for i in range(4):
        box(shell,"Cover rib",Vector3(0,1.31,-1.56+i*0.14),Vector3(0.36,0.025,0.055),engine)
        beam(shell,"Intake runner",Vector3(0.28,1.13,-1.56+i*0.15),Vector3(0.47,1.20,-1.56+i*0.15),0.055,0.065,cover)
    box(shell,"Radiator",Vector3(0,1.05,-1.90),Vector3(1.14,0.34,0.10),dark)
    for i in range(8):
        box(shell,"Radiator fin",Vector3(-0.50+i*0.14,1.06,-1.84),Vector3(0.025,0.30,0.025),engine)
    rounded(shell,"Battery",Vector3(-0.58,1.11,-1.53),Vector3(0.27,0.25,0.32),dark)
    cyl(shell,"Positive terminal",Vector3(-0.51,1.26,-1.46),0.035,0.055,rear_mat,1)
    cyl(shell,"Negative terminal",Vector3(-0.65,1.26,-1.60),0.035,0.055,chrome,1)
    rounded(shell,"Air filter case",Vector3(0.58,1.12,-1.49),Vector3(0.28,0.23,0.30),cover)
    beam(shell,"Upper radiator hose",Vector3(-0.19,1.20,-1.83),Vector3(-0.28,1.23,-1.46),0.065,0.065,rubber)
    cyl(shell,"Coolant cap",Vector3(0.57,1.25,-1.04),0.055,0.05,suspension_mat,1)


func mat(color: Color,roughness: float=0.72,metallic: float=0.0) -> StandardMaterial3D:
    var m:=StandardMaterial3D.new()
    m.albedo_color=color
    m.roughness=roughness
    m.metallic=metallic
    return m

func part(parent: Node3D,label: String,mesh: Mesh,m: Material,p: Vector3=Vector3.ZERO) -> MeshInstance3D:
    var instance:=MeshInstance3D.new()
    instance.name=label
    instance.set_meta("detail_label",label)
    instance.mesh=mesh
    instance.material_override=m
    instance.position=p
    parent.add_child(instance)
    return instance

func box(parent: Node3D,label: String,p: Vector3,size: Vector3,m: Material) -> MeshInstance3D:
    var mesh:=BoxMesh.new()
    mesh.size=size
    return part(parent,label,mesh,m,p)

func rounded(parent: Node3D,label: String,p: Vector3,dim: Vector3,m: Material,r: float=0.025) -> MeshInstance3D:
    var key:=str(dim)+":"+str(r)
    if not rounded_cache.has(key):
        rounded_cache[key]=Geometry.rounded_box(dim,r)
    detail_count+=1
    return part(parent,label,rounded_cache[key],m,p)

func grain_material(m: StandardMaterial3D,strength: float,scale_factor: float) -> void:
    m.normal_enabled=true
    m.normal_texture=grain
    m.normal_scale=strength
    m.uv1_triplanar=true
    m.uv1_scale=Vector3.ONE*scale_factor

func arched_flare(side: float,z: float) -> void:
    var s:=SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    s.set_smooth_group(0)
    var section: Array=[[0.92,0.49],[1.075,0.51],[1.105,0.55],[1.065,0.615],[0.92,0.62]]
    var rings: Array[PackedVector3Array]=[]
    for i in range(33):
        var a:=PI*i/32.0
        var ring:=PackedVector3Array()
        for spec in section:
            ring.append(Vector3(side*spec[0],0.43+spec[1]*sin(a),z+spec[1]*cos(a)))
        rings.append(ring)
    for i in range(rings.size()-1):
        var center: Vector3=(rings[i][0]+rings[i][2]+rings[i+1][0]+rings[i+1][2])*0.25
        for j in range(section.size()):
            var k: int=(j+1)%section.size()
            tri(s,rings[i][j],rings[i][k],rings[i+1][k],center)
            tri(s,rings[i][j],rings[i+1][k],rings[i+1][j],center)
    for ring_end in [0,32]:
        var direction: Vector3=Vector3.UP if ring_end==0 else Vector3.UP
        var cap_center: Vector3=rings[ring_end][0]+direction*0.02
        for j in range(1,section.size()-1):
            tri(s,rings[ring_end][0],rings[ring_end][j],rings[ring_end][j+1],cap_center)
    s.generate_normals()
    part(shell,"Continuous wheel arch",s.commit(),dark)
    detail_count+=1

func beam(parent: Node3D,label: String,a: Vector3,b: Vector3,width: float,depth: float,m: Material) -> MeshInstance3D:
    var dir:=(b-a).normalized()
    var n:=box(parent,label,(a+b)*0.5,Vector3(width,a.distance_to(b),depth),m)
    n.basis=Basis(Quaternion(Vector3.UP,dir))
    return n

func cyl(parent: Node3D,label: String,p: Vector3,r: float,w: float,m: Material,axis: int=0) -> MeshInstance3D:
    var mesh:=CylinderMesh.new()
    mesh.top_radius=r
    mesh.bottom_radius=r
    mesh.height=w
    mesh.radial_segments=24
    mesh.rings=0
    var n:=part(parent,label,mesh,m,p)
    if axis==0:
        n.rotation.z=PI*0.5
    elif axis==2:
        n.rotation.x=PI*0.5
    return n

func tri(s: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,interior: Vector3) -> void:
    var n: Vector3=(c-a).cross(b-a).normalized()
    if n.dot((a+b+c)/3.0-interior)<0:
        s.add_vertex(a)
        s.add_vertex(c)
        s.add_vertex(b)
    else:
        s.add_vertex(a)
        s.add_vertex(b)
        s.add_vertex(c)

# Each section: z, half width, lower y, upper y, corner bevel. Closed faceted panels.
func loft(parent: Node3D,label: String,sections: Array,m: Material) -> MeshInstance3D:
    var s:=SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    s.set_smooth_group(0)
    var rings: Array[PackedVector3Array]=[]
    var center:=Vector3.ZERO
    const STEPS:=4
    const COUNT:=4*(STEPS+1)
    for sect in sections:
        var z: float=sect[0]
        var w: float=sect[1]
        var lo: float=sect[2]
        var hi: float=sect[3]
        var b: float=minf(sect[4],minf(w*0.8,(hi-lo)*0.48))
        var ring:=PackedVector3Array()
        # Rounded rectangular section, counter-clockwise in XY.
        var corners: Array[Vector2]=[Vector2(w-b,hi-b),Vector2(-w+b,hi-b),Vector2(-w+b,lo+b),Vector2(w-b,lo+b)]
        for c in range(4):
            for j in range(STEPS+1):
                var a:=PI*0.5*(float(c)+float(j)/STEPS)
                var xy: Vector2=corners[c]+Vector2(cos(a),sin(a))*b
                ring.append(Vector3(xy.x,xy.y,z))
        rings.append(ring)
        center+=Vector3(0,(lo+hi)*0.5,z)/sections.size()
    for i in range(rings.size()-1):
        for j in range(COUNT):
            var k: int=(j+1)%COUNT
            tri(s,rings[i][j],rings[i][k],rings[i+1][k],center)
            tri(s,rings[i][j],rings[i+1][k],rings[i+1][j],center)
    s.set_smooth_group(-1)
    for i in [0,rings.size()-1]:
        for j in range(1,COUNT-1):
            tri(s,rings[i][0],rings[i][j],rings[i][j+1],center)
    s.generate_normals()
    return part(parent,label,s.commit(),m)

func quad(parent: Node3D,label: String,points: PackedVector3Array,m: Material) -> MeshInstance3D:
    var s:=SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in [0,1,2,0,2,3]:
        s.add_vertex(points[i])
    s.generate_normals()
    return part(parent,label,s.commit(),m)

func wheel_tire(parent: Node3D) -> void:
    var s:=SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    # Closed round-shoulder tire carcass; faces around axle X.
    s.set_smooth_group(0)
    var profile: Array=[[ -0.165,0.23],[-0.165,0.34],[-0.14,0.40],[-0.10,0.43],[0.10,0.43],[0.14,0.40],[0.165,0.34],[0.165,0.23]]
    var rings: Array[PackedVector3Array]=[]
    for spec in profile:
        var ring:=PackedVector3Array()
        for i in range(48):
            var a:=TAU*i/48.0
            ring.append(Vector3(spec[0],spec[1]*sin(a),spec[1]*cos(a)))
        rings.append(ring)
    for i in range(rings.size()-1):
        for j in range(48):
            var k: int=(j+1)%48
            tri(s,rings[i][j],rings[i][k],rings[i+1][k],Vector3.ZERO)
            tri(s,rings[i][j],rings[i+1][k],rings[i+1][j],Vector3.ZERO)
    s.generate_normals()
    part(parent,"Round shoulder tire",s.commit(),rubber)
    cyl(parent,"Recessed rim",Vector3.ZERO,0.235,0.33,chrome)
    cyl(parent,"Hub",Vector3.ZERO,0.11,0.37,dark)
    for side in [-1.0,1.0]:
        var ring_mesh:=TorusMesh.new()
        ring_mesh.inner_radius=0.214
        ring_mesh.outer_radius=0.239
        ring_mesh.rings=32
        ring_mesh.ring_segments=8
        var ring_inst:=part(parent,"Rim lip",ring_mesh,bright,Vector3(side*0.17,0,0))
        ring_inst.rotation.z=PI*0.5
        var sidewall:=TorusMesh.new()
        sidewall.inner_radius=0.326
        sidewall.outer_radius=0.338
        sidewall.rings=32
        sidewall.ring_segments=6
        var sw:=part(parent,"Molded sidewall bead",sidewall,rubber,Vector3(side*0.165,0,0))
        sw.rotation.z=PI*0.5
    var tread_mesh:=BoxMesh.new()
    tread_mesh.size=Vector3(0.13,0.026,0.083)
    var multi:=MultiMesh.new()
    multi.transform_format=MultiMesh.TRANSFORM_3D
    multi.mesh=tread_mesh
    multi.instance_count=64
    for row in range(2):
        for i in range(32):
            var a:=TAU*(i+row*0.5)/32.0
            var p:=Vector3(-0.071+row*0.142,0.426*sin(a),0.426*cos(a))
            multi.set_instance_transform(row*32+i,Transform3D(Basis(Vector3.RIGHT,PI*0.5-a)*Basis(Vector3.UP,deg_to_rad(19.0 if row==0 else -19.0)),p))
    var tread:=MultiMeshInstance3D.new()
    tread.multimesh=multi
    tread.material_override=rubber
    parent.add_child(tread)
    for side in [-1.0,1.0]:
        for i in range(6):
            var a:=TAU*i/6.0
            var spoke:=box(parent,"Alloy spoke",Vector3(side*0.177,sin(a)*0.145,cos(a)*0.145),Vector3(0.033,0.055,0.13),dark)
            spoke.rotation.x=-a
            cyl(parent,"Lug bolt",Vector3(side*0.202,sin(a)*0.075,cos(a)*0.075),0.016,0.018,chrome)

func build() -> void:
    shell=Node3D.new()
    shell.position=-OFFSET
    add_child(shell)
    paint=mat(Color("#315b58"),0.30,0.38)
    paint.clearcoat_enabled=true
    paint.clearcoat=0.5
    paint.clearcoat_roughness=0.26
    roof=mat(Color("#c9bd9e"),0.47,0.11)
    dark=mat(Color("#171e21"),0.83)
    dash=mat(Color("#273236"),0.82)
    seat=mat(Color("#645a48"),0.94)
    rubber=mat(Color("#1d2021"),0.95)
    chrome=mat(Color("#9ba7a6"),0.38,0.64)
    suspension_mat=mat(Color("#a47c37"),0.55,0.45)
    grain=Geometry.grain_texture()
    grain_material(dash,0.34,22.0)
    grain_material(seat,0.32,16.0)
    grain_material(rubber,0.25,19.0)
    grain_material(dark,0.21,21.0)
    seal=mat(Color("#111719"),0.92)
    bright=mat(Color("#bcc5c3"),0.27,0.75)
    textile=mat(Color("#817158"),0.92)
    grain_material(textile,0.40,20.0)
    thread=mat(Color("#b29c79"),0.9)
    lens=mat(Color("#d8e5df"),0.21,0.43)
    lens_red=mat(Color("#992525"),0.22,0.18)
    lens_amber=mat(Color("#c78632"),0.26,0.12)
    lens_white=mat(Color("#c8d2cd"),0.24,0.12)
    glass=mat(Color(0.29,0.45,0.49,0.23),0.17,0.13)
    glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    glass.cull_mode=BaseMaterial3D.CULL_DISABLED
    lamp_mat=mat(Color("#edf0d7"),0.26,0.18)
    lamp_mat.emission_enabled=true
    lamp_mat.emission=Color("#fff0d5")
    lamp_mat.emission_energy_multiplier=0.12
    for i in range(2):
        var indicator:=mat(Color("#c78632"),0.25,0.14)
        indicator.emission_enabled=true
        indicator.emission=Color("#ff9e29")
        indicator.emission_energy_multiplier=0.04
        indicator_materials.append(indicator)
    rear_mat=mat(Color("#a42728"),0.26)
    rear_mat.emission_enabled=true
    rear_mat.emission=Color("#c82323")
    rear_mat.emission_energy_multiplier=0.06
    needle_mat=mat(Color("#f2a840"),0.55)
    # Chamfered and tapered sheet-metal panels, leaving actual openings around wheels.
    loft(shell,"Steel chassis",[[-2.09,0.74,0.55,0.79,0.05],[-1.8,0.77,0.51,0.79,0.06],[1.9,0.77,0.51,0.79,0.06],[2.10,0.72,0.56,0.79,0.05]],dark)
    var hood:=hinge("hood",Vector3(0,1.40,-0.81))
    bind_panel(loft(shell,"Bonnet",[[-2.03,0.80,1.22,1.31,0.025],[-1.80,0.83,1.25,1.37,0.03],[-0.80,0.83,1.31,1.43,0.03]],paint),hood)
    loft(shell,"Front fascia",[[-2.10,0.86,0.90,1.24,0.05],[-1.91,0.94,0.93,1.32,0.07]],paint)
    for side in [-1.0,1.0]:
        var fender:=loft(shell,"Front fender",[[-1.95,0.10,0.93,1.32,0.025],[-0.77,0.10,0.93,1.40,0.035]],paint)
        fender.position.x=side*0.84
        var front_key: String="driver" if side<0 else "passenger"
        var rear_key: String="rear_left" if side<0 else "rear_right"
        var front:=hinge(front_key,Vector3(side*0.87,1.18,-0.77))
        var rear:=hinge(rear_key,Vector3(side*0.87,1.18,0.48))
        var front_skin:=loft(shell,"Front door skin",[[-0.754,0.09,0.88,1.43,0.03],[0.443,0.09,0.88,1.43,0.03]],paint)
        front_skin.position.x=side*0.84
        bind_panel(front_skin,front)
        var rear_skin:=loft(shell,"Rear door skin",[[0.496,0.09,0.88,1.43,0.03],[1.445,0.09,0.88,1.43,0.03]],paint)
        rear_skin.position.x=side*0.84
        bind_panel(rear_skin,rear)
        var quarter:=loft(shell,"Fixed rear quarter",[[1.48,0.10,0.88,1.43,0.03],[2.03,0.085,0.91,1.36,0.025]],paint)
        quarter.position.x=side*0.84
    var cargo:=hinge("cargo",Vector3(0.81,1.22,2.01))
    bind_panel(loft(shell,"Tailgate skin",[[1.87,0.70,0.92,1.43,0.04],[2.095,0.68,0.93,1.36,0.045]],paint),cargo)
    for side in [-1.0,1.0]:
        box(shell,"Rear lamp surround",Vector3(side*0.79,1.18,1.99),Vector3(0.19,0.43,0.20),paint)
    add_engine_bay()
    loft(shell,"Cabin firewall",[[-0.82,0.89,0.86,1.40,0.04],[-0.70,0.86,0.88,1.39,0.04]],paint)
    loft(shell,"Lower sill",[[-0.82,0.90,0.64,0.94,0.06],[0.83,0.90,0.64,0.94,0.06]],paint)
    loft(shell,"Bumper front",[[-2.24,0.95,0.59,0.81,0.05],[-2.11,1.02,0.59,0.83,0.05],[-1.98,0.99,0.58,0.83,0.05]],dark)
    loft(shell,"Bumper rear",[[1.98,0.98,0.58,0.82,0.05],[2.14,1.01,0.58,0.82,0.05],[2.25,0.93,0.62,0.79,0.04]],dark)
    box(shell,"Grille recess",Vector3(0,1.123,-2.105),Vector3(1.10,0.26,0.045),dark)
    for row in range(4):
        box(shell,"Grille slat",Vector3(0,1.04+0.055*row,-2.134),Vector3(1.03,0.020,0.035),chrome)
    for side in [-1.0,1.0]:
        rounded(shell,"Headlamp housing",Vector3(side*0.70,1.12,-2.103),Vector3(0.32,0.28,0.065),dark)
        cyl(shell,"Round headlamp",Vector3(side*0.70,1.135,-2.145),0.125,0.055,lamp_mat,2)
        rounded(shell,"Indicator lens",Vector3(side*0.875,1.105,-2.085),Vector3(0.105,0.16,0.05),indicator_materials[0 if side<0 else 1])
        rounded(shell,"Rear lamp",Vector3(side*0.76,1.15,2.101),Vector3(0.22,0.32,0.07),rear_mat)
        var front: Node3D=panels["driver" if side<0 else "passenger"]
        var rear: Node3D=panels["rear_left" if side<0 else "rear_right"]
        bind_panel(box(shell,"Door rub strip",Vector3(side*0.946,1.04,-0.16),Vector3(0.035,0.075,1.13),dark),front)
        bind_panel(box(shell,"Door rub strip",Vector3(side*0.946,1.04,0.97),Vector3(0.035,0.075,0.89),dark),rear)
        box(shell,"Rear rub strip",Vector3(side*0.946,1.04,1.73),Vector3(0.035,0.075,0.40),dark)
        for spec in [[-0.745,front],[0.425,front],[0.51,rear],[1.43,rear]]:
            bind_panel(box(shell,"Door edge seam",Vector3(side*0.927,1.16,spec[0]),Vector3(0.012,0.43,0.016),seal),spec[1])
        for z in [0.14,1.24]:
            var door: Node3D=front if z<0.5 else rear
            bind_panel(box(shell,"Handle bezel",Vector3(side*0.955,1.34,z),Vector3(0.035,0.075,0.21),dark),door)
            bind_panel(box(shell,"Door pull",Vector3(side*0.98,1.345,z),Vector3(0.034,0.028,0.15),chrome),door)
        rounded(shell,"Running board",Vector3(side*0.95,0.55,0.0),Vector3(0.27,0.10,1.52),dark)
        for z in [-1.35,1.35]:
            arched_flare(side,z)
        beam(shell,"A-pillar",Vector3(side*0.86,1.42,-0.79),Vector3(side*0.78,2.04,-0.50),0.09,0.10,paint)
        for z in [0.48,1.47,1.80]:
            beam(shell,"Cabin pillar",Vector3(side*0.87,1.42,z),Vector3(side*0.79,2.02,z),0.085,0.09,paint)
        bind_panel(beam(shell,"Front window sill",Vector3(side*0.87,1.44,-0.76),Vector3(side*0.87,1.44,0.44),0.09,0.10,paint),front)
        bind_panel(beam(shell,"Rear window sill",Vector3(side*0.87,1.44,0.49),Vector3(side*0.87,1.44,1.45),0.09,0.10,paint),rear)
        bind_panel(beam(shell,"Front window frame",Vector3(side*0.80,1.99,-0.47),Vector3(side*0.80,1.99,0.43),0.065,0.055,paint),front)
        bind_panel(beam(shell,"Front window vertical",Vector3(side*0.86,1.45,0.43),Vector3(side*0.80,1.99,0.43),0.055,0.055,paint),front)
        bind_panel(beam(shell,"Rear window frame",Vector3(side*0.80,1.99,0.54),Vector3(side*0.80,1.99,1.43),0.065,0.055,paint),rear)
        bind_panel(beam(shell,"Rear window vertical",Vector3(side*0.86,1.45,1.43),Vector3(side*0.80,1.99,1.43),0.055,0.055,paint),rear)
        bind_panel(quad(shell,"Front side glass",PackedVector3Array([Vector3(side*0.84,1.49,-0.70),Vector3(side*0.80,1.99,-0.47),Vector3(side*0.80,1.99,0.43),Vector3(side*0.84,1.49,0.43)]),glass),front)
        bind_panel(quad(shell,"Rear side glass",PackedVector3Array([Vector3(side*0.84,1.49,0.54),Vector3(side*0.80,1.99,0.54),Vector3(side*0.80,1.99,1.43),Vector3(side*0.84,1.49,1.43)]),glass),rear)
        quad(shell,"Quarter glass",PackedVector3Array([Vector3(side*0.84,1.49,1.52),Vector3(side*0.80,1.99,1.52),Vector3(side*0.80,1.99,1.76),Vector3(side*0.84,1.49,1.76)]),glass)
        bind_panel(box(shell,"Mirror arm",Vector3(side*0.97,1.58,-0.58),Vector3(0.25,0.075,0.09),dark),front)
        bind_panel(rounded(shell,"Mirror housing",Vector3(side*1.13,1.61,-0.57),Vector3(0.18,0.22,0.23),dark,0.04),front)
        bind_panel(rounded(shell,"Mirror face",Vector3(side*1.13,1.61,-0.451),Vector3(0.14,0.17,0.012),bright,0.005),front)
        var light:=SpotLight3D.new()
        light.position=Vector3(side*0.69,1.13,-2.16)
        light.rotation.x=deg_to_rad(-5.0)
        light.light_color=Color("#fff0d3")
        light.light_energy=6.0
        light.spot_range=42.0
        light.spot_angle=23.0
        light.shadow_enabled=false
        light.visible=false
        shell.add_child(light)
        lamps.append(light)
    quad(shell,"Windshield",PackedVector3Array([Vector3(-0.79,1.46,-0.77),Vector3(0.79,1.46,-0.77),Vector3(0.74,2.00,-0.49),Vector3(-0.74,2.00,-0.49)]),glass)
    bind_panel(quad(shell,"Rear window",PackedVector3Array([Vector3(-0.80,1.48,1.85),Vector3(-0.76,2.00,1.81),Vector3(0.76,2.00,1.81),Vector3(0.80,1.48,1.85)]),glass),cargo)
    loft(shell,"Beveled roof",[[-0.59,0.77,2.02,2.10,0.03],[-0.43,0.86,2.02,2.17,0.055],[1.70,0.86,2.02,2.17,0.055],[1.87,0.76,2.02,2.10,0.03]],roof)
    for side in [-1.0,1.0]:
        box(shell,"Roof rail",Vector3(side*0.67,2.20,0.64),Vector3(0.07,0.09,2.14),dark)
    for z in [-0.18,1.08]:
        box(shell,"Cargo crossrail",Vector3(0,2.25,z),Vector3(1.55,0.06,0.08),dark)
    for i in range(2):
        beam(shell,"Wiper",Vector3(-0.59+0.8*i,1.45,-0.79),Vector3(-0.18+0.8*i,1.64,-0.68),0.026,0.023,dark)
    var spare:=Node3D.new()
    spare.position=Vector3(0,1.16,2.24)
    spare.rotation.y=PI*0.5
    shell.add_child(spare)
    wheel_tire(spare)
    bind_panel(spare,cargo)
    bind_panel(box(shell,"Rear plate",Vector3(-0.66,0.89,2.13),Vector3(0.39,0.13,0.04),dark),cargo)
    bind_panel(label(shell,"TRAIL",Vector3(-0.66,0.89,2.155),22,0.0042,Color("#ded8c4")),cargo)
    for z in [-1.35,1.35]:
        for side in [-1.0,1.0]:
            var pivot:=Node3D.new()
            pivot.position=Vector3(side*0.91,0.43,z)
            shell.add_child(pivot)
            wheels.append(pivot)
            var hub:=Node3D.new()
            pivot.add_child(hub)
            hubs.append(hub)
            wheel_tire(hub)
            var damper:=Node3D.new()
            shell.add_child(damper)
            cyl(damper,"Shock absorber",Vector3.ZERO,0.045,1.0,chrome,1)
            part(damper,"Coil spring",coil_mesh(),suspension_mat)
            dampers.append(damper)
    add_exterior_detail()
    build_cabin()
    add_cabin_detail()

func coil_mesh() -> ArrayMesh:
    var s:=SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    var rings: Array[PackedVector3Array]=[]
    for i in range(49):
        var t:=float(i)/48.0
        var a:=t*TAU*5.0
        var radial:=Vector3(cos(a),0,sin(a))
        var p:=radial*0.09+Vector3.UP*(t-0.5)
        var ring:=PackedVector3Array()
        for k in range(6):
            var theta:=TAU*k/6.0
            ring.append(p+radial*(cos(theta)*0.016)+Vector3.UP*(sin(theta)*0.016))
        rings.append(ring)
    for i in range(rings.size()-1):
        for j in range(6):
            var k: int=(j+1)%6
            var center: Vector3=(rings[i][j]+rings[i][(j+3)%6]+rings[i+1][j]+rings[i+1][(j+3)%6])*0.25
            tri(s,rings[i][j],rings[i][k],rings[i+1][k],center)
            tri(s,rings[i][j],rings[i+1][k],rings[i+1][j],center)
    s.generate_normals()
    return s.commit()

func label(parent: Node3D,value: String,p: Vector3,size: int,pixel_size: float,color: Color) -> Label3D:
    var l:=Label3D.new()
    l.text=value
    l.pixel_size=pixel_size
    l.font_size=size
    l.modulate=color
    l.outline_size=0
    l.no_depth_test=false
    l.position=p
    parent.add_child(l)
    return l

func gauge(p: Vector3,caption: String,scale_max: int) -> Node3D:
    var unit:=Node3D.new()
    shell.add_child(unit)
    unit.position=p
    cyl(unit,"Gauge bezel",Vector3.ZERO,0.112,0.029,bright,2)
    var edge:=TorusMesh.new()
    edge.inner_radius=0.100
    edge.outer_radius=0.109
    edge.rings=32
    edge.ring_segments=7
    var edge_ring:=part(unit,"Beveled gauge surround",edge,dark,Vector3(0,0,0.023))
    edge_ring.rotation.x=PI*0.5
    cyl(unit,"Dial face",Vector3(0,0,0.019),0.099,0.012,dark,2)
    for i in range(11):
        var a:=deg_to_rad(225.0-27.0*i)
        var mark:=box(unit,"Dial tick",Vector3(cos(a)*0.083,sin(a)*0.083,0.028),Vector3(0.017 if i%2==0 else 0.010,0.004,0.005),bright)
        mark.rotation.z=a
    for i in range(6):
        var a:=deg_to_rad(225.0-54.0*i)
        label(unit,str(roundi(float(scale_max)*i/5.0)),Vector3(cos(a)*0.059,sin(a)*0.059,0.031),16,0.00095,Color("#e0e6df"))
    label(unit,caption,Vector3(0,-0.067,0.032),16,0.0011,Color("#cfd8d7"))
    var pointer:=Node3D.new()
    pointer.position=Vector3(0,0,0.035)
    unit.add_child(pointer)
    box(pointer,"Needle",Vector3(0.035,0,0),Vector3(0.081,0.007,0.007),needle_mat)
    cyl(unit,"Needle hub",Vector3(0,0,0.041),0.012,0.01,chrome,2)
    return pointer

func build_cabin() -> void:
    box(shell,"Cabin floor",Vector3(0,0.99,0.59),Vector3(1.68,0.08,2.64),dash)
    loft(shell,"Dashboard",[[-0.74,0.82,1.16,1.46,0.045],[-0.43,0.82,1.18,1.46,0.05],[-0.28,0.78,1.21,1.37,0.035]],dash)
    for side in [-1.0,1.0]:
        var front: Node3D=panels["driver" if side<0 else "passenger"]
        var rear: Node3D=panels["rear_left" if side<0 else "rear_right"]
        bind_panel(rounded(shell,"Front door inner trim",Vector3(side*0.79,1.25,-0.16),Vector3(0.12,0.36,1.12),dash),front)
        bind_panel(rounded(shell,"Rear door inner trim",Vector3(side*0.79,1.25,0.98),Vector3(0.12,0.36,0.90),dash),rear)
        bind_panel(rounded(shell,"Front armrest",Vector3(side*0.72,1.33,-0.12),Vector3(0.15,0.095,0.44),seat),front)
        bind_panel(rounded(shell,"Rear armrest",Vector3(side*0.72,1.33,0.99),Vector3(0.15,0.095,0.40),seat),rear)
        bind_panel(box(shell,"Door speaker",Vector3(side*0.72,1.13,-0.56),Vector3(0.04,0.15,0.15),dark),front)
    box(shell,"Cargo mat",Vector3(0,1.06,1.78),Vector3(1.41,0.07,0.28),rubber)
    bind_panel(box(shell,"Tailgate inner trim",Vector3(0,1.19,1.85),Vector3(1.3,0.37,0.09),dash),panels["cargo"])
    for x in [-0.41,0.41]:
        var cushion:=rounded(shell,"Seat cushion",Vector3(x,1.13,0.29),Vector3(0.49,0.17,0.53),seat)
        cushion.rotation.x=0.035
        var back:=rounded(shell,"Seat backrest",Vector3(x,1.47,0.53),Vector3(0.49,0.62,0.16),seat)
        back.rotation.x=-0.10
        rounded(shell,"Headrest",Vector3(x,1.83,0.56),Vector3(0.29,0.20,0.13),seat)
        for side in [-1.0,1.0]:
            rounded(shell,"Seat bolster",Vector3(x+side*0.215,1.19,0.30),Vector3(0.074,0.12,0.47),dark)
    rounded(shell,"Rear bench",Vector3(0,1.15,1.34),Vector3(1.42,0.18,0.58),seat)
    rounded(shell,"Rear back",Vector3(0,1.48,1.66),Vector3(1.43,0.62,0.16),seat)
    rounded(shell,"Center console",Vector3(0,1.17,0.10),Vector3(0.24,0.28,0.75),dark)
    beam(shell,"Gear lever",Vector3(0,1.30,-0.11),Vector3(0,1.45,-0.17),0.035,0.035,chrome)
    rounded(shell,"Shift grip",Vector3(0,1.46,-0.17),Vector3(0.09,0.065,0.065),dark)
    rounded(shell,"Instrument housing",Vector3(-0.43,1.48,-0.32),Vector3(0.59,0.25,0.13),dark)
    speed_needle=gauge(Vector3(-0.57,1.49,-0.242),"km/h",120)
    rpm_needle=gauge(Vector3(-0.30,1.49,-0.242),"x1000",5)
    box(shell,"Display cluster",Vector3(0.04,1.40,-0.29),Vector3(0.24,0.14,0.04),dark)
    gear_display=label(shell,"D1",Vector3(0.04,1.435,-0.262),28,0.0022,Color("#a5e1c7"))
    speed_display=label(shell,"00 km/h",Vector3(0.04,1.38,-0.262),18,0.00165,Color("#b9d1c6"))
    rounded(shell,"Fuel readout housing",Vector3(0.04,1.27,-0.29),Vector3(0.24,0.068,0.042),dark,0.009)
    fuel_display=label(shell,"FUEL 25.0 L",Vector3(0.04,1.27,-0.26),17,0.0015,Color("#a5e1c7"))
    for i in range(5):
        box(shell,"Dash air vent",Vector3(0.42,1.39+0.014*i,-0.30),Vector3(0.23,0.007,0.023),chrome)
    # Steering column and ring; wheel rotation is driven by the actual steering angle.
    beam(shell,"Steering column",Vector3(-0.43,1.32,-0.40),Vector3(-0.43,1.42,-0.12),0.07,0.07,dark)
    var tilt:=Node3D.new()
    tilt.position=Vector3(-0.43,1.43,-0.10)
    tilt.rotation.x=deg_to_rad(-18.0)
    shell.add_child(tilt)
    steer_wheel=Node3D.new()
    tilt.add_child(steer_wheel)
    var ring:=TorusMesh.new()
    ring.inner_radius=0.145
    ring.outer_radius=0.184
    ring.rings=28
    ring.ring_segments=12
    var rim:=part(steer_wheel,"Steering rim",ring,rubber)
    rim.rotation.x=PI*0.5
    for a in [0.0,PI*0.69,PI*1.31]:
        var spoke:=rounded(steer_wheel,"Steering spoke",Vector3(cos(a)*0.09,sin(a)*0.09,0),Vector3(0.14,0.034,0.027),dark)
        spoke.rotation.z=a
    var pad:=rounded(steer_wheel,"Horn pad",Vector3(0,-0.008,0.021),Vector3(0.15,0.114,0.045),dash,0.022)
    label(steer_wheel,"TRAIL",Vector3(0,-0.008,0.049),15,0.00125,Color("#c4c9bc"))
    pad.rotation.z=0.0
    rounded(shell,"Rear view mirror",Vector3(0,1.97,-0.42),Vector3(0.27,0.08,0.035),dark)

func add_exterior_detail() -> void:
    var hood: Node3D=panels["hood"]
    var cargo: Node3D=panels["cargo"]
    var hood_trim:=mat(Color("#315653"),0.35,0.25)
    for side in [-1.0,1.0]:
        var crease:=loft(shell,"Pressed bonnet shoulder",[[-1.76,0.055,1.367,1.389,0.009],[-1.38,0.070,1.393,1.417,0.012],[-0.88,0.05,1.423,1.445,0.008]],hood_trim)
        crease.position.x=side*0.59
        bind_panel(crease,hood)
        # A separate ring and lens ridges give the round headlight depth.
        var rim_mesh:=TorusMesh.new()
        rim_mesh.inner_radius=0.115
        rim_mesh.outer_radius=0.136
        rim_mesh.rings=32
        rim_mesh.ring_segments=8
        var bezel:=part(shell,"Machined headlamp bezel",rim_mesh,bright,Vector3(side*0.70,1.135,-2.179))
        bezel.rotation.x=PI*0.5
        for i in range(-3,4):
            var dx:=float(i)*0.029
            var h:=sqrt(0.108*0.108-dx*dx)*2.0
            box(shell,"Headlamp optic",Vector3(side*0.70+dx,1.135,-2.177),Vector3(0.006,h,0.007),lens)
        rounded(shell,"Bumper fog pocket",Vector3(side*0.69,0.73,-2.188),Vector3(0.27,0.129,0.06),seal,0.027)
        rounded(shell,"Fog lamp lens",Vector3(side*0.69,0.73,-2.223),Vector3(0.17,0.073,0.021),lens,0.018)
        rounded(shell,"Bumper corner cap",Vector3(side*0.89,0.75,-2.13),Vector3(0.22,0.17,0.19),dark,0.035)
        rounded(shell,"Rear reverse lens",Vector3(side*0.76,1.035,2.143),Vector3(0.178,0.071,0.018),lens_white,0.013)
        rounded(shell,"Rear indicator lens",Vector3(side*0.76,1.245,2.143),Vector3(0.178,0.057,0.018),indicator_materials[0 if side<0 else 1],0.012)
        for y in [1.105,1.15,1.19]:
            box(shell,"Tail lamp optical rib",Vector3(side*0.76,y,2.146),Vector3(0.17,0.007,0.006),lens_red)
        rounded(shell,"Rear bumper reflector",Vector3(side*0.78,0.725,2.19),Vector3(0.19,0.062,0.023),lens_red,0.012)
        # Rear glass frame and seals move with the cargo door.
        bind_panel(beam(shell,"Cargo window side frame",Vector3(side*0.77,1.39,1.91),Vector3(side*0.76,2.015,1.835),0.068,0.067,paint),cargo)
        bind_panel(beam(shell,"Cargo weather seal",Vector3(side*0.725,1.50,1.85),Vector3(side*0.714,1.98,1.82),0.023,0.030,seal),cargo)
        for i in range(7):
            rounded(shell,"Step grip",Vector3(side*0.96,0.611,-0.65+i*0.214),Vector3(0.22,0.025,0.052),seal,0.008)
        # Attached raised wheel-side trim and a sculpted door handle pocket.
        var front: Node3D=panels["driver" if side<0 else "passenger"]
        var rear: Node3D=panels["rear_left" if side<0 else "rear_right"]
        for pair in [[front,-0.15],[rear,1.03]]:
            bind_panel(rounded(shell,"Door shoulder trim",Vector3(side*0.939,1.40,pair[1]),Vector3(0.022,0.032,0.82),bright,0.009),pair[0])
        for z in [-0.18,1.08]:
            rounded(shell,"Roof rack mounting shoe",Vector3(side*0.67,2.16,z),Vector3(0.14,0.075,0.16),dark,0.018)
        # Small sealed external bolts at each corner.
        for n in range(3):
            cyl(shell,"Rear bumper fastener",Vector3(side*(0.67+n*0.07),0.76,2.225),0.012,0.012,bright,2)
    rounded(shell,"Front grille perimeter",Vector3(0,1.122,-2.108),Vector3(1.16,0.29,0.032),seal,0.016)
    for row in range(5):
        rounded(shell,"Grille crossbar",Vector3(0,1.009+0.050*row,-2.145),Vector3(1.09,0.017,0.028),bright,0.007)
    for i in range(11):
        box(shell,"Grille inset vertical",Vector3(-0.50+i*0.10,1.115,-2.126),Vector3(0.012,0.218,0.017),dark)
    rounded(shell,"Front skid plate",Vector3(0,0.62,-2.169),Vector3(0.60,0.11,0.07),chrome,0.022)
    rounded(shell,"Trail nameplate",Vector3(0,1.286,-2.109),Vector3(0.31,0.060,0.023),dark,0.009)
    var nameplate:=label(shell,"TRAIL PRO",Vector3(0,1.286,-2.126),15,0.00165,Color("#d5dfd9"))
    nameplate.rotation.y=PI
    bind_panel(beam(shell,"Cargo upper window frame",Vector3(-0.765,2.012,1.835),Vector3(0.765,2.012,1.835),0.073,0.065,paint),cargo)
    bind_panel(beam(shell,"Cargo lower window frame",Vector3(-0.78,1.455,1.905),Vector3(0.78,1.455,1.905),0.072,0.07,paint),cargo)
    bind_panel(rounded(shell,"Cargo handle",Vector3(-0.48,1.32,2.11),Vector3(0.22,0.058,0.038),dark,0.014),cargo)
    # Thin window heater lines, with actual hinge movement.
    for i in range(6):
        var y:=1.56+i*0.065
        bind_panel(box(shell,"Rear glass demister",Vector3(0,y,1.87-(y-1.48)*0.075),Vector3(1.38,0.003,0.003),seal),cargo)
    var cable:=mat(Color("#6b2e22"),0.77)
    for i in range(4):
        beam(shell,"Ignition lead",Vector3(-0.35,1.20,-1.60+i*0.16),Vector3(-0.10,1.35,-1.59+i*0.16),0.023,0.023,cable)
    rounded(shell,"Fuse case",Vector3(-0.59,1.15,-1.13),Vector3(0.26,0.19,0.19),dark,0.027)
    rounded(shell,"Coolant reservoir",Vector3(0.61,1.15,-1.02),Vector3(0.18,0.21,0.24),lens_white,0.035)
    cyl(shell,"Reservoir cap",Vector3(0.61,1.277,-1.02),0.045,0.025,dark,1)

func add_cabin_detail() -> void:
    var cabin_cream:=mat(Color("#a69d87"),0.95)
    grain_material(cabin_cream,0.17,15.0)
    var controls_material:=mat(Color("#192326"),0.78)
    var accent:=mat(Color("#b0a58e"),0.62,0.20)
    # Cushions: rounded, textured inset pads and contrast piping.
    for x in [-0.41,0.41]:
        var cushion:=rounded(shell,"Seat fabric inset",Vector3(x,1.224,0.28),Vector3(0.35,0.036,0.43),textile,0.018)
        cushion.rotation.x=0.035
        var seatback:=rounded(shell,"Seat stitched back inset",Vector3(x,1.48,0.425),Vector3(0.35,0.47,0.055),textile,0.026)
        seatback.rotation.x=-0.10
        rounded(shell,"Head restraint inset",Vector3(x,1.83,0.48),Vector3(0.23,0.15,0.044),textile,0.018)
        for side in [-1.0,1.0]:
            rounded(shell,"Backrest side bolster",Vector3(x+side*0.204,1.47,0.435),Vector3(0.096,0.48,0.13),seat,0.038)
            beam(shell,"Seat contrast stitch",Vector3(x+side*0.151,1.28,0.395),Vector3(x+side*0.151,1.70,0.397),0.006,0.006,thread)
            for z in [0.10,0.18,0.26,0.34,0.42]:
                box(shell,"Seat stitching",Vector3(x+side*0.158,1.247,z),Vector3(0.006,0.006,0.031),thread)
        rounded(shell,"Seat rail",Vector3(x,1.035,0.27),Vector3(0.45,0.09,0.52),seal,0.015)
        var buckle: float=x+0.28 if x<0 else x-0.28
        rounded(shell,"Belt buckle",Vector3(buckle,1.25,0.40),Vector3(0.075,0.12,0.08),dark,0.013)
        rounded(shell,"Belt release",Vector3(buckle,1.306,0.40),Vector3(0.054,0.018,0.048),lens_red,0.006)
    for x in [-0.45,0.0,0.45]:
        rounded(shell,"Rear seat inset",Vector3(x,1.25,1.34),Vector3(0.39,0.04,0.45),textile,0.019)
        rounded(shell,"Rear seat back insert",Vector3(x,1.47,1.56),Vector3(0.39,0.45,0.05),textile,0.018)
    # Dashboard divisions, climate knobs, radio and glovebox.
    rounded(shell,"Dashboard upper crash pad",Vector3(0,1.455,-0.47),Vector3(1.62,0.10,0.32),dash,0.04)
    rounded(shell,"Center radio surround",Vector3(0.03,1.29,-0.273),Vector3(0.30,0.235,0.08),controls_material,0.018)
    rounded(shell,"Radio screen",Vector3(0.03,1.342,-0.227),Vector3(0.235,0.06,0.014),seal,0.01)
    label(shell,"FM  /  AUX",Vector3(0.03,1.342,-0.216),18,0.00115,Color("#a7c5b1"))
    for x in [-0.048,0.031,0.110]:
        cyl(shell,"Climate rotary knob",Vector3(x,1.258,-0.222),0.030,0.029,chrome,2)
        cyl(shell,"Climate knob face",Vector3(x,1.258,-0.205),0.023,0.012,dark,2)
        box(shell,"Climate indicator",Vector3(x,1.273,-0.197),Vector3(0.004,0.012,0.003),bright)
    for i in range(5):
        rounded(shell,"Switch row",Vector3(-0.067+i*0.049,1.20,-0.225),Vector3(0.041,0.030,0.019),dark,0.005)
    rounded(shell,"Hazard switch",Vector3(0.185,1.48,-0.35),Vector3(0.057,0.03,0.049),lens_red,0.008)
    for x in [-0.72,0.43,0.71]:
        rounded(shell,"Vent perimeter",Vector3(x,1.385,-0.283),Vector3(0.19,0.096,0.039),seal,0.014)
        for i in range(4):
            box(shell,"Horizontal vent blade",Vector3(x,1.36+i*0.016,-0.257),Vector3(0.15,0.006,0.012),accent)
    rounded(shell,"Passenger glovebox",Vector3(0.49,1.265,-0.262),Vector3(0.44,0.18,0.035),dash,0.021)
    rounded(shell,"Glovebox latch",Vector3(0.49,1.31,-0.237),Vector3(0.12,0.029,0.019),accent,0.008)
    rounded(shell,"Shifter surround",Vector3(0,1.328,-0.13),Vector3(0.205,0.040,0.19),bright,0.018)
    rounded(shell,"Shifter boot",Vector3(0,1.355,-0.13),Vector3(0.126,0.055,0.13),rubber,0.021)
    rounded(shell,"Parking brake lever",Vector3(0.13,1.35,0.31),Vector3(0.055,0.065,0.20),dark,0.019)
    for x in [-0.52,-0.35]:
        rounded(shell,"Driver pedal",Vector3(x,1.11,-0.61),Vector3(0.09,0.11,0.033),chrome,0.009)
        for i in range(3):
            box(shell,"Pedal grip",Vector3(x,1.078+i*0.026,-0.587),Vector3(0.067,0.01,0.008),rubber)
    for side in [-1.0,1.0]:
        var front: Node3D=panels["driver" if side<0 else "passenger"]
        var rear: Node3D=panels["rear_left" if side<0 else "rear_right"]
        for pair in [[front,-0.15],[rear,0.99]]:
            bind_panel(rounded(shell,"Door upholstery insert",Vector3(side*0.721,1.22,pair[1]),Vector3(0.045,0.19,0.61),textile,0.019),pair[0])
            bind_panel(rounded(shell,"Inside door pull",Vector3(side*0.70,1.34,pair[1]+0.22),Vector3(0.075,0.057,0.19),accent,0.014),pair[0])
            var sp:=cyl(shell,"Door speaker surround",Vector3(side*0.695,1.12,pair[1]-0.32),0.074,0.022,seal)
            bind_panel(sp,pair[0])
            bind_panel(cyl(shell,"Door speaker grille",Vector3(side*0.681,1.12,pair[1]-0.32),0.061,0.012,dash),pair[0])
        rounded(shell,"Grab handle",Vector3(side*0.69,1.965,0.76),Vector3(0.07,0.05,0.27),cabin_cream,0.016)
        rounded(shell,"Sun visor",Vector3(side*0.43,1.974,-0.42),Vector3(0.53,0.13,0.038),cabin_cream,0.014)
    rounded(shell,"Ceiling center light housing",Vector3(0,2.005,0.38),Vector3(0.23,0.044,0.17),cabin_cream,0.013)
    rounded(shell,"Ceiling light lens",Vector3(0,1.979,0.38),Vector3(0.15,0.013,0.10),lens_white,0.004)
    for i in range(7):
        box(shell,"Cargo floor mat rib",Vector3(-0.6+i*0.2,1.10,1.79),Vector3(0.018,0.012,0.27),seal)

func update_pose(positions: Array[Vector3],roll: Array[float],steer: float,rpm: float,speed: float,gear: String,lit: bool,brake: bool) -> void:
    for i in range(wheels.size()):
        wheels[i].position=positions[i]+OFFSET
        wheels[i].rotation.y=steer if i<2 else 0.0
        hubs[i].rotation.x=roll[i]
        var p:=wheels[i].position-Vector3(signf(wheels[i].position.x)*0.19,0,0)
        var a:=Vector3(signf(p.x)*0.59,0.90,p.z)
        dampers[i].position=(p+a)*0.5
        dampers[i].basis=Basis(Quaternion(Vector3.UP,(a-p).normalized())).scaled_local(Vector3(1,maxf(0.06,a.distance_to(p)),1))
    steer_wheel.rotation.z=-steer*4.2
    speed_needle.rotation.z=deg_to_rad(225.0-270.0*clampf(speed/120.0,0,1))
    rpm_needle.rotation.z=deg_to_rad(225.0-270.0*clampf(rpm/5000.0,0,1))
    gear_display.text=gear
    speed_display.text="%02d km/h"%roundi(speed)
    for light in lamps:
        light.visible=lit
    lamp_mat.emission_energy_multiplier=1.6 if lit else 0.12
    rear_mat.emission_energy_multiplier=1.7 if brake else 0.06

func update_indicators(left: bool,right: bool) -> void:
    indicator_materials[0].emission_energy_multiplier=2.4 if left else 0.04
    indicator_materials[1].emission_energy_multiplier=2.4 if right else 0.04


# Distinct cabin trim and body attachments on the original fleet; hinges remain real.
func add_field_trim(kind: String) -> void:
    var panel_metal:=mat(Color("#b2a691") if kind=="khangai" else (Color("#8e9da8") if kind=="steppe" else Color("#9e9c85")),0.45,.34)
    var dash_col:=Color("#39352d") if kind=="khangai" else (Color("#232d3b") if kind=="steppe" else Color("#333f38"))
    dash.albedo_color=dash_col
    seat.albedo_color=Color("#947b62") if kind=="khangai" else (Color("#4b5b6e") if kind=="steppe" else Color("#645a48"))
    textile.albedo_color=Color("#b1a18b") if kind=="khangai" else (Color("#60778b") if kind=="steppe" else Color("#79766a"))
    var accent:=mat(Color("#75d8c2") if kind=="steppe" else Color("#e1b780"),.50,.12)
    for x in [-.72,.42,.71]:
        rounded(shell,"Field cabin vent trim",Vector3(x,1.385,-.249),Vector3(.196,.108,.009),panel_metal,.003)
        for j in range(4):
            box(shell,"Field vent louver",Vector3(x,1.36+j*.016,-.242),Vector3(.158,.008,.010),dark)
    rounded(shell,"Field console status screen",Vector3(.31,1.48,-.265),Vector3(.25,.090,.024),dark,.009)
    var badge:=label(shell,"FWD / ECO" if kind=="steppe" else ("4WD / TOUR" if kind=="khangai" else "TRAIL / 4WD"),Vector3(.31,1.48,-.25),16,.00135,accent.albedo_color)
    badge.name="FieldCabinScreen"
    for side in [-1.0,1.0]:
        var hood: Node3D=panels["hood"]
        var x: float=side*(.35 if kind=="steppe" else .44)
        bind_panel(beam(shell,"Bonnet pressed crease",Vector3(x,1.325,-1.98),Vector3(x*.84,1.435,-.85),.034,.023,paint),hood)
        for pair in [[panels["driver" if side<0 else "passenger"],-.12],[panels["rear_left" if side<0 else "rear_right"],.99]]:
            var detail:=rounded(shell,"Field door satin trim",Vector3(side*.949,1.40,pair[1]),Vector3(.028,.032,.80 if pair[1]<0 else .64),panel_metal,.007)
            bind_panel(detail,pair[0])
        rounded(shell,"Field fog lamp surround",Vector3(side*.72,.785,-2.24),Vector3(.25,.10,.075),dark,.022)
        rounded(shell,"Field fog optic",Vector3(side*.72,.785,-2.28),Vector3(.17,.065,.028),lens,.012)
    # Fine roof edge strip and original rear reflectors.
    if kind!="steppe":
        for side in [-1.0,1.0]:
            beam(shell,"Field roof gutter",Vector3(side*.85,2.10,-.41),Vector3(side*.85,2.10,1.69),.027,.031,seal)
    for x in [-.62,.62]:
        rounded(shell,"Rear bumper reflector",Vector3(x,.72,2.25),Vector3(.16,.058,.027),lens_red,.010)
