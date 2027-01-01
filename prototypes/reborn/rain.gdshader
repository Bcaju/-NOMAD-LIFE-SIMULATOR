shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_mix;
uniform float rain_amount=0.0;
uniform float wind_strength=0.22;
varying float variation;
void vertex() {
    vec4 seed=INSTANCE_CUSTOM;
    vec3 center=vec3(fract(seed.r+TIME*(0.016+wind_strength*0.050))*24.0-12.0,
        fract(seed.g-TIME*(0.38+seed.a*0.12))*16.0-8.0,
        fract(seed.b+TIME*wind_strength*0.017)*24.0-12.0);
    VERTEX.x-=VERTEX.y*wind_strength*0.55;
    VERTEX+=center;
    variation=seed.a;
}
void fragment() {
    float dist=length(VERTEX);
    float fade=smoothstep(0.8,2.4,dist)*(1.0-smoothstep(9.0,16.0,dist));
    ALBEDO=vec3(0.72,0.80,0.85);
    ALPHA=fade*rain_amount*(0.19+variation*0.22);
}
