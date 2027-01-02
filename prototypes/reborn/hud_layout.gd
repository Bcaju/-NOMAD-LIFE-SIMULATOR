extends RefCounted
# Each element keeps an offset relative to its responsive default anchor.
const MIN_SCALE:=0.75
const MAX_SCALE:=1.50
var items: Dictionary={}

func element_scale(key: String) -> float:
    return float(items.get(key,Vector3(0,0,1)).z)

func element_rect(key: String,base: Rect2,view: Vector2) -> Rect2:
    var data: Vector3=items.get(key,Vector3(0,0,1))
    var dimensions:=base.size*data.z
    var half:=dimensions*0.5
    var center:=base.get_center()+Vector2(data.x,data.y)*view
    center=center.clamp(half+Vector2.ONE*8,view-half-Vector2.ONE*8)
    return Rect2(center-half,dimensions)

func candidate(key: String,base: Rect2,view: Vector2,center: Vector2,scale: float) -> Vector3:
    scale=clampf(scale,MIN_SCALE,MAX_SCALE)
    var half:=base.size*scale*0.5
    center=center.clamp(half+Vector2.ONE*8,view-half-Vector2.ONE*8)
    var delta: Vector2=(center-base.get_center())/view
    return Vector3(delta.x,delta.y,scale)

func restore(raw: Variant,keys: Array[String]) -> void:
    items.clear()
    if not raw is Dictionary: return
    for key in keys:
        var value: Variant=raw.get(key)
        if value is Vector3 and value.is_finite():
            items[key]=Vector3(clampf(value.x,-1.0,1.0),clampf(value.y,-1.0,1.0),clampf(value.z,MIN_SCALE,MAX_SCALE))
