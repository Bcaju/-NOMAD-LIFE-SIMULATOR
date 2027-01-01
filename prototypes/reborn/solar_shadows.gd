extends RefCounted
# Low-cost projected canopy shadows, not a hardware shadow map.
# One reusable 1024x1024 R8 texture, rebuilt only when solar angle or leaf cover changes.
const SIZE := 1024
const EXTENT := Vector2(680.0,1120.0)
const MAX_REACH := 36.0
const ANGLE_STEP := 0.025
var texture: ImageTexture
var image: Image
var pixels := PackedByteArray()
var last_direction := Vector3.ZERO
var last_leaf_cover := -1.0
var rebuild_count := 0
var build_ms := 0.0
var caster_count := 0

func initialize() -> void:
    pixels.resize(SIZE*SIZE)
    pixels.fill(255)
    image = Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_R8,pixels)
    image.generate_mipmaps()
    texture = ImageTexture.create_from_image(image)

func needs_refresh(direction: Vector3,leaf_cover: float) -> bool:
    return last_direction==Vector3.ZERO or last_direction.distance_to(direction)>ANGLE_STEP or absf(last_leaf_cover-leaf_cover)>0.12

# Intersect the downward light ray with the actual rendered terrain, at bounded precision.
func project(world: Node3D,point: Vector3,sun: Vector3) -> Vector2:
    var ray := -sun
    var max_t := minf(MAX_REACH/maxf(Vector2(ray.x,ray.z).length(),0.01),60.0)
    var lo := 0.0
    var hi := max_t
    for t in range(1,13):
        var distance := max_t*float(t)/12.0
        var v := point+ray*distance
        if v.y<=world.surface_height(v.x,v.z):
            hi=distance
            break
        lo=distance
    for i in range(5):
        var m := (lo+hi)*0.5
        var p := point+ray*m
        if p.y>world.surface_height(p.x,p.z):
            lo=m
        else:
            hi=m
    var hit := point+ray*hi
    return Vector2(hit.x,hit.z)

func stamp(center: Vector2,axis: Vector2,radius: float,length: float,opacity: float) -> void:
    var cross := Vector2(-axis.y,axis.x)
    var span := Vector2(absf(axis.x)*length+absf(cross.x)*radius,absf(axis.y)*length+absf(cross.y)*radius)
    var lower := (center-span+EXTENT*0.5)/EXTENT*float(SIZE)
    var upper := (center+span+EXTENT*0.5)/EXTENT*float(SIZE)
    for y in range(maxi(0,int(floor(lower.y))),mini(SIZE,int(ceil(upper.y))+1)):
        for x in range(maxi(0,int(floor(lower.x))),mini(SIZE,int(ceil(upper.x))+1)):
            var p := (Vector2(x,y)+Vector2(0.5,0.5))/float(SIZE)*EXTENT-EXTENT*0.5-center
            var q := Vector2(p.dot(axis)/length,p.dot(cross)/radius)
            var d := q.length_squared()
            if d>=1.0:
                continue
            var w := (1.0-smoothstep(0.22,1.0,d))*opacity
            var i := y*SIZE+x
            pixels[i]=mini(pixels[i],int(round(255.0*(1.0-w))))

func refresh(world: Node3D,sun: Vector3,leaf_cover: float,force: bool=false) -> bool:
    if sun.y<=0.035:
        return false
    if not force and not needs_refresh(sun,leaf_cover):
        return false
    var start := Time.get_ticks_usec()
    last_direction=sun
    last_leaf_cover=leaf_cover
    pixels.fill(255)
    var axis := Vector2(-sun.x,-sun.z).normalized()
    var stretch := clampf(1.0/maxf(sun.y,0.12),1.0,3.0)
    caster_count=0
    for tr in world.woodland.shadow_trees:
        var scale: Vector3=tr.basis.get_scale()
        # Three overlapping tapered canopy layers retain the tree's silhouette at low sun.
        for layer in [[2.0,1.72,0.72],[4.1,1.25,0.78],[6.1,0.72,0.66]]:
            var h := float(layer[0])*scale.y
            var r := maxf(0.80,float(layer[1])*scale.x)
            var center := project(world,tr.origin+Vector3.UP*h,sun)
            stamp(center,axis,r,r*stretch,float(layer[2])*leaf_cover)
        caster_count+=1
    for tr in world.woodland.shadow_shrubs:
        var scale: Vector3=tr.basis.get_scale()
        var r := maxf(0.65,scale.x*0.70)
        stamp(project(world,tr.origin+Vector3.UP*scale.y*0.48,sun),axis,r,r*minf(stretch,2.0),0.62*leaf_cover)
        caster_count+=1
    for tr in world.woodland.shadow_rocks:
        var scale: Vector3=tr.basis.get_scale()
        var r := maxf(scale.x,scale.z)*0.75
        stamp(project(world,tr.origin+Vector3.UP*scale.y*0.30,sun),axis,r,r*minf(stretch,2.2),0.78)
        caster_count+=1
    image=Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_R8,pixels)
    image.generate_mipmaps()
    texture.update(image)
    rebuild_count+=1
    build_ms=float(Time.get_ticks_usec()-start)/1000.0
    return true
