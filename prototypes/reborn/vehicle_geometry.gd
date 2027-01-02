extends RefCounted
# Original reusable rounded-cuboid mesh. Analytic normals, bounded bevels and
# face UVs; no imported proprietary vehicle geometry.
static func sample_point(p: Vector3,half: Vector3,radius: float) -> Array:
    var inner:=half-Vector3.ONE*radius
    var q:=Vector3(clampf(p.x,-inner.x,inner.x),clampf(p.y,-inner.y,inner.y),clampf(p.z,-inner.z,inner.z))
    var normal: Vector3=(p-q).normalized()
    return [q+normal*radius,normal]

static func samples(extent: float,r: float) -> PackedFloat32Array:
    return PackedFloat32Array([-extent,-extent+r*0.32,-extent+r*0.72,-extent+r,extent-r,extent-r*0.72,extent-r*0.32,extent])

static func put(s: SurfaceTool,v: Array,uv: Vector2) -> void:
    s.set_normal(v[1])
    s.set_uv(uv)
    s.add_vertex(v[0])

static func triangle(s: SurfaceTool,a: Array,b: Array,c: Array,uv_a: Vector2,uv_b: Vector2,uv_c: Vector2,outward: Vector3) -> void:
    put(s,a,uv_a)
    if (c[0]-a[0]).cross(b[0]-a[0]).dot(outward)>0:
        put(s,b,uv_b)
        put(s,c,uv_c)
    else:
        put(s,c,uv_c)
        put(s,b,uv_b)

static func rounded_box(dim: Vector3,bevel: float) -> ArrayMesh:
    var half:=dim*0.5
    var r:=clampf(bevel,0.0001,minf(half.x,minf(half.y,half.z))*0.94)
    var s:=SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    for axis in range(3):
        var a_axis: int=(axis+1)%3
        var b_axis: int=(axis+2)%3
        var aa:=samples(half[a_axis],r)
        var bb:=samples(half[b_axis],r)
        for sign_side in [-1.0,1.0]:
            var out:=Vector3.ZERO
            out[axis]=sign_side
            for i in range(aa.size()-1):
                for j in range(bb.size()-1):
                    var points: Array=[]
                    var uvs: Array[Vector2]=[]
                    for index in [Vector2i(i,j),Vector2i(i+1,j),Vector2i(i+1,j+1),Vector2i(i,j+1)]:
                        var p:=Vector3.ZERO
                        p[axis]=half[axis]*sign_side
                        p[a_axis]=aa[index.x]
                        p[b_axis]=bb[index.y]
                        points.append(sample_point(p,half,r))
                        uvs.append(Vector2((p[a_axis]/half[a_axis]+1.0)*0.5,(p[b_axis]/half[b_axis]+1.0)*0.5))
                    triangle(s,points[0],points[1],points[2],uvs[0],uvs[1],uvs[2],out)
                    triangle(s,points[0],points[2],points[3],uvs[0],uvs[2],uvs[3],out)
    s.index()
    return s.commit()

static func grain_texture() -> ImageTexture:
    var im:=Image.create(128,128,false,Image.FORMAT_RGB8)
    for y in range(128):
        for x in range(128):
            var k: float=float((x*71+y*37+x*y*13)%29)/29.0
            var wave:=sin(TAU*x/8.0)*sin(TAU*y/8.0)*0.17
            var h:=clampf(0.50+wave+(k-0.5)*0.19,0.0,1.0)
            im.set_pixel(x,y,Color(h,h,h))
    im.bump_map_to_normal_map(1.8)
    return ImageTexture.create_from_image(im)
