extends Node3D

# Local origin at the driver's eye. +X is passenger side, -Z is forward.
const CabinShell=preload("res://scripts/vehicles/cabin_shell.gd")
const BLACK := Color("#11171f")
const RUBBER := Color("#222831")
const GUN := Color("#39434c")
const SILVER := Color("#99a9b4")
const CHROME := Color("#d9e4e5")
const BLUE := Color("#145cbe")
const CYAN := Color("#8af4ce")
var wheel: Node3D
var lever: Node3D
var tree: Node3D
var car
var world
var view: Camera3D
var overlay := Control.new()
var page := 0
var swing := 0.0
var rate := 0.0
var last_velocity := Vector3.ZERO
var active := false
var paint := {}
var power_pos := Vector3(0.042,-0.314,-0.83)
var screen_pos := Vector3(0.306,-0.295,-0.904)
var dash_pos := Vector3(0.33,-0.164,-1.24)

func setup(scene, hud: Control) -> void:
    world = scene
    car = world.vehicle
    view = car.get_node("Camera")
    car.add_child(self)
    rotation.y = PI
    position = Vector3(0.20,1.46,0.53)
    hide()
    hud.add_child(overlay)
    overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    overlay.draw.connect(draw_panel)
    overlay.hide()
    process_priority = 5

func material(tint:Color) -> StandardMaterial3D:
    if not paint.has(tint):
        var m := StandardMaterial3D.new()
        m.albedo_color = tint
        m.roughness = 0.42 if tint in [SILVER,CHROME,BLUE] else 0.85
        m.metallic = 0.35 if tint in [SILVER,CHROME] else 0.05
        m.emission_enabled = true
        m.emission = tint
        m.emission_energy_multiplier = 0.56 if tint!=CYAN else 1.3
        paint[tint] = m
    return paint[tint]

func mesh_part(parent:Node3D,mesh:Mesh,p:Vector3,tint:Color) -> MeshInstance3D:
    var item := MeshInstance3D.new()
    item.mesh = mesh
    item.position = p
    item.material_override = material(tint)
    item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(item)
    return item

func box(parent:Node3D,p:Vector3,d:Vector3,tint:Color,angle:=0.0) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = d
    var item := mesh_part(parent,mesh,p,tint)
    item.rotation.z = angle
    return item

func oval(parent:Node3D,p:Vector3,d:Vector3,tint:Color) -> MeshInstance3D:
    var mesh := SphereMesh.new()
    mesh.radial_segments = 24
    mesh.rings = 12
    var item := mesh_part(parent,mesh,p,tint)
    item.scale = d
    return item

func ring(parent:Node3D,p:Vector3,r:float,thickness:float,tint:Color,aspect:=1.0) -> MeshInstance3D:
    var torus := TorusMesh.new()
    torus.inner_radius = r-thickness
    torus.outer_radius = r+thickness
    torus.rings = 48 if r>0.1 else 24
    torus.ring_segments = 10
    var item := mesh_part(parent,torus,p,tint)
    item.rotation.x = PI/2
    item.scale.z = aspect
    return item

# Rounded rectangular instrument shells with a rolled lip and tapered base.
func shell(parent:Node3D,p:Vector3,size_:Vector3,tint:Color,taper:=0.0) -> void:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var previous: Array[Vector3] = []
    for section in [Vector2(-0.5,0.9),Vector2(0.23,1),Vector2(0.46,0.98),Vector2(0.5,0.92)]:
        var row: Array[Vector3] = []
        for i in 32:
            var a := TAU*i/32.0
            var u := signf(cos(a))*pow(absf(cos(a)),0.42)
            var v := signf(sin(a))*pow(absf(sin(a)),0.42)
            row.append(Vector3(u*(1+taper*v)*0.5*section.y,v*0.5*section.y,section.x)*size_)
        if not previous.is_empty():
            for i in 32:
                var j := (i+1)%32
                for vertex in [previous[i],row[i],row[j],previous[i],row[j],previous[j]]:
                    st.add_vertex(vertex)
        previous = row
    for i in 32:
        st.add_vertex(Vector3(0,0,size_.z*0.5))
        st.add_vertex(previous[(i+1)%32])
        st.add_vertex(previous[i])
    st.generate_normals()
    mesh_part(parent,st.commit(),p,tint)

func assemble() -> void:
    CabinShell.new().build(self,4)
    # Cowl, dash and windshield pillars
    shell(self,Vector3(0.17,-0.45,-1.14),Vector3(2.14,0.49,0.41),GUN)
    shell(self,Vector3(0.14,-0.51,-1.04),Vector3(2.08,0.52,0.33),RUBBER)
    shell(self,Vector3(0.33,-0.182,-1.37),Vector3(0.99,0.19,0.21),RUBBER)
    shell(self,Vector3(0.33,-0.17,-1.267),Vector3(0.83,0.113,0.036),BLACK)
    box(self,Vector3(0.17,-0.23,-0.931),Vector3(1.92,0.009,0.015),SILVER)
    for sign_ in [-1,1]:
        var side: float = sign_
        var x := 0.16+side*0.97
        var pillar := box(self,Vector3(x,0.099,-0.84),Vector3(0.11,1.18,0.15),SILVER,side*0.34)
        pillar.rotation.x = 0.56
        shell(self,Vector3(x,-0.419,-0.55),Vector3(0.23,0.48,1.07),RUBBER)
        box(self,Vector3(x-side*0.1,-0.30,-0.51),Vector3(0.045,0.034,0.6),SILVER)
        shell(self,Vector3(x+side*0.06,-0.11,-0.68),Vector3(0.24,0.15,0.12),BLACK)
        shell(self,Vector3(x+side*0.06,-0.11,-0.61),Vector3(0.21,0.123,0.025),Color("#638190"))
    # Center stack
    shell(self,Vector3(0.31,-0.43,-0.934),Vector3(0.45,0.46,0.145),SILVER,0.19)
    shell(self,Vector3(0.307,-0.298,-0.85),Vector3(0.25,0.128,0.04),BLACK)
    screen_pos.z = -0.827
    for i in range(2):
        var x := 0.17+i*0.27
        box(self,Vector3(x,-0.201,-0.934),Vector3(0.252,0.034,0.03),BLACK)
        box(self,Vector3(x,-0.201,-0.916),Vector3(0.25,0.004,0.006),CHROME)
        box(self,Vector3(x,-0.2,-0.91),Vector3(0.034,0.01,0.01),SILVER)
        var column := 0.14+i*0.335
        oval(self,Vector3(column,-0.261,-0.849),Vector3.ONE*0.042,GUN)
        ring(self,Vector3(column,-0.261,-0.829),0.017,0.002,CHROME)
        for j in range(3):
            box(self,Vector3(column,-0.299-j*0.024,-0.853),Vector3(0.058,0.021,0.015),GUN)
    shell(self,Vector3(0.304,-0.39,-0.854),Vector3(0.32,0.041,0.022),BLACK)
    for i in range(6):
        box(self,Vector3(0.18+i*0.049,-0.427,-0.85),Vector3(0.044,0.025,0.018),GUN)
    oval(self,power_pos,Vector3(0.075,0.075,0.035),BLACK)
    ring(self,power_pos+Vector3.BACK*0.014,0.034,0.003,CHROME)
    ring(self,power_pos+Vector3.BACK*0.018,0.016,0.002,CYAN)
    box(self,power_pos+Vector3(0,0.014,0.022),Vector3(0.004,0.023,0.004),CYAN)
    shell(self,Vector3(0.259,-0.546,-0.77),Vector3(0.37,0.174,0.23),GUN,0.08)
    ring(self,Vector3(0.217,-0.499,-0.665),0.068,0.007,CHROME,0.62)
    lever = Node3D.new()
    add_child(lever)
    lever.position = Vector3(0.217,-0.5,-0.665)
    box(lever,Vector3(0,0.035,0.017),Vector3(0.03,0.083,0.034),SILVER)
    oval(lever,Vector3(0,0.07,0.035),Vector3(0.067,0.081,0.06),BLUE)
    oval(self,Vector3(0.356,-0.489,-0.65),Vector3(0.054,0.04,0.024),Color("#da3644"))
    # Wheel, spokes, thumb controls and three oval badge
    wheel = Node3D.new()
    add_child(wheel)
    wheel.position = Vector3(-0.195,-0.285,-0.636)
    wheel.rotation.x = -0.21
    ring(wheel,Vector3.ZERO,0.19,0.018,BLACK)
    ring(wheel,Vector3(0,0,0.011),0.178,0.0025,GUN)
    for side in [-1,1]:
        box(wheel,Vector3(side*0.13,0.018,0),Vector3(0.128,0.055,0.036),BLACK)
        box(wheel,Vector3(side*0.079,-0.071,0.008),Vector3(0.033,0.221,0.035),SILVER,-side*0.27)
        oval(wheel,Vector3(side*0.102,0.018,0.023),Vector3(0.064,0.062,0.028),GUN)
        ring(wheel,Vector3(side*0.102,0.018,0.034),0.028,0.0018,CHROME)
        for j in range(4):
            var a := j*PI/2
            box(wheel,Vector3(side*0.102+cos(a)*0.019,0.018+sin(a)*0.019,0.037),Vector3(0.006,0.002,0.002),CHROME,a)
    shell(wheel,Vector3(0,-0.011,0.012),Vector3(0.158,0.174,0.056),RUBBER,0.18)
    ring(wheel,Vector3(0,0.018,0.044),0.033,0.0026,CHROME,0.65)
    ring(wheel,Vector3(0,0.018,0.045),0.007,0.002,CHROME,2.8)
    ring(wheel,Vector3(0,0.025,0.046),0.022,0.002,CHROME,0.38)
    tree = Node3D.new()
    add_child(tree)
    tree.position = Vector3(0.27,0.31,-0.85)
    box(tree,Vector3(0,-0.062,0),Vector3(0.002,0.124,0.002),BLACK)
    for i in 4:
        var leaf := PrismMesh.new()
        leaf.size = Vector3(0.047+i*0.015,0.064,0.005)
        mesh_part(tree,leaf,Vector3(0,-0.137-i*0.023,0),Color("#173e43"))
    box(tree,Vector3(0,-0.24,0),Vector3(0.019,0.022,0.005),GUN)

    fit_hands(0.19)
    for parent in [self,wheel,lever,tree]:
        batch(parent)

# Combine like materials under each independently animated pivot.
func batch(parent: Node3D) -> void:
    var surfaces := {}
    for child in parent.get_children():
        if not child is MeshInstance3D or child.name=="CabinShell": continue
        var mat: Material = child.material_override
        if not surfaces.has(mat):
            var builder := SurfaceTool.new()
            builder.begin(Mesh.PRIMITIVE_TRIANGLES)
            surfaces[mat] = builder
        var arrays: Array = child.mesh.surface_get_arrays(0)
        var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
        var order = arrays[Mesh.ARRAY_INDEX]
        var normal_matrix: Basis = child.transform.basis.inverse().transposed()
        var st: SurfaceTool = surfaces[mat]
        for idx in (range(points.size()) if order==null or order.is_empty() else order):
            st.set_normal((normal_matrix*normals[idx]).normalized())
            st.add_vertex(child.transform*points[idx])
        child.free()
    for mat in surfaces:
        var item := MeshInstance3D.new()
        surfaces[mat].index()
        item.mesh = surfaces[mat].commit()
        item.material_override = mat
        item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        parent.add_child(item)

func project(p:Vector3) -> Vector2:
    return view.unproject_position(to_global(p))

# Project both dashboard axes into the HUD, including foreshortening on side looks.
func panel_frame(p:Vector3,metres:float) -> Transform2D:
    var origin:=project(p)
    var right:=project(p+Vector3.RIGHT*metres)-origin
    var down:=project(p+Vector3.DOWN*metres)-origin
    return Transform2D(right,down,origin)

func on_panel(p:Vector3) -> bool:
    if view.is_position_behind(to_global(p)): return false
    return overlay.get_viewport_rect().grow(140).has_point(project(p))

func draw_text(at:Vector2,text:String,width:float,size_:int,color:Color) -> void:
    overlay.draw_string(ThemeDB.fallback_font,at+Vector2(-width/2,size_*0.34),text,HORIZONTAL_ALIGNMENT_CENTER,width,size_,color)

func alerts() -> Array[String]:
    var result: Array[String] = []
    if car.transmission.flat>=0: result.append("TYRE")
    if car.water_depth>0.45: result.append("DEEP")
    if car.parking_brake: result.append("(P)")
    if car.condition.fuel <= car.condition.CAPACITY * 0.12: result.append("FUEL")
    if car.condition.temperature > 105: result.append("HOT")
    if car.condition.health < 30: result.append("CHECK")
    return result

func draw_fracture() -> void:
    if car.transmission.damage<45 or world.career.data.model==5: return
    var size:=overlay.size
    var glass:=Vector3(0.56,0.17,-1.2)
    if not on_panel(glass): return
    var center:=project(glass)
    var radius:=size.y*minf(0.27,car.transmission.damage*0.0027)
    var ink:=Color(0.83,0.93,1,0.51)
    for i in 11:
        var ray:=Vector2.RIGHT.rotated(i*TAU/11.0+0.11*sin(i*5.0))
        var bend:=center+ray*radius*0.36
        var tip:=bend+ray.rotated(sin(i)*0.27)*radius*(0.28+0.32*absf(sin(i*7.0)))
        overlay.draw_line(center,bend,ink,1.3,true)
        overlay.draw_line(bend,tip,ink,1,true)
        overlay.draw_line(bend,bend+ray.rotated(1.05)*radius*0.19,ink,0.8,true)

func draw_alerts(anchor:Vector3,metres:float) -> void:
    var lamps := alerts()
    if lamps.is_empty(): return
    overlay.draw_set_transform_matrix(panel_frame(anchor,metres))
    var width := lamps.size()*42.0
    overlay.draw_rect(Rect2(-width/2,-9,width,18),BLACK)
    for i in lamps.size():
        var ink := Color("#ffb642") if lamps[i] in ["FUEL","CHECK"] else Color("#ff6651")
        draw_text(Vector2(21+i*42-width/2,0), lamps[i], 42, 11, ink)
    overlay.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func drive_readout() -> String:
    if car.linear_velocity.length()<0.3: return "STOP"
    if car.brake>0.5: return "BRAKE"
    if car.transmission.automatic and car.transmission.selector=="B": return "ENGINE BRAKE"
    if absf(car.motor.throttle)<0.03: return "COAST"
    return "POWER %d%%"%roundi(absf(car.motor.throttle)*100)

func draw_panel() -> void:
    if active and absf(view.yaw)<0.6: draw_fracture()
    if not active or absf(view.yaw)>1.24 or not car.motor.running or view.is_position_behind(to_global(dash_pos)): return
    draw_alerts(dash_pos+Vector3.DOWN*0.065,0.0025)
    overlay.draw_set_transform_matrix(panel_frame(dash_pos,0.0025))
    draw_text(Vector2(-75,0),"%d" % roundi(car.linear_velocity.length()*3.6),92,32,CYAN)
    draw_text(Vector2(-21,5),"km/h",52,13,CYAN)
    var gear := str(car.transmission.selector) if car.transmission.automatic else str(car.motor.gear)
    draw_text(Vector2(-131,0),gear,32,22,CHROME)
    for i in range(12):
        var lit: bool = i < roundi(car.condition.fuel/77.0*12)
        overlay.draw_rect(Rect2(28+i*8,-6,6,11),CYAN if lit else GUN)
    draw_text(Vector2(136,0),"F",16,14,CYAN)
    if view.is_position_behind(to_global(screen_pos)):
        overlay.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
        return
    overlay.draw_set_transform_matrix(panel_frame(screen_pos,0.00185))
    draw_text(Vector2(0,-13),["TRIP","GPS","DRIVE","AVG"][page],120,15,Color.WHITE)
    var readout: String = [car.condition.trip_display(),
        "%s  %dm" % [world.map.place_label(world.map.title),Vector2(car.position.x,car.position.z).distance_to(world.map.destination)],
        drive_readout(),
        car.condition.economy_display()][page]
    draw_text(Vector2(0,11),readout,134,14,CYAN)
    overlay.draw_set_transform_matrix(panel_frame(Vector3(0.304,-0.39,-0.84),0.00185))
    draw_text(Vector2.ZERO,"COOLANT   %d°C     %s" % [car.condition.temperature,gear],170,12,CYAN)
    overlay.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func _unhandled_input(event:InputEvent) -> void:
    if not active or absf(view.yaw)>1.24 or not overlay.is_visible_in_tree() or event.device == -1: return
    if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT):
        if car.mobile_controls.hand_area.has_point(event.position): return
        if not event.pressed: return
        if event.position.distance_to(project(power_pos))<29:
            if car.linear_velocity.length()<0.45: car.vehicle_action("START")
        elif on_panel(screen_pos) and Rect2(-66,-36,132,72).has_point(panel_frame(screen_pos,0.00185).affine_inverse()*event.position):
            page = (page+1)%4
        else: return
        get_viewport().set_input_as_handled()

func _process(delta:float) -> void:
    var enabled: bool = world.career.data.model==4 and view.current and view.mode==1
    if enabled!=active:
        active = enabled
        if enabled and wheel==null: assemble()
        visible = enabled
        overlay.visible = enabled
        last_velocity = car.linear_velocity
    if not active: return
    car.get_node("Cockpit").hide()
    wheel.rotation.z = lerpf(wheel.rotation.z,car.steering*5.22,1-exp(-delta*13))
    update_hands(delta)
    var lateral: float = (car.linear_velocity-last_velocity).dot(car.global_basis.x)/maxf(delta,0.001)
    last_velocity = car.linear_velocity
    var dt := minf(delta,0.045)
    rate += (-34*swing-4*rate+clampf(lateral,-8,8))*dt
    swing = clampf(swing+rate*dt,-0.44,0.44)
    tree.rotation.z = swing
    lever.rotation.z = lerpf(lever.rotation.z,{"R":0.32,"D":-0.21,"B":-0.4}.get(car.transmission.selector,0.0),minf(1,dt*12))
    overlay.queue_redraw()

# Finger pads wrap the rim. Counter-rotate above lock so the wrists regrip.
var gloves:Node3D
var shift_hand:Node3D
var forearms:Array[Node3D]=[]
var palms:Array[Node3D]=[]
var shift_key:=""
var reach:=0.0
func fit_hands(radius:float) -> void:
    forearms.clear()
    palms.clear()
    var leather:bool=world.career.data.model==1
    var palm_tone:=Color("#bd825b") if leather else RUBBER
    var finger_tone:=Color("#d49a70") if leather else BLACK
    gloves=Node3D.new()
    wheel.add_child(gloves)
    for side in [-1,1]:
        var palm:=Vector3(side*radius,0,0.021)
        var hand:=Node3D.new()
        gloves.add_child(hand)
        if side==1: shift_hand=hand
        oval(hand,palm,Vector3(0.062,0.092,0.056),palm_tone)
        oval(hand,palm+Vector3(-side*0.025,0.021,0.014),Vector3(0.028,0.054,0.029),finger_tone)
        for i in 4:
            oval(hand,palm+Vector3(side*0.017,0.031-i*0.019,-0.019),Vector3(0.038,0.018,0.054),finger_tone)
        var cuff:=oval(hand,palm+Vector3(side*0.014,-0.051,0.03),Vector3(0.064,0.091,0.064),GUN)
        cuff.rotation.x=-0.66
        batch(hand)
        palms.append(hand)
        var sleeve:=oval(gloves,Vector3.ZERO,Vector3.ONE,Color("#293544"))
        forearms.append(sleeve)
    shift_key=""
    reach=0


func update_hands(dt:float) -> void:
    if not is_instance_valid(gloves): return
    gloves.visible=Settings.values.hands
    gloves.rotation.z=clampf(wheel.rotation.z,-0.78,0.78)-wheel.rotation.z

    var key:=str(car.transmission.selector if car.transmission.automatic else car.motor.gear)
    if key!=shift_key:
        reach=0.5 if shift_key!="" else 0.0
        shift_key=key
    reach=maxf(0,reach-dt)
    var target:=lever.to_global(Vector3(0,0.106,0.017))
    var grip:=Vector3(0.19 if world.career.data.model==4 else (0.177 if world.career.data.model==6 else 0.164),0,0.021)
    shift_hand.position=(gloves.to_local(target)-grip)*sin(reach*TAU)
    for i in 2:
        var side:=float(i*2-1)
        var elbow:=gloves.to_local(to_global(wheel.position+Vector3(side*0.274,-0.255,0.235)))
        var wrist:=palms[i].position+Vector3(side*(grip.x+0.014),-0.046,0.052)
        var span:=wrist-elbow
        var pose:=Basis(Quaternion(Vector3.UP,span.normalized()))
        forearms[i].transform=Transform3D(pose.scaled_local(Vector3(0.091,span.length()+0.055,0.096)),(elbow+wrist)*0.5)
