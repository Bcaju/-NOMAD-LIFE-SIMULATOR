extends RefCounted
# Original rural architecture kit. Meter-scale geometry, shared generated materials,
# colliders remain the existing building hulls. No imported or copied models.
var camp: Node3D
var wall_texture: ImageTexture
var wall_normal: ImageTexture
var roof_texture: ImageTexture
var glass_material: StandardMaterial3D
var walls: Dictionary={}
var roofs: Dictionary={}
const SILL:=Color("#c8c2b6")
const TRIM:=Color("#474f50")
const PLINTH:=Color("#77766d")

func setup(owner: Node3D) -> void:
    camp=owner
    var noise:=FastNoiseLite.new()
    noise.seed=32041
    noise.frequency=.072
    noise.fractal_octaves=4
    var im:=noise.get_seamless_image(128,128,false,false,.16)
    var normal:=im.duplicate()
    normal.bump_map_to_normal_map(1.6)
    normal.generate_mipmaps()
    wall_normal=ImageTexture.create_from_image(normal)
    im.convert(Image.FORMAT_RGB8)
    for y in range(128):
        for x in range(128):
            var v:=.79+.21*im.get_pixel(x,y).r
            im.set_pixel(x,y,Color(v,v,v))
    im.generate_mipmaps()
    wall_texture=ImageTexture.create_from_image(im)
    var roof_img:=Image.create(64,128,false,Image.FORMAT_RGB8)
    for y in range(128):
        for x in range(64):
            var fold:=pow(.5+.5*cos(TAU*float(x)/16.0),9.0)
            var v:=clampf(.77+.19*fold+.038*sin(float(y)*.24)+.025*noise.get_noise_2d(x,y),0,1)
            roof_img.set_pixel(x,y,Color(v,v,v))
    roof_img.generate_mipmaps()
    roof_texture=ImageTexture.create_from_image(roof_img)
    var win:=Image.create(64,64,false,Image.FORMAT_RGB8)
    for y in range(64):
        for x in range(64):
            var t:=float(y)/63.0
            var c:=Color("#9cbfc9").lerp(Color("#243a40"),smoothstep(.10,.93,t))
            if absf(float(x+y)-53.0)<2.1: c=c.lightened(.2)
            win.set_pixel(x,y,c)
    win.generate_mipmaps()
    glass_material=StandardMaterial3D.new()
    glass_material.albedo_texture=ImageTexture.create_from_image(win)
    glass_material.roughness=.19
    glass_material.metallic=.24

func wall_mat(c: Color) -> StandardMaterial3D:
    if not walls.has(c):
        var m:=StandardMaterial3D.new()
        m.albedo_color=c
        m.albedo_texture=wall_texture
        m.uv1_triplanar=true
        m.uv1_scale=Vector3(1.6,1.6,1.6)
        m.normal_enabled=true
        m.normal_texture=wall_normal
        m.normal_scale=.30
        m.roughness=.93
        m.cull_mode=BaseMaterial3D.CULL_DISABLED
        walls[c]=m
    return walls[c]

func roof_mat(c: Color) -> StandardMaterial3D:
    if not roofs.has(c):
        var m:=StandardMaterial3D.new()
        m.albedo_color=c
        m.albedo_texture=roof_texture
        m.uv1_scale=Vector3(5,3,1)
        m.roughness=.57
        m.metallic=.18
        roofs[c]=m
    return roofs[c]

func part(parent: Node3D,name2: String,p: Vector3,size: Vector3,c: Color,material: Material=null) -> MeshInstance3D:
    var n: MeshInstance3D=camp.box(parent,p,size,c)
    n.name=name2
    if material!=null: n.material_override=material
    return n

func gable(parent: Node3D,half: float,height: float,rise: float,depth: float,m: Material) -> void:
    var s:=SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    for side in [-1.0,1.0]:
        for p in [Vector3(-half,height,depth*side),Vector3(0,height+rise,depth*side),Vector3(half,height,depth*side)]:
            s.set_normal(Vector3(0,0,side))
            s.add_vertex(p)
    var n:=MeshInstance3D.new()
    n.name="ClosedGables"
    n.mesh=s.commit()
    n.material_override=m
    parent.add_child(n)

func facade_window(wall: Node3D,x: float,y: float,w: float,h: float) -> void:
    var n:=Node3D.new()
    n.name="GlazedWindow_"+str(wall.get_child_count())
    wall.add_child(n)
    n.position=Vector3(x,y,0)
    part(n,"Recess",Vector3(0,0,.025),Vector3(w+.12,h+.12,.10),TRIM)
    part(n,"Glass",Vector3(0,0,.084),Vector3(w,h,.025),Color.WHITE,glass_material)
    for sign2 in [-1.0,1.0]:
        part(n,"Jamb",Vector3(sign2*w*.5,0,.115),Vector3(.075,h+.10,.055),SILL)
        part(n,"Lintel",Vector3(0,sign2*h*.5,.115),Vector3(w+.075,.075,.055),SILL)
    part(n,"Mullion",Vector3(0,0,.120),Vector3(.052,h,.050),SILL)
    part(n,"Transom",Vector3(0,.16*h,.123),Vector3(w,.045,.047),SILL)
    part(n,"WindowSill",Vector3(0,-h*.5-.07,.17),Vector3(w+.24,.085,.20),SILL)

func wall_anchor(parent: Node3D,p: Vector3,yaw: float) -> Node3D:
    var n:=Node3D.new()
    parent.add_child(n)
    n.position=p
    n.rotation.y=yaw
    return n

func build(parent: Node3D,size: Vector3,wall_color: Color,roof_color: Color,title: String) -> void:
    var half:=size.x*.5
    var depth:=size.z*.5
    var height:=size.y
    var rise:=.73+size.x*.035
    var wallmat:=wall_mat(wall_color)
    var roofmat:=roof_mat(roof_color)
    part(parent,"PlasterMasonry",Vector3(0,height*.5,0),size,wall_color,wallmat)
    part(parent,"StonePlinth",Vector3(0,.17,0),Vector3(size.x+.10,.34,size.z+.10),PLINTH,wall_mat(PLINTH))
    gable(parent,half,height,rise,depth,wallmat)
    for sign2 in [-1.0,1.0]:
        var extent:=half+.25
        var roof_len:=sqrt(extent*extent+pow(rise*extent/half,2))
        var r:=part(parent,"CorrugatedRoof",Vector3(sign2*extent*.5,height+rise-rise*extent/(2.0*half),0),Vector3(roof_len,.12,size.z+.50),roof_color,roofmat)
        r.rotation.z=-sign2*atan(rise/half)
        part(parent,"EaveGutter",Vector3(sign2*extent,height-.10,0),Vector3(.10,.12,size.z+.42),TRIM)
        for z in [-depth,depth]:
            part(parent,"CornerTrim",Vector3(sign2*(half+.018),height*.53,z),Vector3(.11,height-.35,.11),SILL)
            part(parent,"Downpipe",Vector3(sign2*(half+.15),height*.53,z*.84),Vector3(.08,height-.32,.08),TRIM)
    part(parent,"RidgeCap",Vector3(0,height+rise+.07,0),Vector3(.20,.12,size.z+.46),roof_color.lightened(.12))
    var front:=wall_anchor(parent,Vector3(0,0,depth),0)
    var rear:=wall_anchor(parent,Vector3(0,0,-depth),PI)
    var doorway_width:=1.20 if title!="WORKSHOP" and title!="CO-OP STORAGE" else 1.85
    part(front,"DoorRecess",Vector3(0,1.04,.03),Vector3(doorway_width+.12,2.14,.10),TRIM)
    part(front,"DoorPanel",Vector3(0,1.03,.105),Vector3(doorway_width,2.04,.08),Color("#456269"))
    part(front,"DoorUpperGlass",Vector3(0,1.52,.17),Vector3(doorway_width*.72,.63,.025),Color.WHITE,glass_material)
    part(front,"DoorKickPlate",Vector3(0,.28,.17),Vector3(doorway_width-.12,.18,.025),Color("#89928b"))
    part(front,"DoorHandle",Vector3(doorway_width*.33,1.06,.20),Vector3(.16,.047,.05),Color("#c4c3b2"))
    part(front,"EntryStep",Vector3(0,.10,.50),Vector3(doorway_width+.45,.20,.88),PLINTH)
    part(front,"EntryCanopy",Vector3(0,2.34,.60),Vector3(doorway_width+.45,.10,1.12),roof_color,roofmat)
    for side in [-1.0,1.0]:
        part(front,"CanopyPost",Vector3(side*(doorway_width+.24)*.5,1.18,1.01),Vector3(.085,2.28,.085),TRIM)
        facade_window(front,side*half*.58,1.53,minf(1.35,size.x*.23),1.08)
        facade_window(rear,side*half*.63,1.52,minf(1.44,size.x*.24),1.16)
    # Put a third window on the rear and two on each side. No blank facades.
    facade_window(rear,0,1.52,minf(1.25,size.x*.20),1.16)
    for sign2 in [-1.0,1.0]:
        var sidewall:=wall_anchor(parent,Vector3(sign2*half,0,0),sign2*PI*.5)
        for x in [-depth*.53,depth*.53]: facade_window(sidewall,x,1.54,minf(1.20,size.z*.31),1.10)
        part(sidewall,"Vent",Vector3(0,height-.40,.08),Vector3(.48,.25,.08),TRIM)
        for i in range(4):
            part(sidewall,"VentLouver",Vector3(0,height-.49+i*.058,.14),Vector3(.42,.020,.035),SILL)
    var sign_y:=height-.26
    part(front,"SignBoard",Vector3(0,sign_y,.10),Vector3(minf(size.x*.63,4.9),.37,.12),Color("#25444b"))
    camp.label(front,title,Vector3(0,sign_y,.175),.007)
    var shape:=BoxShape3D.new()
    shape.size=size
    camp.collider(parent,Vector3(0,height*.5,0),shape)
