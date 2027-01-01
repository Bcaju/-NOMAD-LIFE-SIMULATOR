shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "res://cloud_lighting.gdshaderinc"
uniform sampler2D solar_shadow : filter_linear_mipmap, repeat_disable;
uniform float solar_shadow_strength=0.0;
varying vec3 world_ground;
uniform float wind_strength=0.22;
uniform float season_dryness=0.0;
uniform float snow_cover=0.0;
void vertex() {
    world_ground=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    vec2 p=world_ground.xz;
    float bend=pow(clamp(VERTEX.y/0.29,0.0,1.0),1.7);
    float wave=sin(TIME*1.8+p.x*0.21+p.y*0.09);
    float ripple=sin(TIME*2.4-p.x*0.39+p.y*0.27);
    float gust=sin(TIME*0.53+p.y*0.06);
    float force=0.62+wind_strength*1.75;
    VERTEX.x+=bend*(0.018+0.035*wave+0.018*gust+0.012*ripple)*force;
    VERTEX.z+=bend*(0.014*gust)*force;
    VERTEX.y*=mix(1.0,0.22,snow_cover);
}
void fragment() {
    vec3 color=COLOR.rgb*mix(vec3(0.83,0.86,0.72),vec3(1.05,0.83,0.52),season_dryness);
    float luma=dot(color,vec3(0.299,0.587,0.114));
    vec2 uv=(world_ground.xz+vec2(340.0,560.0))/vec2(680.0,1120.0);
    float canopy=(1.0-texture(solar_shadow,uv).r)*solar_shadow_strength;
    float cloud=cloud_shadow(world_ground);
    ALBEDO=mix(color,vec3(luma),0.19)*mix(vec3(1.0),vec3(0.51,0.65,0.78),clamp(canopy+cloud*0.8,0.0,0.92));
    ROUGHNESS=1.0;
}

