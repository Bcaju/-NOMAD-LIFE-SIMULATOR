shader_type spatial;
render_mode cull_back;
#include "res://cloud_lighting.gdshaderinc"
uniform sampler2D solar_shadow : filter_linear_mipmap, repeat_disable;
uniform float solar_shadow_strength=0.0;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_photo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_photo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_photo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_surface_detail=false;
uniform float detail_range=58.0;
uniform bool has_photos = false;
uniform bool paint_tracks = true;
uniform bool settlement_roads = false;
uniform sampler2D contact_shadow : filter_linear_mipmap, repeat_disable;
uniform bool has_contact_shadow = false;
uniform float weather_wetness=0.0;
uniform float season_dryness=0.0;
uniform float snow_cover=0.0;
// Optional Trail Pro headlamp projection. Defaults off for the original world scenes.
uniform bool trail_lamps_enabled = false;
uniform vec3 trail_lamp_a = vec3(0.0);
uniform vec3 trail_lamp_b = vec3(0.0);
uniform vec3 trail_lamp_dir = vec3(0.0,0.0,-1.0);
float trail_beam(vec3 p, vec3 origin, vec3 direction, vec3 n) {
    vec3 offset=p-origin;
    float dist=length(offset);
    vec3 ray=offset/max(dist,0.001);
    float cone=smoothstep(0.89,0.97,dot(ray,direction));
    float incidence=max(0.0,dot(n,-ray));
    float reach=1.0-smoothstep(26.0,44.0,dist);
    return cone*reach*max(0.10,incidence)*7.0/(1.0+dist*dist*0.009);
}

varying vec3 ground;
varying vec3 up_normal;
void vertex() {
    ground = VERTEX;
    up_normal = NORMAL;
}
void fragment() {
    vec3 coarse = texture(grain,ground.xz*0.019).rgb;
    vec3 middle = texture(grain,ground.xz*0.19).rgb;
    vec3 fine = texture(grain,ground.xz*1.3).rgb;
    float broad = clamp(coarse.r*0.75+middle.r*0.25,0.0,1.0);
    float rough = smoothstep(0.18,0.84,fine.r);
    float road_x = 27.0+16.0*sin(ground.z*0.012)+6.0*sin(ground.z*0.027);
    float tangent=16.0*0.012*cos(ground.z*0.012)+6.0*0.027*cos(ground.z*0.027);
    float signed_d=(ground.x-road_x)/sqrt(1.0+tangent*tangent);
    float d=abs(signed_d);
    // Match the physical road profile: independently varying edges and patches.
    float spacing=1.13+0.10*sin(ground.z*0.035);
    float width=2.30+0.22*sin(ground.z*0.037)+0.12*sin(ground.z*0.093);
    float wear=(middle.r-0.5)*0.32+(fine.r-0.5)*0.16;
    float rut=abs(d-spacing);
    float track=1.0-smoothstep(0.27,0.60,rut+wear);
    float rut_core=1.0-smoothstep(0.12,0.39,rut+wear*0.4);
    float verge=1.0-smoothstep(width-0.30,width+0.95,d+(middle.r-0.5)*0.74);
    float crown=1.0-smoothstep(0.19,0.46,d+(fine.r-0.5)*0.09);
    float shoulder=smoothstep(width-0.55,width-0.12,d)*(1.0-smoothstep(width+0.18,width+1.02,d));
    float patch=smoothstep(0.35,0.70,coarse.r*0.55+middle.b*0.45);
    float wash=smoothstep(0.44,0.77,middle.r*0.75+coarse.b*0.25);
    float puddle=0.0;
    vec3 meadow = mix(vec3(0.16,0.25,0.075),vec3(0.36,0.46,0.19),broad);
    float dry = smoothstep(0.48,0.79,coarse.b*0.7+middle.r*0.3);
    meadow=mix(meadow,vec3(0.44,0.44,0.23),dry*0.50);
    float slope = smoothstep(0.15,0.47,1.0-normalize(up_normal).y+(middle.r-0.5)*0.08);
    vec3 rock = mix(vec3(0.28,0.29,0.26),vec3(0.52,0.49,0.40),middle.r);
    vec3 soil = mix(vec3(0.33,0.27,0.19),vec3(0.59,0.52,0.39),rough);
    float gravel=smoothstep(0.73,0.91,fine.b)*smoothstep(0.40,0.70,middle.b);
    soil=mix(soil,vec3(0.61,0.59,0.54),gravel*0.55);
    float river_x = -43.0+19.0*sin(ground.z*0.009)+7.0*sin(ground.z*0.021);
    float bank_distance=abs(ground.x-river_x);
    float elevation_above_water=ground.y-(1.312+ground.z*0.003);
    float bank = (1.0-smoothstep(0.38,1.65,elevation_above_water+(middle.r-0.5)*0.35))*(1.0-smoothstep(11.5,16.0,bank_distance));
    if (has_photos) {
        vec3 g0=texture(grass_photo,ground.xz*0.53).rgb;
        vec3 g1=texture(grass_photo,vec2(ground.z,-ground.x)*0.23+vec2(0.31,0.62)).rgb;
        vec3 g=mix(g0,g1,0.32+0.3*middle.r);
        meadow=mix(meadow,g*vec3(0.91,1.06,0.80)*(0.75+0.5*broad),0.92);
        vec3 dirt=texture(road_photo,ground.xz*1.12).rgb;
        vec3 dirt2=texture(road_photo,vec2(-ground.z,ground.x)*0.31+vec2(0.26,0.73)).rgb;
        dirt=mix(dirt,dirt2,0.18+0.24*middle.r);
        soil=mix(soil,dirt*(0.74+0.42*middle.r),0.90);
        vec3 axis=pow(abs(normalize(up_normal)),vec3(4.0));
        axis/=max(axis.x+axis.y+axis.z,0.001);
        vec3 stone=texture(rock_photo,ground.yz*0.21).rgb*axis.x
                  +texture(rock_photo,ground.xz*0.38).rgb*axis.y
                  +texture(rock_photo,ground.xy*0.21).rgb*axis.z;
        float layers=sin(ground.y*0.24+ground.x*0.067+ground.z*0.075+middle.r*3.2);
        float strata=0.78+0.27*smoothstep(-0.65,0.7,layers)+0.11*sin(ground.y*0.51+ground.z*0.033);
        rock=mix(rock,stone*(0.83+0.35*broad)*strata,0.85);
    }
    // Slope and elevation vary the vegetation rather than repeating one grass tone.
    float altitude=smoothstep(22.0,160.0,ground.y);
    meadow=mix(meadow,meadow*vec3(1.10,0.94,0.82),altitude*0.55);
    // Broad irregular patches interrupt the uniform prairie color.
    float dry_patch=smoothstep(0.45,0.78,coarse.b*0.65+middle.r*0.35);
    meadow=mix(meadow,meadow*vec3(1.18,0.95,0.76),dry_patch*0.42);
    float veins=smoothstep(0.53,0.70,coarse.r*0.60+middle.b*0.40);
    float talus=smoothstep(12.0,50.0,ground.y)*smoothstep(0.08,0.32,1.0-normalize(up_normal).y)*veins;
    float cliff=smoothstep(0.085,0.40,1.0-normalize(up_normal).y+(middle.r-0.5)*0.11)*smoothstep(16.0,75.0,ground.y);
    float ridge_rock=smoothstep(92.0,238.0,ground.y)*smoothstep(0.34,0.65,coarse.r*0.58+middle.b*0.42);
    float exposed=clamp(max(slope*0.94,cliff*0.93)+altitude*smoothstep(0.45,0.78,broad)*0.39+talus*0.48+ridge_rock*0.55,0.0,1.0);
    // Weathered dry patches break up the broad, uniformly green meadow.
    float bare_patch=smoothstep(0.55,0.79,coarse.b*0.62+middle.r*0.38);
    meadow=mix(meadow,soil*vec3(0.80,0.75,0.61),bare_patch*0.40*(1.0-exposed));
    float meadow_luma=dot(meadow,vec3(0.30,0.59,0.11));
    vec3 dry_meadow=mix(meadow*vec3(1.22,0.90,0.67),vec3(meadow_luma)*vec3(1.24,1.02,0.68),0.62);
    meadow=mix(meadow,dry_meadow,season_dryness);
    vec3 base=mix(meadow,rock,exposed);
    float soil_weight=bare_patch*0.40*(1.0-exposed);
    if (paint_tracks) {
        float water_level=1.312+ground.z*0.003;
        float wet=(1.0-smoothstep(0.035,0.52,elevation_above_water+(fine.r-0.5)*0.055))*(1.0-smoothstep(11.5,16.0,bank_distance));
        vec3 bank_soil=soil*mix(vec3(1.15,1.10,0.98),vec3(0.48,0.56,0.52),wet*0.90);
        bank_soil=mix(bank_soil,soil*vec3(0.78,0.94,0.70),smoothstep(0.42,0.73,middle.g)*wet*0.32);
        float bank_mix=max(bank*0.94,wet*0.98);
        base=mix(base,bank_soil,bank_mix);
        soil_weight=mix(soil_weight,1.0,bank_mix);
        // Gravel accumulates on the shoulders and center; compacted tracks are finer and darker.
        vec3 loose=soil*(1.04+0.20*middle.r);
        loose=mix(loose,vec3(0.55,0.51,0.43),gravel*(0.28+0.35*wash));
        vec3 packed=soil*(0.73+0.22*middle.r);
        float exposed_dirt=verge*(0.37+0.24*patch)+track*verge*0.55+shoulder*0.16;
        base=mix(base,loose,clamp(exposed_dirt,0.0,1.0));
        soil_weight=mix(soil_weight,1.0,clamp(exposed_dirt,0.0,1.0));
        float compressed=track*verge*(0.60+0.25*wash);
        base=mix(base,packed,compressed);
        soil_weight=mix(soil_weight,1.0,compressed);
        float crown_grass=crown*verge*(0.32+0.52*(1.0-patch));
        base=mix(base,meadow,crown_grass);
        soil_weight*=1.0-crown_grass;
        // Rainwater staining and small irregular rut pools are purely visual.
        float basin=smoothstep(0.50,0.76,coarse.b*0.50+middle.r*0.50);
        puddle=rut_core*verge*basin*smoothstep(0.48,0.90,weather_wetness)*(1.0-snow_cover);
    }
    if (settlement_roads && paint_tracks) {
        float span=smoothstep(-249.0,-235.0,ground.z)*(1.0-smoothstep(-143.0,-129.0,ground.z));
        float paved=span*(1.0-smoothstep(1.98,2.18,d));
        // Aggregate, wheel polish, faded paint and irregular repaired seams.
        vec3 asphalt=mix(vec3(0.18,0.195,0.205),vec3(0.33,0.34,0.345),fine.r);
        float wear=exp(-pow((d-0.76)/0.20,2.0))+exp(-pow((d-1.40)/0.19,2.0));
        asphalt*=1.0-wear*(0.07+0.07*middle.r);
        float patch=smoothstep(0.66,0.83,coarse.g*0.68+middle.r*0.32);
        asphalt=mix(asphalt,asphalt*0.72,patch*0.62);
        float seam=(1.0-smoothstep(0.025,0.055,abs(fract((ground.z+260.0+middle.r*0.8)/13.0)-0.5)*13.0));
        asphalt=mix(asphalt,vec3(0.14,0.15,0.15),seam*0.52);
        float markings=1.0-smoothstep(0.045,0.095,d);
        markings*=step(0.48,fract((ground.z+250.0)/8.0));
        float edges=(1.0-smoothstep(0.045,0.09,abs(d-1.82)));
        float worn_paint=0.64+0.31*smoothstep(0.24,0.78,fine.g);
        asphalt=mix(asphalt,vec3(0.81,0.79,0.65),max(markings,edges)*worn_paint);
        asphalt=mix(asphalt,soil*0.58,smoothstep(1.89,2.17,d)*(.42+.23*middle.r));
        base=mix(base,asphalt,paved);
        soil_weight=mix(soil_weight,1.0,paved);
        puddle*=1.0-paved;
        float cx=27.0+16.0*sin(-185.0*0.012)+6.0*sin(-185.0*0.027);
        float access=(1.0-smoothstep(1.95,2.60,min(abs(ground.z+185.0),abs(ground.z+175.0))))*smoothstep(cx-1.0,cx+1.0,ground.x)*(1.0-smoothstep(cx+31.0,cx+33.0,ground.x));
        base=mix(base,soil*vec3(0.87,0.86,0.80),access*(1.0-paved));
        soil_weight=mix(soil_weight,1.0,access);
    }
    float micro=0.81+0.28*fine.r+0.12*fine.g;
    float shade=1.0;
    if (has_contact_shadow) {
        vec2 shadow_uv=(ground.xz+vec2(340.0,560.0))/vec2(680.0,1120.0);
        shade=texture(contact_shadow,shadow_uv).r;
    }
    float detail_fade=(paint_tracks && detail_range>0.0)?1.0-smoothstep(detail_range*0.21,detail_range,length(VERTEX)):0.0;
    float surface_rough=0.94;
    float rain_soak=weather_wetness*mix(0.50,1.0,paint_tracks?verge:0.0);
    float snow_hold=clamp(normalize(up_normal).y,0.0,1.0);
    float snow_distribution=clamp(0.58+coarse.r*0.48+middle.r*0.14,0.0,1.0);
    float mountain_snow=smoothstep(255.0,435.0,ground.y)*smoothstep(0.56,0.88,normalize(up_normal).y)*(0.26+0.74*snow_cover)*snow_distribution;
    float snow_mask=max(snow_cover*snow_hold*snow_distribution,mountain_snow);
    if (paint_tracks) {
        snow_mask*=1.0-track*verge*0.70;
    }
    if (has_surface_detail && detail_fade>0.008) {
        // Packed map: RG = tangent normal XY (linear); B = roughness.
        vec3 g=texture(grass_detail,ground.xz*0.53).rgb;
        vec3 r=texture(road_detail,ground.xz*1.12).rgb;
        vec2 gm=g.rg*2.0-1.0,rm=r.rg*2.0-1.0;
        vec3 delta=mix(vec3(gm.x,0.0,-gm.y)*0.66,vec3(rm.x,0.0,-rm.y)*mix(0.96,0.57,track*verge),soil_weight);
        surface_rough=mix(g.b,r.b,soil_weight);
        if (exposed>0.025) {
            vec3 axis=pow(abs(normalize(up_normal)),vec3(4.0));
            axis/=max(axis.x+axis.y+axis.z,0.001);
            vec3 a=texture(rock_detail,ground.yz*0.21).rgb;
            vec3 b=texture(rock_detail,ground.xz*0.38).rgb;
            vec3 c=texture(rock_detail,ground.xy*0.21).rgb;
            vec2 ax=a.rg*2.0-1.0,by=b.rg*2.0-1.0,cz=c.rg*2.0-1.0;
            vec3 rock_delta=vec3(0.0,ax.x,-ax.y)*axis.x+vec3(by.x,0.0,-by.y)*axis.y+vec3(cz.x,-cz.y,0.0)*axis.z;
            float exposed_weight=exposed*(1.0-soil_weight);
            delta=mix(delta,rock_delta*0.88,exposed_weight);
            surface_rough=mix(surface_rough,dot(vec3(a.b,b.b,c.b),axis),exposed_weight);
        }
        vec3 n=normalize(up_normal);
        delta-=n*dot(delta,n);
        float strength=detail_fade*(1.0-0.72*snow_mask)*(1.0-0.82*puddle);
        NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(delta*strength,0.0)).xyz);
        surface_rough=mix(0.94,clamp(surface_rough,0.35,1.0),detail_fade*0.72);
    } else if (detail_fade>0.008) {
        float hx=texture(grain,ground.xz*1.3+vec2(0.002,0.0)).r-fine.r;
        float hz=texture(grain,ground.xz*1.3+vec2(0.0,0.002)).r-fine.r;
        NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(vec3(-hx,0.0,-hz)*detail_fade*0.22,0.0)).xyz);
    }
    vec3 snowy=mix(vec3(0.70,0.76,0.81),vec3(0.94,0.96,0.97),fine.r);
    vec3 soaked=base*micro*mix(vec3(1.0),vec3(0.55,0.62,0.65),rain_soak*0.82);
    soaked=mix(soaked,vec3(0.105,0.12,0.115)*(0.92+0.16*middle.r),puddle*0.74);
    float canopy=0.0;
    if (paint_tracks && solar_shadow_strength>0.001) {
        vec2 shadow_uv=(ground.xz+vec2(340.0,560.0))/vec2(680.0,1120.0);
        canopy=(1.0-texture(solar_shadow,shadow_uv).r)*solar_shadow_strength;
    }
    float cloud=cloud_shadow(ground);
    // Indirect sky fill remains cool in projected shadows, rather than pure black.
    vec3 light_filter=mix(vec3(1.0),vec3(0.51,0.65,0.78),clamp(canopy+cloud*0.8,0.0,0.92));
    ALBEDO=mix(soaked,snowy,snow_mask)*shade*light_filter;
    if (trail_lamps_enabled && paint_tracks) {
        vec3 n=normalize(up_normal);
        float beam=trail_beam(ground,trail_lamp_a,trail_lamp_dir,n)+trail_beam(ground,trail_lamp_b,trail_lamp_dir,n);
        EMISSION=ALBEDO*vec3(1.00,0.89,0.68)*clamp(beam,0.0,2.4);
    }
    float shore_wet=0.0;
    if (paint_tracks) {
        shore_wet=(1.0-smoothstep(0.035,0.52,elevation_above_water))*(1.0-smoothstep(11.5,16.0,bank_distance));
    }
    ROUGHNESS=mix(mix(mix(mix(surface_rough,0.40,shore_wet),0.43,rain_soak),0.16,puddle),0.87,snow_mask);
    SPECULAR=mix(mix(0.40,0.58,rain_soak),0.72,puddle);
}

