extends RefCounted
# Gameplay coefficients, not measurements of real tires or terrain.
static func sample(world: Node3D, p: Vector3) -> Dictionary:
    var depth: float = maxf(0.0,world.water_y(p.z)-world.surface_height(p.x,p.z))
    var road: bool = absf(world.road_distance(p.x,p.z)) < world.road_width(p.z)
    var rocky: bool = world.surface_normal(p.x,p.z).y < 0.84
    var wet: float = clampf(world.ground_wetness,0.0,1.0)
    var snow: float = clampf(world.snow_cover,0.0,1.0)
    var grip := lerpf(0.91 if road else (0.73 if rocky else 0.80),0.60 if road else 0.40,wet)
    grip = lerpf(grip,0.32,snow)
    var label := "Gravel road" if road else ("Rocky slope" if rocky else "Grass")
    if wet>0.45:
        label = "Wet gravel" if road else "Mud"
    if snow>0.45:
        label = "Snow"
    var drag := lerpf(0.65,1.75,wet if not road else wet*0.3)
    if depth>0.04:
        label = "Shallow water" if depth<0.55 else "Deep water"
        grip = minf(grip,0.55)
        drag += depth*3.0
    return {"label":label,"grip":grip,"depth":depth,"drag":drag}
