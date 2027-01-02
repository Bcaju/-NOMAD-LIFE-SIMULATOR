extends "res://pro_vehicle_visual.gd"
# Original body variations, not replicas or licensed Toyota assets.
var vehicle_kind: String="khangai"
var body_scale:=Vector3.ONE
var wheel_radius:=0.45

func build() -> void:
    super.build()
    var is_hatch:=vehicle_kind=="steppe"
    body_scale=Vector3(0.92,0.83,1.04) if is_hatch else Vector3(1.075,1.04,1.12)
    wheel_radius=0.33 if is_hatch else 0.45
    # Each variation has distinct functional lights, bumper, roofline and trim.
    for prefix in ["Round headlamp","Machined headlamp bezel","Headlamp optic","Headlamp housing","Front grille","Grille recess","Grille slat","Grille crossbar","Grille inset vertical","Trail nameplate"]:
        hide_parts(shell,prefix)
    for n in shell.get_children():
        if n is Label3D and n.text=="TRAIL PRO": n.hide()
    for side in [-1.0,1.0]:
        if is_hatch:
            var h:=rounded(shell,"Steppe swept lamp",Vector3(side*0.65,1.205,-2.145),Vector3(0.40,0.145,0.05),lamp_mat,0.045)
            h.rotation.z=side*0.18
            rounded(shell,"Steppe rear light",Vector3(side*0.78,1.32,2.135),Vector3(0.18,0.42,0.09),rear_mat,0.04)
        else:
            rounded(shell,"Khangai rectangular housing",Vector3(side*0.65,1.13,-2.14),Vector3(0.42,0.29,0.07),dark,0.025)
            for j in [-1.0,1.0]:
                rounded(shell,"Khangai square headlight",Vector3(side*0.65+j*0.095,1.13,-2.19),Vector3(0.17,0.20,0.035),lamp_mat,0.014)
            rounded(shell,"Khangai fender moulding",Vector3(side*0.92,1.02,0.0),Vector3(0.085,0.16,2.52),dark,0.02)
    if is_hatch:
        for prefix in ["Running board","Step grip","Cabin pillar","Rear lamp surround","Rear lamp","Rear reverse lens","Rear indicator lens","Tail lamp optical rib","Cargo weather seal","Cargo window side frame","Cargo upper window frame","Cargo lower window frame","Rear glass demister","Roof rail","Cargo crossrail","Roof rack mounting shoe"]:
            hide_parts(shell,prefix)
        # Rebuild the sloped hatch glass and roof. Hide the original rear spare.
        var cargo: Node3D=panels["cargo"]
        for n in cargo.get_children():
            if n is Node3D and not n is MeshInstance3D and not n is Label3D:
                n.hide()
            if n is Label3D: n.hide()
        hide_parts(shell,"Rear window")
        hide_parts(shell,"Beveled roof")
        hide_parts(shell,"Quarter glass")
        hide_parts(shell,"Rear side glass")
        hide_parts(shell,"Rear window frame")
        hide_parts(shell,"Rear window vertical")
        var new_roof:=loft(shell,"Steppe fastback roof",[
            [-0.59,0.73,2.02,2.12,0.045],[-0.30,0.78,2.04,2.15,0.05],
            [0.60,0.78,2.04,2.13,0.04],[1.03,0.72,1.94,2.03,0.035]],paint)
        new_roof.name="SteppeFastbackRoof"
        bind_panel(quad(shell,"Steppe raked rear window",PackedVector3Array([Vector3(-0.76,1.47,2.04),Vector3(-0.71,2.02,1.01),Vector3(0.71,2.02,1.01),Vector3(0.76,1.47,2.04)]),glass),cargo)
        for side in [-1.0,1.0]:
            var rear: Node3D=panels["rear_left" if side<0 else "rear_right"]
            bind_panel(quad(shell,"Steppe tapered side glass",PackedVector3Array([Vector3(side*0.84,1.49,0.54),Vector3(side*0.80,1.99,0.54),Vector3(side*0.77,1.91,1.13),Vector3(side*0.84,1.49,1.44)]),glass),rear)
            bind_panel(beam(shell,"Steppe rear frame",Vector3(side*0.80,1.99,0.54),Vector3(side*0.77,1.91,1.13),0.06,0.055,paint),rear)
            beam(shell,"Steppe swept rear pillar",Vector3(side*0.71,2.02,1.03),Vector3(side*0.81,1.47,2.02),0.12,0.12,paint)
            quad(shell,"Steppe quarter",PackedVector3Array([Vector3(side*0.78,1.91,1.13),Vector3(side*0.83,1.48,1.46),Vector3(side*0.80,1.48,1.97),Vector3(side*0.72,1.86,1.31)]),glass)
            # A modest accessory crossbar supports gameplay cargo.
            box(shell,"Steppe rack shoe",Vector3(side*0.58,2.18,0.10),Vector3(0.12,0.11,0.54),dark)
        for z in [-0.17,0.37]:
            box(shell,"Steppe crossbar",Vector3(0,2.24,z),Vector3(1.2,0.055,0.09),dark)
        rounded(shell,"Steppe lower intake",Vector3(0,0.94,-2.16),Vector3(1.24,0.24,0.08),dark,0.04)
        rounded(shell,"Steppe nose trim",Vector3(0,1.23,-2.17),Vector3(0.88,0.065,0.065),bright,0.018)
        rounded(shell,"Steppe body-color bumper",Vector3(0,0.77,-2.17),Vector3(1.77,0.18,0.11),paint,0.04)
        rounded(shell,"Steppe rear spoiler",Vector3(0,1.53,2.04),Vector3(1.45,0.08,0.23),paint,0.022)
        # Lower cabin and longer roof taper give the original compact a distinct silhouette.
        roof.albedo_color=Color("#c4c9c7")
        paint.albedo_color=Color("#b2b9c3")
    else:
        rounded(shell,"Khangai grille",Vector3(0,1.13,-2.15),Vector3(0.87,0.25,0.08),dark,0.02)
        for i in range(6):
            box(shell,"Khangai grille bar",Vector3(0,1.026+i*0.041,-2.20),Vector3(0.83,0.014,0.024),chrome)
        rounded(shell,"Khangai front protection",Vector3(0,0.74,-2.20),Vector3(1.89,0.19,0.16),dark,0.033)
        rounded(shell,"Khangai skid guard",Vector3(0,0.61,-2.21),Vector3(0.90,0.105,0.14),chrome,0.018)
        paint.albedo_color=Color("#6a6d53")
        roof.albedo_color=paint.albedo_color
    shell.scale=body_scale
    for w in wheels:
        w.scale=Vector3.ONE/body_scale*(wheel_radius/0.43)
    for key in ["driver","passenger","rear_left","rear_right"]:
        panels[key].name="Hinge_"+key
    var plate_text:=label(shell,"STEPPE" if is_hatch else "KHANGAI",Vector3(0,0.95,2.25),22,0.0033,Color("#e0e6df"))
    plate_text.name="FleetBadge"

func hide_parts(parent: Node,label_prefix: String) -> void:
    for child in parent.get_children():
        if child is MeshInstance3D and str(child.get_meta("detail_label","")).begins_with(label_prefix):
            child.hide()
        hide_parts(child,label_prefix)

func update_pose(positions: Array[Vector3],roll: Array[float],steer: float,rpm: float,speed: float,gear: String,lit: bool,brake: bool) -> void:
    super.update_pose(positions,roll,steer,rpm,speed,gear,lit,brake)
    for i in range(wheels.size()):
        wheels[i].position=(positions[i]+OFFSET)/body_scale
