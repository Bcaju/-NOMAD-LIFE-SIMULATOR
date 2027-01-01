shader_type spatial;
render_mode cull_disabled;
varying vec3 river_pos;
void vertex() {
    river_pos = VERTEX;
}
void fragment() {
    float r = sin(river_pos.x*2.8+river_pos.z*0.9+TIME*1.2);
    float s = sin(river_pos.x*0.5-river_pos.z*2.3+TIME*0.8);
    ALBEDO = mix(vec3(0.10,0.23,0.22),vec3(0.25,0.40,0.38),0.5+0.23*r+0.15*s);
    ROUGHNESS=0.22;
    SPECULAR=0.7;
    NORMAL_MAP=vec3(0.5+r*0.035,0.5+s*0.035,1.0);
}
