shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
uniform float breeze=1.;
void vertex(){
    vec3 root=MODEL_MATRIX[3].xyz;
    float phase=dot(root.xz,vec2(.083,.028));
    float bend=smoothstep(.4,8.6,VERTEX.y);
    float gust=sin(TIME*1.37+phase)+.32*sin(TIME*3.1+phase*.73);
    vec3 axis=normalize(transpose(mat3(MODEL_MATRIX))*vec3(.95,0.,.32));
    VERTEX+=axis*bend*gust*.16*breeze;
}
void fragment(){
    ALBEDO=COLOR.rgb;
    ROUGHNESS=1.;
}
