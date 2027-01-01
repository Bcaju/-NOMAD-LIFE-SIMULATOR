shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_mix;
uniform float rain_amount=0.0;
uniform float wind_strength=0.22;
uniform float snow_fraction=0.0;
varying float variation;
varying float is_snow;
void vertex() {
    vec4 seed=INSTANCE_CUSTOM;
    is_snow=step(seed.a,snow_fraction);
    float fall_speed=mix(0.38+seed.a*0.12,0.045+seed.a*0.035,is_snow);
    vec3 center=vec3(fract(seed.r+TIME*(0.016+wind_strength*0.050))*24.0-12.0,
        fract(seed.g-TIME*fall_speed)*16.0-8.0,
        fract(seed.b+TIME*wind_strength*0.017)*24.0-12.0);
    center.x+=is_snow*sin(TIME*1.8+seed.r*18.0)*0.25;
    VERTEX.y*=mix(1.0,0.17,is_snow);
    VERTEX.xz*=mix(1.0,1.7,is_snow);
    VERTEX.x-=VERTEX.y*wind_strength*0.55;
    VERTEX+=center;
    variation=seed.a;
}
void fragment() {
    float dist=length(VERTEX);
    float fade=smoothstep(0.8,2.4,dist)*(1.0-smoothstep(9.0,16.0,dist));
    ALBEDO=mix(vec3(0.72,0.80,0.85),vec3(0.92,0.96,1.0),is_snow);
    ALPHA=fade*rain_amount*mix(0.19+variation*0.22,0.82,is_snow);
}
