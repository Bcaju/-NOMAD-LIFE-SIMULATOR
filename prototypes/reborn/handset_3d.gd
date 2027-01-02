extends Node3D
# Original low-poly handheld models built in metric dimensions. +Z is screen.
const Geometry=preload("res://vehicle_geometry.gd")
const HELD_LAYER:=1<<19
var frame: Node3D
var shell: MeshInstance3D
var lens_group: Node3D
var screen_text: Label3D
var screen_material: StandardMaterial3D
var theme_index:=-1
var pieces: Array[MeshInstance3D]=[]
var progress:=0.0
var screen_on:=true
const SCREEN_SIZE:=Vector2(.069,.150)
const SCREEN_Z:=.0074
var live_display: MeshInstance3D
var static_icons: Array[Node3D]=[]
var live_screen:=false
var active_texture: Texture2D

func mat(col: Color,roughness: float=.65,metal: float=0.0,lit: bool=false) -> StandardMaterial3D:
    var m:=StandardMaterial3D.new()
    m.albedo_color=col
    m.roughness=roughness
    m.metallic=metal
    if lit:
        m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    return m

func mesh(parent: Node3D,shape: Mesh,p: Vector3,m: Material,overlay: bool) -> MeshInstance3D:
    var n:=MeshInstance3D.new()
    n.mesh=shape
    n.material_override=m
    n.position=p
    if overlay: n.layers=HELD_LAYER
    n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(n)
    pieces.append(n)
    return n

func rect(parent: Node3D,p: Vector3,dim: Vector3,r: float,m: Material,overlay: bool) -> MeshInstance3D:
    return mesh(parent,Geometry.rounded_box(dim,r),p,m,overlay)

func lens(parent: Node3D,p: Vector3,r: float,m: Material,overlay: bool) -> void:
    var cyl:=CylinderMesh.new()
    cyl.top_radius=r
    cyl.bottom_radius=r
    cyl.height=.004
    cyl.radial_segments=20
    var metal:=mesh(parent,cyl,p,m,overlay)
    metal.rotation.x=PI*.5
    var glass:=SphereMesh.new()
    glass.radius=r*.76
    glass.height=r*1.52
    glass.radial_segments=16
    glass.rings=8
    var n:=mesh(parent,glass,p-Vector3(0,0,.003),mat(Color("#101d35"),.18,.40),overlay)
    n.scale=Vector3(1,1,.22)
    var glint:=SphereMesh.new()
    glint.radius=r*.22
    glint.height=r*.44
    glint.radial_segments=8
    glint.rings=4
    var g:=mesh(parent,glint,p+Vector3(-r*.25,r*.29,-.005),mat(Color("#8ba8d5"),.15,0,true),overlay)
    g.scale.z=.2

func build(skin: int,overlay: bool,with_hand: bool=false) -> void:
    for child in get_children():
        remove_child(child)
        child.queue_free()
    pieces.clear()
    static_icons.clear()
    theme_index=skin
    frame=Node3D.new()
    frame.name="HandsetFrame"
    add_child(frame)
    var col:=Color("#86445a") if skin==0 else Color("#6e809d")
    var metal:=mat(col,.38,.55)
    var dark:=mat(Color("#080f19"),.24,.25)
    var radius:=.0048 if skin==0 else .0028
    shell=rect(frame,Vector3.ZERO,Vector3(.077,.160,.010),radius,metal,overlay)
    rect(frame,Vector3(0,0,.005),Vector3(.073,.156,.002),.001,dark,overlay)
    screen_material=mat(Color("#202e43"),.35,0,true)
    var quad:=QuadMesh.new()
    quad.size=SCREEN_SIZE
    live_display=mesh(frame,quad,Vector3(0,0,SCREEN_Z),screen_material,overlay)
    live_display.name="LivePocketDisplay"
    # Camera dot, earpiece, buttons, port.
    var lens_dot:=SphereMesh.new()
    lens_dot.radius=.0028
    lens_dot.height=.0056
    lens_dot.radial_segments=16
    lens_dot.rings=8
    var dot:=mesh(frame,lens_dot,Vector3(0,.069,.0077),dark,overlay)
    dot.scale.z=.24
    # Hardware micro-detail LOD: only on the close-up held device.
    if overlay:
        for j in range(7):
            rect(frame,Vector3(-.012+j*.004,.077,.0058),Vector3(.0018,.0009,.0014),.0004,dark,overlay)
        # Brushed edges, antenna seam, speaker perforations and chamfered buttons.
        for seam_y in [-.054,.049]:
            for sign2 in [-1.0,1.0]:
                rect(frame,Vector3(sign2*.0382,seam_y,0),Vector3(.0009,.0012,.0096),.00035,dark,overlay)
        for j in range(5):
            rect(frame,Vector3(.012+j*.0035,-.0805,0),Vector3(.0016,.0007,.003),.00030,dark,overlay)
            rect(frame,Vector3(-.012-j*.0035,-.0805,0),Vector3(.0016,.0007,.003),.00030,dark,overlay)
    rect(frame,Vector3(.039,.025,0),Vector3(.002,.023,.004),.0008,metal,overlay)
    rect(frame,Vector3(-.039,.040,0),Vector3(.002,.026,.004),.0008,metal,overlay)
    rect(frame,Vector3(0,-.080,0),Vector3(.010,.0014,.004),.0005,dark,overlay)
    lens_group=Node3D.new()
    frame.add_child(lens_group)
    if skin==0:
        rect(lens_group,Vector3(0,.046,-.006),Vector3(.062,.050,.005),.0023,metal,overlay)
        lens(lens_group,Vector3(-.015,.056,-.010),.011,metal,overlay)
        lens(lens_group,Vector3(.015,.056,-.010),.011,metal,overlay)
        lens(lens_group,Vector3(0,.032,-.010),.007,metal,overlay)
    else:
        rect(lens_group,Vector3(-.019,.033,-.006),Vector3(.026,.071,.005),.0021,metal,overlay)
        for i in range(3): lens(lens_group,Vector3(-.019,.056-i*.023,-.010),.0095,metal,overlay)
    rect(lens_group,Vector3(.023,.021,-.008),Vector3(.006,.006,.0015),.0006,mat(Color("#efd7a3"),.4,0,true),overlay)
    var logo:=Label3D.new()
    logo.text="N"
    logo.font_size=32
    logo.pixel_size=.00032
    logo.modulate=col.lightened(.35)
    logo.position=Vector3(0,-.040,-.006)
    logo.rotation.y=PI
    if overlay: logo.layers=HELD_LAYER
    frame.add_child(logo)
    # Low-cost 3D companion display. Functional app controls stay in the portrait UI.
    screen_text=Label3D.new()
    screen_text.font_size=24
    screen_text.pixel_size=.00032
    screen_text.position=Vector3(0,.045,.0074)
    screen_text.modulate=Color("#e9eff9")
    screen_text.outline_size=2
    screen_text.no_depth_test=false
    if overlay: screen_text.layers=HELD_LAYER
    frame.add_child(screen_text)
    static_icons.append(screen_text)
    for row in range(3):
        for col_idx in range(3):
            var color: Color=[Color("#417768"),Color("#5679a0"),Color("#936652")][(row+col_idx)%3]
            static_icons.append(rect(frame,Vector3((col_idx-1)*.018,.009-row*.021,.008),Vector3(.014,.014,.001),.00045,mat(color,.5,0,true),overlay))
    static_icons.append(rect(frame,Vector3(0,-.072,.008),Vector3(.023,.0015,.0007),.0003,mat(Color("#c5ccd7"),.6,0,true),overlay))
    if with_hand:
        # Rounded palm, knuckles, articulated fingers and jacket cuff.
        var skin_mat:=mat(Color("#bc957b"),.82)
        var nail:=mat(Color("#d7b6a2"),.70)
        var cuff:=mat(Color("#536d59"),.91)
        var palm:=ellipsoid(self,Vector3(.023,-.067,-.021),Vector3(.066,.095,.041),skin_mat,overlay)
        palm.rotation.z=-.18
        for i in range(4):
            var y:=.023-i*.019
            var len2:=.025 if i<3 else .020
            var finger:=ellipsoid(self,Vector3(.040,y,-.010),Vector3(len2,.015,.028),skin_mat,overlay)
            finger.rotation.y=-.58
            var tip:=ellipsoid(self,Vector3(.033,y,.006),Vector3(.018,.014,.015),skin_mat,overlay)
            tip.rotation.y=-.34
            ellipsoid(self,Vector3(.036,y,.013),Vector3(.009,.008,.002),nail,overlay)
        var thumb:=ellipsoid(self,Vector3(-.027,-.035,.009),Vector3(.021,.050,.022),skin_mat,overlay)
        thumb.rotation.z=.48
        var thumb_tip:=ellipsoid(self,Vector3(-.037,-.018,.015),Vector3(.018,.021,.020),skin_mat,overlay)
        thumb_tip.rotation.z=.48
        ellipsoid(self,Vector3(-.039,-.015,.024),Vector3(.010,.012,.003),nail,overlay)
        var sleeve:=rect(self,Vector3(.046,-.151,-.028),Vector3(.069,.135,.052),.024,cuff,overlay)
        sleeve.rotation.z=.20
        var band:=rect(self,Vector3(.029,-.101,-.024),Vector3(.066,.022,.056),.010,mat(Color("#3d5348"),.92),overlay)
        band.rotation.z=.20
    if active_texture!=null: set_screen_texture(active_texture)

func ellipsoid(parent: Node3D,p: Vector3,size: Vector3,m: Material,overlay: bool) -> MeshInstance3D:
    var sphere:=SphereMesh.new()
    sphere.radius=.5
    sphere.height=1
    sphere.radial_segments=18
    sphere.rings=10
    var n:=mesh(parent,sphere,p,m,overlay)
    n.scale=size
    return n

func set_screen_texture(texture: Texture2D) -> void:
    active_texture=texture
    live_screen=texture!=null
    screen_material.albedo_texture=texture
    screen_material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
    screen_material.albedo_color=Color.WHITE if live_screen else Color("#202e43")
    for n in static_icons: n.visible=not live_screen

func update_display(level: int,network: String) -> void:
    if not is_instance_valid(screen_text): return
    screen_text.text="NOMAD\n%d%% · %s"%[level,network]
    if not live_screen:
        screen_material.albedo_color=Color("#202e43") if level>0 else Color("#06090e")
        screen_text.visible=level>0
