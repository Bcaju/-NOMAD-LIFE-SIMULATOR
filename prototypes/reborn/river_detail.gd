extends Node3D
# Small deterministic shoreline and riverbed field, independent of the terrain mesh.
const FIELD_WIDTH := 128
const FIELD_HEIGHT := 1024
const FIELD_Z := 230.0
const HALF_WIDTH := 13.0
const MAX_STONES := 220
const CELL := 28.0
const CULL_DISTANCE := 78.0
const StoneMesh = preload("res://stone_mesh.gd")
var origins := PackedVector3Array()
var bounds := PackedFloat32Array() # top height above the local water plane
var radii := PackedFloat32Array()
var batches: Array[MultiMeshInstance3D] = []
var feature_texture: ImageTexture
var field: Image
var wake_count := 0

func populate(world: Node3D, shared_material: ShaderMaterial) -> void:
    field=Image.create(FIELD_WIDTH,FIELD_HEIGHT,false,Image.FORMAT_RG8)
    field.fill(Color(0,0,0,1))
    var rng := RandomNumberGenerator.new()
    rng.seed=19019
    var meshes: Array[ArrayMesh]=[]
    for i in range(3):
        var mesh := StoneMesh.make(1900+i)
        mesh.surface_set_material(0,shared_material)
        meshes.append(mesh)
    var cells: Dictionary={}
    for i in range(MAX_STONES):
        var z := rng.randf_range(-215.0,215.0)
        # Slightly denser sample reach for near-bank exploration, not camera-facing geometry.
        if i<65:
            z=rng.randf_range(24.0,94.0)
        var side := 1.0 if i%2==0 else -1.0
        var edge: float=world.river_shore_x(z,side)
        var x := edge-side*rng.randf_range(0.16,2.65)
        var depth: float=world.water_y(z)+0.012-world.surface_height(x,z)
        if depth<0.035 or depth>1.15 or absf(x-world.river_x(z))>=HALF_WIDTH-0.4:
            continue
        var radius := rng.randf_range(0.24,0.64)
        var height := clampf(depth+ rng.randf_range(-0.19,0.28),0.12,0.84)
        var mesh := meshes[i%meshes.size()]
        var y: float=world.surface_height(x,z)
        # Use the shared angular stone geometry, flattened by rolling abrasion.
        var scale := Vector3(radius*1.22,height/0.73,radius*0.85)
        var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled(scale)
        var tr := Transform3D(basis,Vector3(x,y,z))
        var box: AABB=tr*mesh.get_aabb()
        var above: float=box.end.y-(world.water_y(z)+0.012)
        var key := Vector3i(int(floor(x/CELL)),int(floor(z/CELL)),i%meshes.size())
        if not cells.has(key):
            cells[key]=[]
        cells[key].append(tr)
        origins.append(tr.origin)
        radii.append(radius)
        bounds.append(above)
        if above>0.035:
            wake_count+=1
        stamp(world,x,z,radius,above)
    for key in cells:
        var center := Vector3((float(key.x)+0.5)*CELL,0.0,(float(key.y)+0.5)*CELL)
        var entries: Array=cells[key]
        var mesh := meshes[key.z]
        var multi := MultiMesh.new()
        multi.transform_format=MultiMesh.TRANSFORM_3D
        multi.mesh=mesh
        multi.instance_count=entries.size()
        var aabb := AABB()
        for i in range(entries.size()):
            var tr: Transform3D=entries[i]
            tr.origin-=center
            multi.set_instance_transform(i,tr)
            var box: AABB=tr*mesh.get_aabb()
            aabb=box if i==0 else aabb.merge(box)
        multi.custom_aabb=aabb.grow(0.06)
        var node := MultiMeshInstance3D.new()
        node.name="StreamStones_%d_%d_%d"%[key.x,key.y,key.z]
        node.position=center
        node.multimesh=multi
        node.visibility_range_end=CULL_DISTANCE
        node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(node)
        batches.append(node)
    field.generate_mipmaps()
    feature_texture=ImageTexture.create_from_image(field)
    print("REBORN stream: ",origins.size()," bed stones, ",wake_count," surface obstacles, ",batches.size()," cells")

func stamp(world: Node3D,x: float,z: float,radius: float,above: float) -> void:
    var across: float=x-world.river_x(z)
    var u := (across+HALF_WIDTH)/(2.0*HALF_WIDTH)
    var v := (z+FIELD_Z)/(2.0*FIELD_Z)
    var px := u*FIELD_WIDTH-0.5
    var py := v*FIELD_HEIGHT-0.5
    var width_px := radius*2.4/(2.0*HALF_WIDTH)*FIELD_WIDTH
    var length_px := radius*7.0/(2.0*FIELD_Z)*FIELD_HEIGHT
    for iy in range(maxi(0,int(floor(py-length_px-2))),mini(FIELD_HEIGHT,int(ceil(py+length_px+2)))):
        for ix in range(maxi(0,int(floor(px-width_px-2))),mini(FIELD_WIDTH,int(ceil(px+width_px+2)))):
            var dx := (float(ix)-px)*2.0*HALF_WIDTH/FIELD_WIDTH
            var dz := (float(iy)-py)*2.0*FIELD_Z/FIELD_HEIGHT
            var body := 1.0-smoothstep(0.38,1.20,Vector2(dx/1.14,dz/0.9).length()/radius)
            # Wake trails downstream (-Z). A curved upstream bow and tapered broken tail.
            var r := Vector2(dx,dz).length()/radius
            var bow := (1.0-smoothstep(0.12,0.42,absf(r-1.08)))*smoothstep(-0.12,0.32,dz/radius)
            var tail:= (1.0-smoothstep(0.13,0.43,absf(absf(dx)/radius-(0.82+maxf(-dz/radius,0.0)*0.17))))*(1.0-smoothstep(1.1,5.6,-dz/radius))*smoothstep(0.15,0.75,-dz/radius)
            var wake := maxf(bow*0.88,tail*0.62) if above>0.035 else 0.0
            var old := field.get_pixel(ix,iy)
            field.set_pixel(ix,iy,Color(maxf(old.r,body),maxf(old.g,wake),0,1))
