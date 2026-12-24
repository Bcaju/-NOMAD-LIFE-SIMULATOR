extends Node3D

var models := {}
var car
var world
var active := -1
const GLASS := Color("#173346")
const DARK := Color("#26343d")
const CHROME := Color("#a4b6c0")

func setup(scene) -> void:
    world = scene
    car = scene.vehicle
    car.add_child(self)
    for model in [3,4,6]:
        var body:Node3D = preload("res://scripts/vehicles/pearl.gd").new() if model==4 else Node3D.new()
        models[model] = body
        body.hide()
        add_child(body)
        if model==6: truck(body)
        elif model==4: body.build(car)
        else: hybrid(body)
    update()

func part(body: Node3D,p: Vector3,size_: Vector3,tint: Color,angle:=0.0) -> void:
    world.block(body,p,size_,tint)
    var mesh: MeshInstance3D = body.get_child(-1)
    mesh.rotation_degrees.x = angle
    if tint==GLASS:
        mesh.mesh.material.metallic = 0.45
        mesh.mesh.material.roughness = 0.18

func truck(b: Node3D) -> void:
    part(b,Vector3(0,0.16,0),Vector3(1.67,0.36,4.84),DARK)
    part(b,Vector3(0,0.63,1.55),Vector3(1.96,0.94,1.66),Color.WHITE)
    part(b,Vector3(0,1.47,1.48),Vector3(1.8,0.91,1.44),GLASS)
    part(b,Vector3(0,1.96,1.48),Vector3(1.95,0.14,1.63),Color.WHITE)
    part(b,Vector3(0,0.62,-0.94),Vector3(1.98,0.14,3.25),CHROME)
    part(b,Vector3(0,0.92,-2.51),Vector3(2,0.55,0.11),Color.WHITE)
    part(b,Vector3(0,0.58,2.39),Vector3(1.24,0.34,0.08),DARK)
    for side in [-1,1]:
        part(b,Vector3(side*0.95,0.92,-0.94),Vector3(0.1,0.55,3.2),Color.WHITE)
        for z in [-2.38,-0.93,0.53]:
            part(b,Vector3(side,0.91,z),Vector3(0.03,0.6,0.09),CHROME)
        for z in [0.78,2.21]:
            part(b,Vector3(side*0.9,1.46,z),Vector3(0.11,1,0.1),Color.WHITE)
        part(b,Vector3(side*1.13,1.43,2.04),Vector3(0.19,0.31,0.14),DARK)
        part(b,Vector3(side*0.79,0.75,2.39),Vector3(0.32,0.22,0.06),Color.LIGHT_YELLOW)
        part(b,Vector3(side*0.7,0.39,-2.5),Vector3(0.41,0.18,0.06),Color.CRIMSON)

func hybrid(b: Node3D) -> void:
    var paint := Color("#5997b4")
    var roof := 1.41
    part(b,Vector3(0,0.47,0),Vector3(1.92,0.65,4.46),paint)
    part(b,Vector3(0,0.84,1.49),Vector3(1.89,0.12,1.34),paint,10)
    part(b,Vector3(0,1,-0.27),Vector3(1.75,0.58,1.74),GLASS)
    part(b,Vector3(0,1.07,0.78),Vector3(1.74,0.1,1.09),GLASS,32)
    part(b,Vector3(0,1.04,-1.45),Vector3(1.77,0.1,1.45),GLASS,-24)
    part(b,Vector3(0,roof,-0.18),Vector3(1.78,0.11,1.79),paint)
    part(b,Vector3(0,0.83,-2.13),Vector3(1.92,0.09,0.34),paint)
    part(b,Vector3(0,0.36,2.25),Vector3(1.25,0.24,0.08),DARK)
    for side in [-1,1]:
        part(b,Vector3(side*0.87,1.06,-0.32),Vector3(0.1,0.62,0.1),DARK)
        part(b,Vector3(side*1.01,0.99,0.55),Vector3(0.23,0.14,0.2),paint)
        part(b,Vector3(side*0.76,0.65,2.22),Vector3(0.41,0.15,0.1),Color.LIGHT_YELLOW)
        part(b,Vector3(side*0.82,0.62,-2.25),Vector3(0.21,0.42,0.09),Color.CRIMSON)

func update() -> void:
    var model: int = world.career.data.model
    if active!=model:
        for key in models: models[key].visible = key==model
        active = model
    visible = not car.get_node("Visual").cockpit
    car.get_node("Visual").visible = not models.has(model) and model!=5
