shader_type sky;
uniform sampler2D grain_map : repeat_enable, filter_linear_mipmap;
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 sunlight : source_color;
uniform float daylight;
uniform float overcast;
uniform bool detailed;

void sky(){
    float up=max(EYEDIR.y,0.);
    vec3 air=mix(horizon,zenith,smoothstep(0.,.86,sqrt(up)));
    float sun=0.;
    if(LIGHT0_ENABLED){
        sun=max(0.,dot(EYEDIR,LIGHT0_DIRECTION));
        air+=sunlight*daylight*(.28*pow(sun,18.)+1.6*smoothstep(.99981,.99994,sun));
    }
    if(detailed && up>.01){
        // Project onto a horizontal cloud layer; the terrain uses the same wind.
        vec2 uv=EYEDIR.xz*(.047/max(.045,up))+TIME*vec2(.00072,.00024);
        float vapor=texture(grain_map,uv).r*.72+texture(grain_map,uv*2.7).r*.28;
        float mask=smoothstep(.43,.68,vapor+.13*overcast)*smoothstep(.01,.14,up);
        vec3 shade=mix(vec3(.48,.58,.69),vec3(.24,.31,.40),overcast);
        vec3 cloud=mix(shade,sunlight,smoothstep(.44,.72,vapor)+.09*pow(sun,8.));
        air=mix(air,cloud*(.07+.93*daylight),mask);
    }
    COLOR=air;
}
