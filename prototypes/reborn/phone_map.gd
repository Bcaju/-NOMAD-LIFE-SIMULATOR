extends RefCounted
# Offline, north-up map derived from the very same triangulated driving terrain.
const PIXELS:=Vector2(136,224)
var texture: ImageTexture
var half_extent:=Vector2(340,560)
var zoom:=1.0
var center:=PIXELS*0.5
var waypoint:=Vector2.ZERO
var has_waypoint:=false

func build(world: Node3D) -> void:
    half_extent=Vector2(world.HALF_X,world.HALF_Z)
    var img:=Image.create(int(PIXELS.x),int(PIXELS.y),false,Image.FORMAT_RGB8)
    for y in range(int(PIXELS.y)):
        var z: float=lerpf(-half_extent.y,half_extent.y,(y+0.5)/PIXELS.y)
        var river_x: float=world.river_x(z)
        for x in range(int(PIXELS.x)):
            var wx: float=lerpf(-half_extent.x,half_extent.x,(x+0.5)/PIXELS.x)
            var h: float=world.surface_height(wx,z)
            var relief: float=clampf(h/60.0,0,1)
            var col:=Color("#24493c").lerp(Color("#a09672"),relief)
            if fposmod(h,12.0)<1.6: col=col.darkened(0.16)
            if absf(wx-river_x)<world.RIVER_HALF_WIDTH: col=Color("#429ab9")
            if absf(world.road_distance(wx,z))<4.4: col=Color("#d8c69b")
            if world.town_access(wx,z): col=Color("#c8b890")
            if world.paved_strength(wx,z)>0.5: col=Color("#8b9caa")
            img.set_pixel(x,y,col)
    texture=ImageTexture.create_from_image(img)

func source_rect() -> Rect2:
    var size:=PIXELS/zoom
    return Rect2(center-size*0.5,size)

func clamp_center() -> void:
    var half:=PIXELS/(zoom*2.0)
    center=center.clamp(half,PIXELS-half)

func world_to_pixel(p: Vector2) -> Vector2:
    return ((p+half_extent)/(half_extent*2.0))*PIXELS

func pixel_to_world(p: Vector2) -> Vector2:
    return p/PIXELS*(half_extent*2.0)-half_extent

func to_screen(p: Vector2,rect: Rect2) -> Vector2:
    var src:=source_rect()
    return rect.position+(world_to_pixel(p)-src.position)/src.size*rect.size

func to_world(p: Vector2,rect: Rect2) -> Vector2:
    var src:=source_rect()
    var pixel:=src.position+(p-rect.position)/rect.size*src.size
    return pixel_to_world(pixel.clamp(Vector2.ZERO,PIXELS))

func zoom_by(factor: float) -> void:
    zoom=clampf(zoom*factor,1.0,4.0)
    clamp_center()

func pan(delta: Vector2,rect: Rect2) -> void:
    center-=delta/rect.size*source_rect().size
    clamp_center()

func recenter(p: Vector2) -> void:
    center=world_to_pixel(p)
    clamp_center()

func set_waypoint(p: Vector2) -> void:
    waypoint=p.clamp(-half_extent,half_extent)
    has_waypoint=true

func road_route(world: Node3D,origin: Vector2) -> PackedVector2Array:
    var points:=PackedVector2Array()
    if not has_waypoint: return points
    points.append(origin)
    points.append(Vector2(world.road_x(origin.y),origin.y))
    var steps:=maxi(1,ceili(absf(waypoint.y-origin.y)/9.0))
    for i in range(1,steps+1):
        var z:=lerpf(origin.y,waypoint.y,float(i)/float(steps))
        points.append(Vector2(world.road_x(z),z))
    points.append(waypoint)
    return points

func route_length(points: PackedVector2Array) -> float:
    var length:=0.0
    for i in range(1,points.size()): length+=points[i-1].distance_to(points[i])
    return length
