shader_type spatial;
uniform sampler2D rock_photo : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_photo=false;
varying vec3 local_pos;
varying vec3 local_normal;
void vertex() {
    local_pos=VERTEX;
    local_normal=NORMAL;
    float uneven=1.0+0.09*sin(VERTEX.x*9.0+VERTEX.y*6.0)*cos(VERTEX.z*11.0);
    VERTEX*=uneven;
}
void fragment() {
    vec3 n=pow(abs(normalize(local_normal)),vec3(4.0));
    n/=max(n.x+n.y+n.z,0.001);
    vec3 base=vec3(0.43,0.40,0.35);
    if (has_photo) {
        vec3 a=texture(rock_photo,local_pos.yz*0.82).rgb;
        vec3 b=texture(rock_photo,local_pos.xz*0.82).rgb;
        vec3 c=texture(rock_photo,local_pos.xy*0.82).rgb;
        base=mix(base,a*n.x+b*n.y+c*n.z,0.85);
    }
    ALBEDO=base*(0.70+0.3*smoothstep(-0.45,0.2,local_pos.y));
    ROUGHNESS=0.96;
}
