shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain_map : filter_linear_mipmap, repeat_enable;
uniform vec2 vehicle_xz=vec2(10000.);
uniform float daylight=1.;
uniform vec3 tyres[4];
uniform vec2 motion;
uniform bool active_wake=false;
uniform bool detailed=false;
uniform float overcast=0.;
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
    float foam=0.;
    if(active_wake){
        for(int i=0;i<4;i++){
            vec2 delta=river-tyres[i].xy;
            float behind=-dot(delta,motion);
            float across=abs(dot(delta,vec2(-motion.y,motion.x)));
            float trail=abs(across-.26-.36*behind+.14*(chop-.5));
            float edges=(1.-smoothstep(.025,.24,trail))*smoothstep(-.25,.14,behind)*(1.-smoothstep(.4,2.9,behind));
            foam=max(foam,tyres[i].z*max(edges,1.-smoothstep(.17,.54,length(delta))));
        }
    }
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
    if(detailed){
        vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
        vec2 sky_uv=ray.xz*(.047/max(.045,ray.y))+TIME*vec2(.00072,.00024);
        float vapor=texture(grain_map,sky_uv).r*.72+texture(grain_map,sky_uv*2.7).r*.28;
        vec3 sky=mix(vec3(.15,.39,.68),vec3(.92,.92,.88),smoothstep(.43,.68,vapor+.13*overcast));
        EMISSION+=sky*daylight*(.13+.34*horizon)*shade*(1.-.56*overcast);
    }
    ALBEDO=mix(ALBEDO,vec3(.8,.9,.94),foam*(.55+.4*chop));
    ROUGHNESS=.22+.18*shallows+.32*foam;
    SPECULAR=.63;
}
