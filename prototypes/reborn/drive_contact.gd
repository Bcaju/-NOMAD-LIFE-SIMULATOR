extends MeshInstance3D
# Dynamic, terrain-conforming contact shading for the moving model.
# It does not claim full real-time directional lighting.
const COLS:=10
const ROWS:=16
var geometry:=ImmediateMesh.new()
var ink:=StandardMaterial3D.new()

func _ready() -> void:
    name="VehicleContact"
    mesh=geometry
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    ink.vertex_color_use_as_albedo=true
    ink.cull_mode=BaseMaterial3D.CULL_DISABLED

func update_patch(world: Node3D,car: Node3D) -> void:
    var p:=car.global_position
    var ground: float=world.surface_height(p.x,p.z)
    var alpha:=0.52*(1.0-smoothstep(0.25,1.0,maxf(p.y-ground-float(car.get_meta("origin_ground_offset",0.0)),0.0)))
    geometry.clear_surfaces()
    if alpha<0.01:
        return
    var b:=Basis(Vector3.UP,car.heading)
    var vertices:=PackedVector3Array()
    var colors:=PackedColorArray()
    for iz in range(ROWS+1):
        for ix in range(COLS+1):
            var u:=2.0*float(ix)/COLS-1.0
            var v:=2.0*float(iz)/ROWS-1.0
            var q:=p+b*Vector3(u*1.55,0,v*2.85)
            q.y=world.surface_height(q.x,q.z)+0.045
            vertices.append(q)
            var coverage:=pow(maxf(0.0,1.0-u*u-v*v),1.3)
            colors.append(Color(0.035,0.048,0.045,alpha*coverage))
    geometry.surface_begin(Mesh.PRIMITIVE_TRIANGLES,ink)
    for iz in range(ROWS):
        for ix in range(COLS):
            var a:=iz*(COLS+1)+ix
            var c:=a+COLS+1
            for idx in [a,a+1,c,a+1,c+1,c]:
                geometry.surface_set_color(colors[idx])
                geometry.surface_add_vertex(vertices[idx])
    geometry.surface_end()
