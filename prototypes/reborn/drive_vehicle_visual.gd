extends Node3D
# Original, generic expedition utility 4x4. No branded vehicle geometry or badge.
var shell: Node3D
var wheels: Array[Node3D]=[]
var hubs: Array[Node3D]=[]
var wheel_rest: Array[Vector3]=[]
var paint: StandardMaterial3D
var trim: StandardMaterial3D
var glass: StandardMaterial3D
var rubber: StandardMaterial3D
var metal: StandardMaterial3D
var roof: StandardMaterial3D

func mat(color: Color, roughness: float=0.75, metallic: float=0.0) -> StandardMaterial3D:
    var m:=StandardMaterial3D.new()
    m.albedo_color=color
    m.roughness=roughness
    m.metallic=metallic
    return m

func box(parent: Node3D, name_hint: String, at: Vector3, extents: Vector3, m: Material) -> MeshInstance3D:
    var instance:=MeshInstance3D.new()
    instance.name=name_hint
    var mesh:=BoxMesh.new()
    mesh.size=extents
    instance.mesh=mesh
    instance.material_override=m
    instance.position=at
    parent.add_child(instance)
    return instance

func barrel(parent: Node3D,at: Vector3,radius: float,width: float,m: Material,axis: int=0) -> MeshInstance3D:
    var node:=MeshInstance3D.new()
    var mesh:=CylinderMesh.new()
    mesh.top_radius=radius
    mesh.bottom_radius=radius
    mesh.height=width
    mesh.radial_segments=20
    mesh.rings=0
    node.mesh=mesh
    node.material_override=m
    node.position=at
    if axis==0:
        node.rotation.z=PI*0.5
    elif axis==2:
        node.rotation.x=PI*0.5
    parent.add_child(node)
    return node

func build() -> void:
    shell=Node3D.new()
    add_child(shell)
    paint=mat(Color("#315950"),0.46,0.25)
    trim=mat(Color("#282c2b"))
    glass=mat(Color("#243c44"),0.22,0.38)
    rubber=mat(Color("#1e2020"),0.94)
    metal=mat(Color("#a2a6a2"),0.48,0.58)
    roof=mat(Color("#d2cbb6"),0.59)
    var lamp:=mat(Color("#e7e4cb"),0.25)
    var tail:=mat(Color("#a42727"),0.35)
    var amber:=mat(Color("#d5a053"),0.45)
    box(shell,"Underframe",Vector3(0,0.68,0),Vector3(1.52,0.36,3.88),trim)
    box(shell,"Main body",Vector3(0,1.04,0),Vector3(1.88,0.52,4.00),paint)
    box(shell,"Hood",Vector3(0,1.36,-1.36),Vector3(1.83,0.14,1.35),paint)
    box(shell,"Cabin base",Vector3(0,1.44,0.52),Vector3(1.80,0.26,2.70),paint)
    # Recessed opaque tinted cabin, pillar frames and roof panel.
    box(shell,"Window block",Vector3(0,1.76,0.54),Vector3(1.68,0.53,2.48),glass)
    box(shell,"Roof",Vector3(0,2.08,0.56),Vector3(1.81,0.14,2.65),roof)
    for side in [-1.0,1.0]:
        for z in [-0.69,0.22,1.15,1.78]:
            box(shell,"Pillar",Vector3(side*0.85,1.77,z),Vector3(0.105,0.60,0.105),paint)
        box(shell,"Window sill",Vector3(side*0.90,1.49,0.57),Vector3(0.09,0.12,2.66),paint)
        for z in [-0.22,0.77]:
            box(shell,"Handle",Vector3(side*0.95,1.36,z),Vector3(0.04,0.055,0.20),trim)
        box(shell,"Running board",Vector3(side*0.93,0.55,0),Vector3(0.24,0.10,1.55),trim)
        for z in [-1.35,1.35]:
            box(shell,"Fender crown",Vector3(side*0.97,0.94,z),Vector3(0.23,0.15,1.02),trim)
            for end in [-1.0,1.0]:
                box(shell,"Arch end",Vector3(side*0.96,0.77,z+end*0.47),Vector3(0.16,0.26,0.13),trim)
        box(shell,"Mirror stalk",Vector3(side*1.00,1.64,-0.58),Vector3(0.25,0.07,0.08),trim)
        box(shell,"Mirror",Vector3(side*1.15,1.68,-0.58),Vector3(0.13,0.19,0.22),trim)
        box(shell,"Headlight",Vector3(side*0.67,1.22,-2.018),Vector3(0.36,0.24,0.07),lamp)
        box(shell,"Turn lamp",Vector3(side*0.89,1.04,-1.99),Vector3(0.13,0.12,0.08),amber)
        box(shell,"Rear lamp",Vector3(side*0.76,1.13,2.02),Vector3(0.22,0.37,0.07),tail)
    box(shell,"Front grille",Vector3(0,1.17,-2.035),Vector3(0.86,0.30,0.10),trim)
    for row in range(4):
        box(shell,"Grille slat",Vector3(0,1.06+row*0.065,-2.09),Vector3(0.80,0.027,0.035),metal)
    box(shell,"Front bumper",Vector3(0,0.74,-2.10),Vector3(1.98,0.20,0.24),trim)
    box(shell,"Rear bumper",Vector3(0,0.74,2.12),Vector3(1.98,0.20,0.23),trim)
    box(shell,"Rear door",Vector3(0,1.22,2.023),Vector3(1.34,0.55,0.07),paint)
    barrel(shell,Vector3(0,1.24,2.25),0.38,0.25,rubber,2)
    barrel(shell,Vector3(0,1.24,2.40),0.20,0.05,metal,2)
    for x in [-0.70,0.70]:
        box(shell,"Roof rail",Vector3(x,2.18,0.58),Vector3(0.075,0.08,2.30),trim)
    for z in [-0.31,0.95]:
        box(shell,"Roof crossbar",Vector3(0,2.23,z),Vector3(1.68,0.06,0.07),trim)
    for z in [-1.35,1.35]:
        for side in [-1.0,1.0]:
            var pivot:=Node3D.new()
            pivot.position=Vector3(side*0.94,0.44,z)
            shell.add_child(pivot)
            wheels.append(pivot)
            wheel_rest.append(pivot.position)
            var hub:=Node3D.new()
            pivot.add_child(hub)
            hubs.append(hub)
            barrel(hub,Vector3.ZERO,0.43,0.31,rubber)
            barrel(hub,Vector3(side*0.16,0,0),0.24,0.035,metal)
            barrel(hub,Vector3(side*0.18,0,0),0.11,0.042,trim)
            for i in range(5):
                var angle:=TAU*i/5.0
                barrel(hub,Vector3(side*0.19,sin(angle)*0.15,cos(angle)*0.15),0.029,0.045,trim)
            # Small individual tread ridges rotate with the wheel.
            for i in range(20):
                var angle:=TAU*i/20.0
                var tread:=box(hub,"Tread",Vector3(0,sin(angle)*0.425,cos(angle)*0.425),Vector3(0.27,0.028,0.085),rubber)
                tread.rotation.x=-angle+PI*0.5

func reset_pose() -> void:
    shell.basis=Basis.IDENTITY
    shell.position.y=0.0
    for i in range(wheels.size()):
        wheels[i].position=wheel_rest[i]
        wheels[i].rotation.y=0.0
        hubs[i].rotation.x=0.0

func pose(normal: Vector3,roll: float,steer: float,dt: float,world: Node3D,grounded: bool) -> void:
    var target:=Basis(Quaternion(Vector3.UP,Vector3.UP.lerp(normal,0.85).normalized()))
    shell.basis=shell.basis.orthonormalized().slerp(target,minf(dt*7.0,1.0))
    # Adjust only visible axle travel; the collision hull remains unchanged.
    var mean:=0.0
    for i in range(wheels.size()):
        var p:=shell.to_global(wheel_rest[i])
        var offset:=0.0
        if grounded:
            offset=world.surface_height(p.x,p.z)+0.43-p.y
        mean+=offset/float(wheels.size())
    var body_adjust:=clampf(mean,-0.38,0.20) if grounded else -shell.position.y
    shell.position.y=lerpf(shell.position.y,clampf(shell.position.y+body_adjust,-0.45,0.20),minf(dt*8.0,1.0))
    for i in range(wheels.size()):
        var p:=shell.to_global(wheel_rest[i])
        var adjust:=clampf(world.surface_height(p.x,p.z)+0.43-p.y,-0.24,0.24) if grounded else 0.0
        wheels[i].position.y=lerpf(wheels[i].position.y,wheel_rest[i].y+adjust,minf(dt*10.0,1.0))
        wheels[i].rotation.y=steer if i<2 else 0.0
        hubs[i].rotation.x=roll
