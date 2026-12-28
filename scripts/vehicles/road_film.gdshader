shader_type spatial;
render_mode blend_mix, depth_draw_never;
uniform float snow;
uniform float dirt;
varying vec3 p;
varying float up;
void vertex(){
    p=VERTEX;
    up=NORMAL.y;
    VERTEX+=NORMAL*.001;
}
void fragment(){
    vec3 cell=floor(p*64.);
    float grain=fract(sin(dot(cell,vec3(21.1,7.4,17.2)))*2451.);
    float spray=1.-smoothstep(.43,.96,length(vec2(abs(p.z)-1.35,p.y+.16)));
    float mud=dirt*clamp(.61+spray*.49-p.y+grain*.26,0.,1.)*smoothstep(.28,.86,grain);
    float frost=snow*smoothstep(.42,.93,up)*(.8+.2*grain);
    ALBEDO=mix(vec3(.21,.11,.05),vec3(.86,.91,.98),frost);
    ALPHA=max(mud,frost);
    ROUGHNESS=.88;
}
