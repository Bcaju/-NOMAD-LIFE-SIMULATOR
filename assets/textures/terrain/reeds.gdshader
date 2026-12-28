shader_type spatial;
// Alpha stores stiffness. Stones and the base of each reed stay fixed.
void vertex() {
    vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    float gust=sin(p.x*.43+p.z*.29+TIME*1.8);
    VERTEX.x+=(1.-COLOR.a)*(.075*gust+.035*sin(p.z*2.1+TIME*3.4));
}
void fragment(){
    ALBEDO=COLOR.rgb;
    ROUGHNESS=.86;
}
