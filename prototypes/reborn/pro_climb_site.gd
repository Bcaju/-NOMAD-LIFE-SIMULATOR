extends RefCounted

static func clear_at(world: Node3D,p: Vector3,radius: float) -> bool:
    for other: Vector3 in world.woodland.tree_origins:
        if Vector2(p.x-other.x,p.z-other.z).length()<radius:
            return false
    for other: Vector3 in world.woodland.outcrop_origins:
        if Vector2(p.x-other.x,p.z-other.z).length()<radius+4.0:
            return false
    return true

# A sustained moderate foothill incline; reject abrupt cliff-like steps before testing.
static func find_site(world: Node3D) -> Dictionary:
    for z in range(-360,350,10):
        for x in range(75,245,8):
            var p:=Vector3(x,world.surface_height(x,z),z)
            var n: Vector3=world.surface_normal(x,z,2.0)
            if n.y<0.91 or n.y>0.965 or not clear_at(world,p,8.0):
                continue
            var up:=Vector3(-n.x,0,-n.z).normalized()
            var end:=p+up*18.0
            if world.surface_height(end.x,end.z)-p.y<3.1:
                continue
            var valid:=true
            for d in range(2,21,2):
                var q:=p+up*float(d)
                var normal: Vector3=world.surface_normal(q.x,q.z,1.7)
                if normal.y<0.89 or not clear_at(world,q,6.0):
                    valid=false
                    break
            if valid:
                return {"position":p,"up":up}
    return {}
