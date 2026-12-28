extends RefCounted

const Roads=preload("res://scripts/world/soum_roads.gd")
var graph:=AStar2D.new()
var ids:={}
var goal:=Vector2.INF
var origin:=Vector2.INF
var points:=PackedVector2Array()
var distance:=0.0

func node_id(p:Vector2) -> int:
    if not ids.has(p):
        var id:=ids.size()
        ids[p]=id
        graph.add_point(id,p)
    return ids[p]

# Enter the soum network at the closest point on an edge, even halfway
# between villages. Only the approach from the vehicle is off-road.
func update(pos:Vector2,target:Vector2) -> void:
    if goal==target and pos.distance_squared_to(origin)<4 and pos.distance_to(target)>10: return
    if ids.is_empty():
        Roads.build()
        for e in Roads.links:
            graph.connect_points(node_id(Vector2(e.x,e.y)),node_id(Vector2(e.z,e.w)))
    goal=target
    origin=pos
    points.clear()
    distance=0
    if not ids.has(goal): return
    var best:=INF
    var entry:=pos
    var ends:=[]
    for e in Roads.links:
        var a:=Vector2(e.x,e.y)
        var b:=Vector2(e.z,e.w)
        var p:=Geometry2D.get_closest_point_to_segment(pos,a,b)
        var d:=pos.distance_squared_to(p)
        if d<best:
            best=d
            entry=p
            ends=[a,b]
    best=INF
    for endpoint in ends:
        var path:=graph.get_point_path(ids[endpoint],ids[goal])
        if path.is_empty(): continue
        var length:=pos.distance_to(entry)+entry.distance_to(endpoint)
        for i in range(1,path.size()): length+=path[i-1].distance_to(path[i])
        if length<best:
            best=length
            distance=length
            points=PackedVector2Array([pos,entry])
            points.append_array(path)

func draw(canvas:Control,offset:Vector2,k:float) -> void:
    if points.size()<3: return
    var p:=offset+points[1]*k
    var a:=offset+points[0]*k
    if a.distance_to(p)>1:
        canvas.draw_dashed_line(a,p,Color("#73baff"),3,maxf(7,a.distance_to(p)/100))
    var line:=PackedVector2Array([p])
    for i in range(2,points.size()):
        var b:=offset+points[i]*k
        if b.distance_to(line[-1])>0.01: line.append(b)
    if line.size()>1:
        canvas.draw_polyline(line,Color("#eef7ff"),7,true)
        canvas.draw_polyline(line,Color("#1872fa"),4,true)

func summary() -> String:
    if distance<6: return "Хүрлээ"
    var minutes:=ceili(distance/1000.0*60/40)
    var hint:="Чигээрээ"
    if points[0].distance_to(points[1])>6:
        hint="Зам хүртэл %d м"%roundi(points[0].distance_to(points[1]))
    else:
        var ahead:=0.0
        for i in range(1,points.size()-1):
            var u:=points[i]-points[i-1]
            var v:=points[i+1]-points[i]
            ahead+=u.length()
            if u.length()<1 or v.length()<1: continue
            var turn:=u.angle_to(v)
            if absf(turn)>0.35:
                hint="%d м • %s"%[roundi(ahead),"Баруун" if turn>0 else "Зүүн"]
                break
    return "%s  •  %d м  •  ~%d мин (40 км/ц)"%[hint,roundi(distance),minutes]
