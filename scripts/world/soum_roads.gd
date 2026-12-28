extends RefCounted

# A deterministic game network, not surveyed highways. Store only links near
# each 100 m tile so wheels and the terrain shader use the same centre lines.
const DATA=preload("res://scripts/frontier/atlas_data.gd").DATA
static var points:=PackedVector2Array()
static var links:Array[Vector4]=[]
static var tiles:={}
static var texture:ImageTexture
static var stride:=1

static func build() -> void:
    if texture: return
    for region in DATA:
        for site in DATA[region][1]:
            points.append(Vector2((site[1]-103.5)*472.0,(47.0-site[2])*692.0))
    # Prim's tree keeps even the remotest district connected.
    var nearest:=PackedInt32Array()
    var cost:=PackedFloat32Array()
    nearest.resize(points.size())
    cost.resize(points.size())
    cost.fill(INF)
    var at:=0
    for step in points.size()-1:
        cost[at]=-1
        var next:=-1
        for i in points.size():
            if cost[i]<0: continue
            var d:=points[i].distance_squared_to(points[at])
            if d<cost[i]:
                cost[i]=d
                nearest[i]=at
            if next<0 or cost[i]<cost[next]: next=i
        var a:=points[nearest[next]]
        var b:=points[next]
        at=next
        if a.is_equal_approx(b): continue
        var id:=links.size()
        links.append(Vector4(a.x,a.y,b.x,b.y))
        var lo:=tile(a.min(b)-Vector2.ONE*24)
        var hi:=tile(a.max(b)+Vector2.ONE*24)
        for x in range(lo.x,hi.x+1):
            for y in range(lo.y,hi.y+1):
                var mid:=Vector2(x*100+50,y*100+50)
                if mid.distance_to(Geometry2D.get_closest_point_to_segment(mid,a,b))>96: continue
                var key:=Vector2i(x,y)
                if not tiles.has(key): tiles[key]=[]
                tiles[key].append(id)
                stride=maxi(stride,tiles[key].size()+1)
    var image:=Image.create(160*stride,80,false,Image.FORMAT_RGBAF)
    image.fill(Color(0,0,0,0))
    for key in tiles:
        var col:int=(key.x+80)*stride
        var row:int=key.y+40
        image.set_pixel(col,row,Color(tiles[key].size(),0,0))
        for i in tiles[key].size():
            var e:=links[tiles[key][i]]
            image.set_pixel(col+i+1,row,Color(e.x,e.y,e.z,e.w))
    texture=ImageTexture.create_from_image(image)

static func tile(p:Vector2) -> Vector2i:
    return Vector2i((p/100).floor())

static func near(p:Vector2,width:=3.8) -> bool:
    var key:=tile(p)
    if not tiles.has(key): return false
    for id in tiles[key]:
        var e:=links[id]
        var q:=Geometry2D.get_closest_point_to_segment(p,Vector2(e.x,e.y),Vector2(e.z,e.w))
        if p.distance_squared_to(q)<=width*width: return true
    return false

static func draw(canvas:Control,origin:Vector2,k:float,ink:Color,width:float) -> void:
    var area:=Rect2(Vector2.ZERO,canvas.size).grow(width)
    for e in links:
        var a:=origin+Vector2(e.x,e.y)*k
        var b:=origin+Vector2(e.z,e.w)*k
        if area.intersects(Rect2(a,b-a).abs(),true):
            canvas.draw_line(a,b,ink,width,true)
