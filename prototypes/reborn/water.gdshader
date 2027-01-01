shader_type spatial;
render_mode cull_disabled;
varying vec3 river_pos;
void vertex() {
    river_pos=VERTEX;
}
void fragment() {
    float x=river_pos.x,z=river_pos.z;
    float r=sin(x*2.8+z*0.9+TIME*1.2);
    float s=sin(x*0.5-z*2.3+TIME*0.8);
    float q=sin(x*1.13+z*0.17+TIME*0.43);
    float river_x=-43.0+19.0*sin(z*0.009)+7.0*sin(z*0.021);
    float edge=smoothstep(3.5,7.5,abs(x-river_x));
    vec3 base=mix(vec3(0.085,0.20,0.22),vec3(0.30,0.44,0.42),0.36+0.14*r+0.10*s+0.12*q);
    base=mix(base,vec3(0.43,0.48,0.40),edge*0.33);
    // Sky-tinted Fresnel approximation, not ray-traced reflection.
    float fresnel=pow(1.0-clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.0,1.0),4.0);
    vec3 sky_tint=vec3(0.48,0.63,0.73);
    ALBEDO=mix(base,sky_tint,fresnel*0.74);
    ROUGHNESS=0.22+edge*0.15;
    SPECULAR=0.72;
    NORMAL_MAP=vec3(0.5+r*0.045,0.5+s*0.045,1.0);
}
