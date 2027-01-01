shader_type spatial;
render_mode cull_back;
#include "res://cloud_lighting.gdshaderinc"
uniform sampler2D solar_shadow : filter_linear_mipmap, repeat_disable;
uniform float solar_shadow_strength=0.0;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_photo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_photo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_photo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_photos = false;
uniform bool paint_tracks = true;
uniform sampler2D contact_shadow : filter_linear_mipmap, repeat_disable;
uniform bool has_contact_shadow = false;
uniform float weather_wetness=0.0;
uniform float season_dryness=0.0;
uniform float snow_cover=0.0;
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
    float bank = 1.0-smoothstep(6.0,13.0,abs(ground.x-river_x)+(middle.r-0.5)*2.0);
    if (has_photos) {
        vec3 g0=texture(grass_photo,ground.xz*0.53).rgb;
        vec3 g1=texture(grass_photo,vec2(ground.z,-ground.x)*0.23+vec2(0.31,0.62)).rgb;
        vec3 g=mix(g0,g1,0.32+0.3*middle.r);
        meadow=mix(meadow,g*vec3(0.83,1.10,0.71)*(0.80+0.4*broad),0.88);
        vec3 dirt=texture(road_photo,ground.xz*1.12).rgb;
        vec3 dirt2=texture(road_photo,vec2(-ground.z,ground.x)*0.31+vec2(0.26,0.73)).rgb;
        dirt=mix(dirt,dirt2,0.18+0.24*middle.r);
        soil=mix(soil,dirt*(0.74+0.42*middle.r),0.90);
        vec3 axis=pow(abs(normalize(up_normal)),vec3(4.0));
        axis/=max(axis.x+axis.y+axis.z,0.001);
        vec3 stone=texture(rock_photo,ground.yz*0.21).rgb*axis.x
                  +texture(rock_photo,ground.xz*0.38).rgb*axis.y
                  +texture(rock_photo,ground.xy*0.21).rgb*axis.z;
        float strata=0.90+0.10*sin(ground.y*0.43+ground.x*0.06+ground.z*0.08+middle.r*2.0);
        rock=mix(rock,stone*(0.83+0.35*broad)*strata,0.85);
    }
    // Slope and elevation vary the vegetation rather than repeating one grass tone.
    float altitude=smoothstep(22.0,160.0,ground.y);
    meadow=mix(meadow,meadow*vec3(1.10,0.94,0.82),altitude*0.55);
    // Broad irregular patches interrupt the uniform prairie color.
    float dry_patch=smoothstep(0.45,0.78,coarse.b*0.65+middle.r*0.35);
    meadow=mix(meadow,meadow*vec3(1.18,0.95,0.76),dry_patch*0.42);
    float exposed=clamp(slope*0.92+altitude*smoothstep(0.58,0.86,broad)*0.28,0.0,1.0);
    float meadow_luma=dot(meadow,vec3(0.30,0.59,0.11));
    vec3 dry_meadow=mix(meadow*vec3(1.22,0.90,0.67),vec3(meadow_luma)*vec3(1.24,1.02,0.68),0.62);
    meadow=mix(meadow,dry_meadow,season_dryness);
    vec3 base=mix(meadow,rock,exposed);
    if (paint_tracks) {
        float water_level=1.312+ground.z*0.003;
        float wet=(1.0-smoothstep(0.08,0.85,abs(ground.y-water_level)))*(1.0-smoothstep(9.0,13.0,abs(ground.x-river_x)));
        vec3 bank_soil=soil*mix(vec3(1.0),vec3(0.58,0.66,0.66),wet*0.85);
        base=mix(base,bank_soil,max(bank*0.78,wet*0.84));
        // Gravel accumulates on the shoulders and center; compacted tracks are finer and darker.
        vec3 loose=soil*(1.10+0.17*middle.r);
        loose=mix(loose,vec3(0.55,0.51,0.43),gravel*(0.28+0.35*wash));
        vec3 packed=soil*(0.78+0.19*middle.r);
        float exposed_dirt=verge*(0.37+0.24*patch)+track*verge*0.55+shoulder*0.16;
        base=mix(base,loose,clamp(exposed_dirt,0.0,1.0));
        base=mix(base,packed,track*verge*(0.60+0.25*wash));
        base=mix(base,meadow,crown*verge*(0.32+0.52*(1.0-patch)));
        // Rainwater staining and small irregular rut pools are purely visual.
        float basin=smoothstep(0.50,0.76,coarse.b*0.50+middle.r*0.50);
        puddle=rut_core*verge*basin*smoothstep(0.48,0.90,weather_wetness)*(1.0-snow_cover);
    }
    float micro=0.81+0.28*fine.r+0.12*fine.g;
    float shade=1.0;
    if (has_contact_shadow) {
        vec2 shadow_uv=(ground.xz+vec2(340.0,560.0))/vec2(680.0,1120.0);
        shade=texture(contact_shadow,shadow_uv).r;
    }
    // Subtle close-range micro relief from adjacent texture samples.
    // Derivative bump is disabled in the distance to limit aliasing and extra samples.
    float detail_fade=1.0-smoothstep(12.0,65.0,length(VERTEX));
    if (has_photos && detail_fade>0.01) {
        float hx=texture(grain,ground.xz*1.3+vec2(0.002,0.0)).r-fine.r;
        float hz=texture(grain,ground.xz*1.3+vec2(0.0,0.002)).r-fine.r;
        vec3 bump_world=vec3(-hx,0.0,-hz)*detail_fade*0.22;
        NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(bump_world,0.0)).xyz);
    }
    float rain_soak=weather_wetness*mix(0.50,1.0,paint_tracks?verge:0.0);
    float snow_hold=clamp(normalize(up_normal).y,0.0,1.0);
    float snow_distribution=clamp(0.58+coarse.r*0.48+middle.r*0.14,0.0,1.0);
    float snow_mask=snow_cover*snow_hold*snow_distribution;
    if (paint_tracks) {
        snow_mask*=1.0-track*verge*0.70;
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
    float shore_wet=0.0;
    if (paint_tracks) {
        shore_wet=(1.0-smoothstep(0.1,0.85,abs(ground.y-(1.312+ground.z*0.003))))*(1.0-smoothstep(9.0,13.0,abs(ground.x-river_x)));
    }
    ROUGHNESS=mix(mix(mix(mix(0.94,0.66,shore_wet),0.47,rain_soak),0.16,puddle),0.87,snow_mask);
    SPECULAR=mix(mix(0.40,0.58,rain_soak),0.72,puddle);
}

