shader_type spatial;
render_mode diffuse_lambert;

varying vec3 world_pos;
uniform sampler2D soum_links : filter_nearest, repeat_disable;
uniform int link_stride;
uniform sampler2D grain_map : filter_linear_mipmap, repeat_enable;
uniform float sky_light=0.;
uniform float cloud_cover=0.;
uniform bool autumn_trip = false;
uniform float rain = 0.0;
uniform sampler2D waterways : filter_nearest, repeat_disable;
uniform vec2 ice_hole = vec2(30000.0);
uniform float ice = 0.0;
uniform float snow = 0.0;

varying float steepness;

void vertex() {
    steepness = 1.0 - abs(normalize(MODEL_NORMAL_MATRIX * NORMAL).y);
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Surface repairs and fractured seams in metres along and across the lane.
vec3 pavement(vec2 p,float grain,float fade){
    float seed=floor(p.y/27.);
    float offset=sin(seed*47.1);
    float along=mod(p.y,27.)-13.5;
    vec2 repair_box=abs(vec2(p.x-1.5*offset,along))-vec2(.63,1.28+.45*offset);
    float repair=1.-smoothstep(-.035,.04,max(repair_box.x,repair_box.y)+grain*.048);
    float seam=abs(mod(p.y+1.3*sin(p.x*2.1+seed)+grain*.39,11.)-5.5);
    float split=1.-smoothstep(.012,.058,seam);
    float wheel=1.-smoothstep(.09,.33,abs(abs(abs(p.x)-1.53)-.78));
    return vec3(.161,.17,.18)+grain*.025-fade*(.052*repair+.088*split+.014*wheel);
}

void fragment() {
    float center =
        sin(world_pos.z * 0.005) * 40.0
        + sin(world_pos.z * 0.012) * 12.0;

    float distance = abs(world_pos.x - center);
    if (world_pos.z >= -120.0 && world_pos.z <= 230.0) {
        float branch = center + 65.0 * sin((world_pos.z + 120.0) * 0.009);
        distance = min(distance, abs(world_pos.x - branch));
    }

    vec3 grass = vec3(0.34, 0.44, 0.19);
    vec3 dry_grass = vec3(0.49, 0.47, 0.26);
    vec3 dirt = vec3(0.48, 0.36, 0.23);
    vec3 track = vec3(0.36, 0.27, 0.17);

    float variation =
        sin(world_pos.x * 0.08)
        * cos(world_pos.z * 0.07);

    vec3 ground = mix(
        grass, dry_grass,
        variation * 0.5 + 0.5
    );

    ground *= 0.94 + 0.06*sin(world_pos.x*0.13+sin(world_pos.z*0.06)*3.0)*cos(world_pos.z*0.21);
    float field = sin(world_pos.x * 0.025) * cos(world_pos.z * 0.025);
    if (field > 0.75) {
        ground = vec3(0.42, 0.41, 0.38);
    } else if (field < -0.75) {
        ground = vec3(0.66, 0.54, 0.34);
    } else if (sin(world_pos.x * 0.017 + world_pos.z * 0.023) > 0.93) {
        ground = vec3(0.28, 0.20, 0.14);
    }

    float road = 1.0 - smoothstep(
        2.8, 3.2, distance
    );

    float wheel_track = 1.0 - smoothstep(
        0.35, 0.65, abs(distance - 1.05)
    );

    float middle_grass = 1.0 - smoothstep(
        0.2, 0.65, distance
    );

    vec3 road_color = mix(dirt, track, wheel_track);
    road_color = mix(
        road_color, ground, middle_grass * 0.8
    );

    ground = mix(ground, vec3(0.69,0.49,0.24), smoothstep(1600.0,3000.0,world_pos.z));
    ground = mix(ground, vec3(0.13,0.31,0.16), smoothstep(1600.0,3000.0,-world_pos.z));
    if (abs(world_pos.x - center) < 3.1 && world_pos.z < -100.0) {
        road_color = vec3(0.16,0.17,0.18);
        if (distance < 0.09 && mod(world_pos.z,8.0) < 4.0) road_color = vec3(0.93,0.84,0.38);
    }
    float patchiness=texture(grain_map,world_pos.xz*.0031).r;
    float detail=texture(grain_map,world_pos.xz*.16).r*2.-1.;
    ground*=.74+.52*patchiness;
    ground=mix(ground,ground*vec3(1.22,1.07,.73),smoothstep(.53,.8,patchiness));
    // Expose rock on steeper faces, leaving road and river masks intact.
    vec2 strata_uv = vec2(dot(world_pos.xz,vec2(.024,.017)),world_pos.y*.13);
    float strata = texture(grain_map,strata_uv+patchiness*.16).r;
    float exposure = smoothstep(.029,.145,steepness+.046*(patchiness-.5)+.025*(strata-.5));
    vec3 stone = mix(vec3(.21,.204,.195),vec3(.49,.435,.36),strata);
    if(autumn_trip){
        // Feather the categorical surface boundaries with the existing grain tile.
        float moisture=texture(grain_map,world_pos.xz*.018).r;
        float straw=smoothstep(.3,.77,.49*patchiness+.37*moisture+.14*strata);
        ground=mix(vec3(.196,.346,.085),vec3(.525,.462,.166),straw);
        float bank=abs(world_pos.x+360.-12.*sin(world_pos.z*.015));
        ground=mix(ground,vec3(.149,.313,.086),.62*(1.-smoothstep(7.,42.,bank)));
        ground=mix(ground,vec3(.41,.345,.205),.56*smoothstep(.58,.96,-field+.11*detail));
        ground=mix(ground,stone,.48*smoothstep(.62,1.,field+.16*detail));
        float wetland=sin(world_pos.x*.017+world_pos.z*.023);
        ground=mix(ground,vec3(.20,.158,.082),.45*smoothstep(.78,1.1,wetland+.19*moisture-.09));
        ground*=.88+.36*moisture+.13*detail;
        exposure=smoothstep(.056,.215,steepness+.085*(strata-.5));
    }
    ground = mix(ground,stone*(.94+.12*detail),exposure);
    float fade = 1.0 - smoothstep(35.0, 100.0, length(VERTEX));
    ALBEDO = mix(ground, road_color, road) * (1.0 + detail * 0.31 * fade);
    if (world_pos.x>=-26.0 && world_pos.x<=1.0 && abs(world_pos.z+76.0)<3.0){
        ALBEDO=vec3(0.18,0.19,0.21);
        if(abs(world_pos.z+76.0)<0.09 && mod(world_pos.x,4.0)<2.0) ALBEDO=vec3(0.99,0.83,0.44);
    }
    vec2 yard = world_pos.xz - vec2(20.0,-80.0);
    if (abs(yard.x)<19.0 && yard.y> -34.0 && yard.y<22.0) {
        ALBEDO = vec3(0.20,0.22,0.235) + vec3(detail*0.02);
        if (yard.x>7.0 && yard.x<16.0 && abs(yard.y)<12.1 && mod(yard.y+12.1,4.0)<0.13)
            ALBEDO = vec3(0.93,0.90,0.73);
        if (abs(yard.x+2.0)<0.10 && mod(yard.y,4.0)<2.0) ALBEDO = vec3(0.94,0.64,0.18);
    }
    vec2 coord=world_pos.xz;
    if(coord.y< -100. && abs(coord.x-center)<=3.1){
        float lateral=coord.x-center;
        ALBEDO=pavement(vec2(lateral,coord.y),detail,fade);
        if(abs(lateral)<.082 && mod(coord.y,8.)<4.) ALBEDO=vec3(.97,.77,.26);
        if(abs(abs(lateral)-2.86)<.073) ALBEDO=vec3(.85);
        road=1.;
    }
    vec2 abs_pos=abs(coord);
    float layer=0.;
    if(abs_pos.x>=130. && (abs_pos.x>=560. || abs_pos.y>=500.) && abs_pos.x<8192. && abs_pos.y<4096.){
        layer=texture(waterways,coord/vec2(16384.,8192.)+.5).r;
    }
    if(layer>.25 && layer<.75){
        ALBEDO=vec3(.19,.18,.17)+detail*.035;
        road=1.;
    }
    // Use the same world-space segments as the tyre contact test.
    ivec2 tile=ivec2(floor(coord/100.0))+ivec2(80,40);
    if(tile.x>=0 && tile.y>=0 && tile.x<160 && tile.y<80 && link_stride>0){
        tile.x*=link_stride;
        int count=int(texelFetch(soum_links,tile,0).r);
        float nearest=6.0;
        float along=0.0;
        float signed_gap=0.;
        for(int i=1;i<=count;i++){
            vec4 segment=texelFetch(soum_links,tile+ivec2(i,0),0);
            vec2 line=segment.zw-segment.xy;
            float t=clamp(dot(coord-segment.xy,line)/max(dot(line,line),0.001),0.,1.);
            float gap=length(coord-segment.xy-line*t);
            if(gap<nearest){nearest=gap; along=length(line)*t; signed_gap=gap*sign(dot(coord-segment.xy,vec2(-line.y,line.x)));}
        }
        if(nearest<=3.8){
            road=1.0;
            layer=0.0;
            ALBEDO=pavement(vec2(signed_gap,along),detail,fade);
            if(abs(nearest-3.42)<.095) ALBEDO=vec3(.91);
            if(nearest<.1 && mod(along,9.)<4.) ALBEDO=vec3(.99,.76,.18);
        }
    }
    if(abs(coord.x+360.)>=14. && abs(coord.x+360.)<=93. && abs(coord.y)<3.15){
        road=1.;
        layer=0.;
        ALBEDO=pavement(vec2(coord.y,coord.x),detail,fade);
        if((abs(coord.y)<.07 && mod(coord.x,8.)<4.) || abs(abs(coord.y)-3.)<.08) ALBEDO=vec3(.86);
        if(abs(abs(coord.x+360.)-14.2)<.065) ALBEDO=vec3(.05);
    }
    if(coord.x>=27. && coord.x<93. && coord.y>=-126.5 && coord.y< -54.){
        bool north=coord.y< -119.5;
        bool link=coord.x>=35. && coord.x<68. && coord.y>=-79.5 && coord.y< -72.5;
        bool west=coord.x>=38.5 && coord.x<45.5 && coord.y< -72.5;
        bool east=coord.x>=64.5 && coord.x<71.5 && coord.y>=-123.;
        if(north || link || west || east){
            road=1.;
            layer=0.;
            vec2 lane=(north || link)?vec2(coord.y+(north?123.:76.),coord.x):vec2(coord.x-(west?42.:68.),coord.y);
            ALBEDO=pavement(lane,detail,fade);
            if(abs(lane.x)<.075 && mod(lane.y,6.)<2.8) ALBEDO=vec3(.89);
            if(north && abs(coord.x-49.)<1.75 && abs(lane.x)<2.94 && mod(lane.x,1.)<.55) ALBEDO=vec3(.93);
        }
    }
    float puddle=0.;
    if(autumn_trip && coord.x < -26. && coord.x > -510.) {
        float center=90.+max(0.,-coord.x-348.)*.18-max(0.,coord.x+336.)*.45;
        if(coord.x > -240.){
            float t=clamp((-coord.x-26.)/214.,0.,1.);
            center=-76.+122.8*smoothstep(0.,1.,t)+96.3*t*t*(t-1.)+5.*sin(TAU*t)*sin(PI*t);
        }
        float offset=abs(coord.y-center);
        float blend=(1.-smoothstep(46.,78.,offset))*smoothstep(-510.,-464.,coord.x)*(1.-road);

        float drift=texture(grain_map,coord*.029).r-.5;
        float rut=abs(offset-.81+.08*sin(.57*coord.x));
        float worn=1.-smoothstep(.08,.44,rut);
        float lip=smoothstep(.17,.29,rut)*(1.-smoothstep(.29,.44,rut))*blend*fade*(1.-snow);
        float slope=sign((offset-.81)*(coord.y-center))*lip;
        NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(0.,0.,-.46*slope));
        vec3 soil=mix(vec3(.49,.371,.214),vec3(.305,.204,.115),worn);
        float trail=1.-smoothstep(1.17,1.9,offset+drift*.46+detail*.14);
        ALBEDO=mix(ALBEDO,soil*(1.+.32*detail+drift*.48+.19*lip-.24*worn),blend*trail*(.36+.64*worn));
        float basin=sin(coord.x*.39+sign(coord.y-center)*.9)+.28*sin(coord.x*.81);
        puddle=blend*worn*rain*(1.-snow)*smoothstep(.16,.62,basin);
        float rim=smoothstep(.12,.28,puddle)*(1.-smoothstep(.28,.54,puddle));
        ALBEDO*=1.-.29*rim;
        NORMAL=normalize(mix(NORMAL,mat3(VIEW_MATRIX)*vec3(0.,1.,0.),puddle*.88));
        ALBEDO=mix(ALBEDO,vec3(.164,.139,.105),puddle);
    }
    ALBEDO = mix(ALBEDO, vec3(0.85,0.9,0.95),snow*(0.83-road*0.45));
    EMISSION=vec3(.14,.21,.29)*sky_light*puddle;
    float wet = max(puddle,rain * (1.0 - snow) * road);
    ALBEDO *= 1.0 - 0.26 * wet;
    ROUGHNESS = 1.0 - 0.71 * wet;
    float glaze=ice*road*clamp(.8+detail*.2,0.,1.);
    ALBEDO=mix(ALBEDO,vec3(.31,.44,.55),glaze*.6);
    ROUGHNESS=mix(ROUGHNESS,.11,glaze);
    SPECULAR = max(0.52 * wet,glaze*.88);
    if(layer>.75){
        float ripple=sin(coord.x*3.+sin(coord.y*2.+TIME)+TIME*1.8);
        vec2 offset=coord-ice_hole;
        float radius=length(offset);
        float coverage=smoothstep(3.8,4.2,radius)*smoothstep(.25,.55,ice);
        ALBEDO=mix(vec3(.035,.21,.29)+ripple*.018,vec3(.57,.73,.8),coverage);
        if(radius<6. && radius>3.8){
            float cracks=abs(sin(atan(offset.y,offset.x)*7.+.3*sin(radius*6.)));
            ALBEDO+=vec3(.32)*(1.-smoothstep(.01,.12,cracks))*(1.-smoothstep(4.,6.,radius));
        }
        ROUGHNESS=.13;
        SPECULAR=.83;
    }
    if(autumn_trip && sky_light>0.){
        vec2 uv=coord*.000214+TIME*vec2(.00072,.00024);
        float cloud=texture(grain_map,uv).r*.72+texture(grain_map,uv*2.7).r*.28;
        ALBEDO*=1.-sky_light*.19*smoothstep(.43,.68,cloud+.13*cloud_cover);
        float haze=smoothstep(65.,260.,length(VERTEX))*sky_light;
        ALBEDO=mix(ALBEDO,vec3(.32,.48,.64),.52*haze);
    }
}
