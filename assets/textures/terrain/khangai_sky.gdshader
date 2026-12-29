shader_type sky;
uniform sampler2D grain_map : repeat_enable, filter_linear_mipmap;
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 sunlight : source_color;
uniform float daylight;
uniform float overcast;
uniform bool detailed;
uniform float lightning=0.;
uniform float wind_time=0.;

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
        vec2 uv=EYEDIR.xz*(.047/max(.045,up))+wind_time*vec2(.00072,.00024);
        float vapor=texture(grain_map,uv).r*.72+texture(grain_map,uv*2.7).r*.28;
        float mask=smoothstep(.43,.68,vapor+.13*overcast)*smoothstep(.01,.14,up);
        vec3 shade=mix(vec3(.48,.58,.69),vec3(.24,.31,.40),overcast);
        vec3 cloud=mix(shade,sunlight,smoothstep(.44,.72,vapor)+.09*pow(sun,8.));
        air=mix(air,cloud*(.07+.93*daylight),mask);
    }
    // Continuous directional sampling avoids a seam at the panorama wrap.
    if(detailed && up<.16 && EYEDIR.y>-.06){
        vec2 dir=EYEDIR.xz;
        float ridge=.034+.052*texture(grain_map,dir*.81).r+.021*texture(grain_map,dir*3.7).r;
        float near_ridge=.013+.058*texture(grain_map,dir*1.3+.37).r;
        vec3 stone=mix(vec3(.022,.035,.066),vec3(.23,.34,.43),daylight);
        air=mix(air,mix(stone,horizon,.64+.15*overcast),1.-smoothstep(ridge-.002,ridge+.002,up));
        air=mix(air,mix(stone,horizon,.32+.24*overcast),1.-smoothstep(near_ridge-.002,near_ridge+.002,up));
    }
    if(lightning>0. && up>.06){
        float d=dot(EYEDIR.xz,vec2(.28,-.96));
        float crack=dot(EYEDIR.xz,vec2(.96,.28))+.027*sin(up*43.)+.009*sin(up*143.);
        float bolt=(1.-smoothstep(.001,.004,abs(crack)))*smoothstep(.07,.15,up)*(1.-smoothstep(.32,.46,up));
        air+=vec3(.61,.76,1.)*lightning*(.18*pow(max(0.,d),8.)+bolt*smoothstep(.6,.76,d));
    }
    COLOR=air;
}
