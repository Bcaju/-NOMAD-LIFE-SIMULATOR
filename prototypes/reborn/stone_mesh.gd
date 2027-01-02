extends RefCounted
# Original angular stones, closed geometry and seeded silhouettes.
static func triangle(s: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
    s.set_color(tint)
    s.add_vertex(a)
    s.set_color(tint.lightened(0.035))
    s.add_vertex(b)
    s.set_color(tint.darkened(0.025))
    s.add_vertex(c)

static func make(seed_value: int,small: bool=false,high_detail: bool=false) -> ArrayMesh:
    var rng := RandomNumberGenerator.new()
    rng.seed=seed_value
    var sides := 5 if small else (10 if high_detail else 8)
    var rows := 2 if small else (4 if high_detail else 3)
    var rings: Array[PackedVector3Array]=[]
    var angles := PackedFloat32Array()
    var widths := PackedFloat32Array()
    for i in range(sides):
        angles.append(TAU*float(i)/sides+rng.randf_range(-0.18,0.18))
        widths.append(rng.randf_range(0.74,1.18))
    for row in range(rows):
        var points := PackedVector3Array()
        var y := -0.40 if row==0 else (0.05 if row==1 else 0.48)
        var radius := 0.68 if row==0 else (1.0 if row==1 else 0.62)
        if high_detail and not small:
            y=[-0.44,-0.08,0.30,0.56][row]
            radius=[0.70,1.0,0.86,0.54][row]
        for i in range(sides):
            var a := angles[i]+0.10*float(row)
            var r := radius*widths[i]*rng.randf_range(0.87,1.09)
            points.append(Vector3(cos(a)*r+rng.randf_range(-0.10,0.10),y+rng.randf_range(-0.09,0.09),sin(a)*r+rng.randf_range(-0.10,0.10)))
        rings.append(points)
    var top := Vector3(rng.randf_range(-0.18,0.18),0.53 if small else 0.73,rng.randf_range(-0.18,0.18))
    var s := SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    s.set_smooth_group(-1)
    for row in range(rows-1):
        for i in range(sides):
            var j := (i+1)%sides
            var tone := rng.randf_range(0.86,1.08)
            var tint := Color(tone,tone,tone)
            triangle(s,rings[row][i],rings[row][j],rings[row+1][i],tint)
            triangle(s,rings[row][j],rings[row+1][j],rings[row+1][i],tint)
    for i in range(sides):
        var j := (i+1)%sides
        var tone := rng.randf_range(0.92,1.07)
        triangle(s,top,rings[rows-1][i],rings[rows-1][j],Color(tone,tone,tone))
        triangle(s,Vector3(0,-0.46,0),rings[0][j],rings[0][i],Color(0.68,0.68,0.68))
    s.generate_normals()
    return s.commit()
