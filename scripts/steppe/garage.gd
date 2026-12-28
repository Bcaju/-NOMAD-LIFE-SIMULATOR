extends Node3D

var panels := {}
var blanket := Node3D.new()
var plate := Label3D.new()
var trailer := Node3D.new()
var world
var car
var paint := StandardMaterial3D.new()
var pivot := Vector3.ZERO
var last_model := -1
var entry_time := 0.0

var passenger: Node3D
var doorstep: Vector3
var exiting := false
var knees: Array[Node3D] = []

func finish_transfer() -> void:
    if not is_instance_valid(passenger): return
    passenger.free()
    knees.clear()
    world.rider.body.visible = not world.rider.first_person

func animate_transfer() -> void:
    if not is_instance_valid(passenger): return
    var rider = world.rider
    if entry_time <= 0 or rider.walking != exiting or rider.mounted or car.linear_velocity.length() > 0.6 or rider.first_person:
        finish_transfer()
        return
    var t := smoothstep(0.06, 0.69, 0.85-entry_time)
    var outside := t if exiting else 1.0-t
    var seat := Vector3(0.45, -0.16, panels.Door.position.z-0.89)
    var step := Vector3(1.24, 0.2, seat.z-0.32)
    var foot: Vector3 = to_local(rider.global_position) if exiting else doorstep
    passenger.position = seat.bezier_interpolate(step, step, foot, outside)
    var bend := sin(PI*outside)
    passenger.rotation = Vector3(-0.48*bend, PI-1.25*bend, 0)
    for i in 2:
        knees[i].rotation.x = (1.0-outside)*1.18 + bend*(0.36 if i==0 else -0.36)

func swing_door() -> void:
    finish_transfer()
    var rider = world.rider
    doorstep = to_local(rider.global_position)
    exiting = rider.walking
    if doorstep.x > 0 and not rider.first_person and not car.get_node("Visual").cockpit:
        passenger = rider.body.duplicate(0)
        add_child(passenger)
        passenger.show()
        for leg in rider.legs:
            knees.append(passenger.get_child(leg.get_index()))
        rider.body.hide()

    entry_time=0.85
    panels.Door.set_meta("open",true)

func setup(scene) -> void:
    world = scene
    car = scene.vehicle
    last_model=world.career.data.model
    car.add_child(self)
    add_child(blanket)
    var cloth := Color("#364655")
    world.block(blanket,Vector3.ZERO,Vector3(1.94,0.06,1.07),cloth)
    for side in [-1,1]:
        world.block(blanket,Vector3(side*0.97,-0.18,0),Vector3(0.04,0.4,1.07),cloth)
        world.block(blanket,Vector3(side*0.58,0.035,0),Vector3(0.04,0.02,1.07),Color("#e39c47"))
    for key in ["Door","Passenger","Hood","Boot"]:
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
    var idx:int=world.career.data.model
    blanket.visible = state.covered and idx!=5
    blanket.position = Vector3(0, [0.86,1.02,0.93,0.64,0.64,0,2.08][idx], 1.76 if idx!=6 else 1.42)
    # Model changes reset hinges before the first command on a new body.
    if idx!=last_model:
        last_model=idx
        for item in panels.values():
            item.rotation=Vector3.ZERO
            item.set_meta("open",false)
        entry_time=0
        panels.Door.position=Vector3(1.01,0.86,1.04 if idx==0 and "drive_hud" in world else 1.62)
        panels.Hood.position=Vector3(0,0.85,1.16 if idx==0 and "drive_hud" in world else 1.51)
        panels.Boot.position=Vector3(0,1.62,-2.17)
        if idx in [3,4,6]:
            panels.Door.position=Vector3(1.01,0.49 if idx!=6 else 0.98,1.02 if idx!=6 else 2.18)
            panels.Hood.position=Vector3(0,0.51 if idx!=6 else 0.91,1.36 if idx!=6 else 2.13)
            panels.Boot.position=Vector3(0,0.81 if idx!=6 else 1.19,-2.28 if idx!=6 else -2.52)
    animate_transfer()
    if entry_time>0:
        entry_time-=delta
        if entry_time<=0:
            finish_transfer()
            panels.Door.set_meta("open",false)
    var moving: bool = car.linear_velocity.length() > 0.6
    for key in panels:
        var hinge: Node3D = panels[key]
        if moving: hinge.set_meta("open",false)
        var angle := 1.25 if hinge.get_meta("open",false) else 0.0
        var target := Vector3(0,-angle,0) if key == "Door" else Vector3(angle if key=="Boot" else -angle,0,0)
        if key=="Passenger": target=Vector3(0,angle,0)
        hinge.visible=(idx==0 and not "drive_hud" in world) or angle>0 or hinge.rotation.length()>0.01
        var integrated:bool=idx in [1,3,4] or (idx in [0,2] and key=="Hood") or (idx==6 and key=="Boot")
        for panel in hinge.get_children(): panel.visible=not integrated or not "drive_hud" in world
        var shutting := angle==0 and not hinge.rotation.is_zero_approx()
        hinge.rotation = hinge.rotation.move_toward(target,delta*3)
        if shutting and hinge.rotation.is_zero_approx(): car.road_audio.closed()
    visible = idx!=5 and not car.get_node("Visual").cockpit
    for child in get_children():
        if child is MeshInstance3D: child.visible=idx==0 and not "drive_hud" in world
    plate.position=Vector3(0.0,[0.25,0.44,0.44,0.0,0.0,0.2,0.35][idx],-[2.31,2.31,2.4,2.326,2.326,1.2,2.54][idx])
    plate.text = "%04d УБА" % state.plate
    paint.albedo_color = car.get_node("Visual/LowerBody").material_override.albedo_color
    if idx!=0 and "drive_hud" in world: paint.albedo_color=Color.hex(world.drive_hud.models.COLORS[idx])
    if state.paint:
        paint.albedo_color = world.household.FINISHES[state.paint-1]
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
