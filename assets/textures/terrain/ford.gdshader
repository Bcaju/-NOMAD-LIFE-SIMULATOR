shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain_map : filter_linear_mipmap, repeat_enable;
uniform vec2 vehicle_xz=vec2(10000.);
uniform float daylight=1.;
varying vec2 river;
void vertex(){
    river=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment(){
    // Two scales of current moving downstream at different speeds.
    vec2 flow=vec2(.018,-.09)*TIME;
    vec2 uv=river*vec2(.07,.14);
    float swell=texture(grain_map,uv+flow).r;
    float chop=texture(grain_map,uv.yx*2.3+flow.yx*1.46+swell*.095).r;
    float bank=abs(river.x+360.-12.*sin(river.y*.015));
    float shallows=smoothstep(2.6,4.1,bank+swell*.4);
    float crest=smoothstep(.66,.84,.55*chop+.45*swell);
    vec3 ripple=normalize(vec3((swell-.5)*.33,1.,(chop-.5)*.42));
    NORMAL=normalize(mat3(VIEW_MATRIX)*ripple);
    float horizon=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
    float shade=smoothstep(.9,2.5,length((river-vehicle_xz)*vec2(.72,1.3)));
    vec3 bed=mix(vec3(.035,.12,.126),vec3(.27,.207,.128),shallows);
    ALBEDO=(bed*(.67+swell*.6)+crest*(.18+.48*shallows))*(.43+.57*shade);
    EMISSION=mix(vec3(.012,.024,.053),vec3(.42,.55,.63),daylight)*horizon*.7*shade;
    ROUGHNESS=.22+.18*shallows;
    SPECULAR=.63;
}
