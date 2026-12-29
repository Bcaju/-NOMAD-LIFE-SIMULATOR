extends RefCounted
const Roads=preload("res://scripts/world/soum_roads.gd")
const Geo=preload("res://scripts/world/geography.gd")

const NAMES := ["DIRT", "GRASS", "ROCK", "SAND", "MUD"]
const GRIP := [1.0, 0.78, 0.94, 0.55, 0.38]
const RESISTANCE := [0.015, 0.03, 0.035, 0.065, 0.085]

static func road_distance(x: float, z: float) -> float:
    var center := sin(z * 0.005) * 40.0 + sin(z * 0.012) * 12.0
    var branch := center + 65.0 * sin((z + 120.0) * 0.009)
    return minf(absf(x - center), absf(x - branch)) if z >= -120.0 and z <= 230.0 else absf(x - center)

static func yard(x:float,z:float) -> bool:
    return absf(x-20)<=19 and z>=-114 and z<=-58

const STREETS:=[Rect2(38.5,-126.5,7,54),Rect2(27,-126.5,66,7),Rect2(64.5,-123,7,69),Rect2(35,-79.5,33,7)]

static func street(x:float,z:float) -> bool:
    if x<27 or x>93 or z< -127 or z> -54: return false
    for rect:Rect2 in STREETS:
        if rect.has_point(Vector2(x,z)): return true
    return false

static func paved(x:float,z:float) -> bool:
    if street(x,z): return true
    if absf(x+360.)<=93. and absf(z)<=3.15: return true
    return Roads.near(Vector2(x,z)) or Geo.playable(x,z)==127 or yard(x,z) or (z< -100 and absf(x-sin(z*0.005)*40-sin(z*0.012)*12)<3.1) or (x>=-26 and x<=1 and absf(z+76)<3)

static func classify(x: float, z: float) -> int:
    if road_distance(x, z) <= 3.0 or paved(x,z):
        return 0
    var field := sin(x * 0.025) * cos(z * 0.025)
    if field > 0.75:
        return 2
    if field < -0.75:
        return 3
    if sin(x * 0.017 + z * 0.023) > 0.93:
        return 4
    return 1


static func water_depth(point: Vector3) -> float:
    if absf(point.x+360.)<=14. and absf(point.z)<=3.5 and point.y>=-2.6: return 0.
    if Roads.near(Vector2(point.x,point.z)): return 0.0
    if Geo.playable(point.x,point.z)==255: return 0.38
    if absf(point.z)<=400 and absf(point.x+360-12*sin(point.z*0.015))<=4:
        return maxf(0.0,-3.8-point.y)
    if Vector2(point.x+120,point.z-220).length_squared()<=900:
        return maxf(0.0,-2.6685-point.y)
    return 0.0
