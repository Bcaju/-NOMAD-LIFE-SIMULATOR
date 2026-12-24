extends Node3D

var panels := {}
var plate := Label3D.new()
var trailer := Node3D.new()
var world
var car
var paint := StandardMaterial3D.new()
var pivot := Vector3.ZERO

func setup(scene) -> void:
    world = scene
    car = scene.vehicle
    car.get_node("Visual").add_child(self)
    for key in ["Door","Hood","Boot"]:
        var hinge := Node3D.new()
        add_child(hinge)
        panels[key] = hinge
        match key:
            "Door":
                hinge.position = Vector3(1.0,0.86,1.62)
                panel(hinge,Vector3(0,0,-0.65),Vector3(0.09,1.22,1.3))
                world.block(hinge,Vector3(0.055,0.27,-0.65),Vector3(0.04,0.5,1.13),Color.DARK_SLATE_GRAY)
                world.block(hinge,Vector3(0.08,-0.04,-1.1),Vector3(0.05,0.07,0.22),Color.SILVER)
            "Hood":
                hinge.position = Vector3(0,0.85,1.51)
                panel(hinge,Vector3(0,0,0.42),Vector3(1.85,0.09,0.84))
            "Boot":
                hinge.position = Vector3(0,1.62,-2.17)
                panel(hinge,Vector3(0,-0.62,0),Vector3(1.72,1.24,0.1))
                world.block(hinge,Vector3(0,-0.33,-0.06),Vector3(1.44,0.44,0.04),Color.DARK_SLATE_GRAY)
    add_child(plate)
    plate.position = Vector3(0,0.25,-2.31)
    plate.rotation.y = PI
    plate.pixel_size = 0.004
    plate.font_size = 30
    for side in [-1,1]:
        world.block(self,Vector3(side*1.12,1.27,1.72),Vector3(0.28,0.23,0.13),Color.SILVER)
        world.block(self,Vector3(side*0.42,0.87,0.46),Vector3(0.62,0.86,0.2),Color.DIM_GRAY)
        world.block(self,Vector3(side*0.42,0.51,0.8),Vector3(0.62,0.2,0.7),Color.DIM_GRAY)
    world.add_child(trailer)
    trailer.hide()
    world.block(trailer,Vector3.UP*0.55,Vector3(1.8,0.16,2.6),Color.DARK_GRAY)
    world.block(trailer,Vector3(0,0.45,1.9),Vector3(0.12,0.12,1.4),Color.DIM_GRAY)
    for side in [-1,1]:
        world.block(trailer,Vector3(0.86*side,0.89,0),Vector3(0.1,0.65,2.6),Color.SADDLE_BROWN)
        var tire := MeshInstance3D.new()
        var cylinder := CylinderMesh.new()
        cylinder.top_radius = 0.37
        cylinder.bottom_radius = 0.37
        cylinder.height = 0.23
        tire.mesh = cylinder
        tire.material_override = car.get_node("RearLeft/Mesh").mesh.material
        tire.rotation.z = PI/2
        tire.position = Vector3(side,0.37,0)
        trailer.add_child(tire)

func panel(parent, pos, size) -> void:
    world.block(parent,pos,size,Color.WHITE)
    parent.get_child(-1).material_override = paint

func toggle(key: String) -> void:
    var item: Node3D = panels[key]
    item.set_meta("open",not item.get_meta("open",false))

func update(delta: float, state: Dictionary) -> void:
    var moving: bool = car.linear_velocity.length() > 0.6
    for key in panels:
        var hinge: Node3D = panels[key]
        if moving: hinge.set_meta("open",false)
        var angle := 1.25 if hinge.get_meta("open",false) else 0.0
        var target := Vector3(0,-angle,0) if key == "Door" else Vector3(-angle if key == "Hood" else angle,0,0)
        hinge.rotation = hinge.rotation.move_toward(target,delta*3)
    visible = not car.get_node("Visual").cockpit
    plate.text = "%04d УБА" % state.plate
    paint.albedo_color = car.get_node("Visual/LowerBody").material_override.albedo_color
    if state.paint:
        paint.albedo_color = [Color.WHITE,Color.FIREBRICK,Color.STEEL_BLUE,Color.BLACK][state.paint-1]
        for part in ["Roof","LowerBody","Cabin"]:
            car.get_node("Visual/"+part).material_override.albedo_color = paint.albedo_color
    trailer.visible = state.trailer
    if not trailer.visible: return
    var hitch: Vector3 = car.position - car.basis.z * 2.2
    if pivot.distance_to(hitch) > 7: pivot = hitch - car.basis.z * 2.6
    var direction := (hitch - pivot).normalized()
    pivot = hitch - direction * 2.6
    trailer.position = world.ground(Vector2(pivot.x,pivot.z))
    trailer.rotation.y = atan2(direction.x,direction.z)
