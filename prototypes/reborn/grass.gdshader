shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform float wind_strength=0.22;
uniform float season_dryness=0.0;
uniform float snow_cover=0.0;
void vertex() {
    vec2 p=MODEL_MATRIX[3].xz;
    float bend=pow(clamp(VERTEX.y/0.29,0.0,1.0),1.7);
    float wave=sin(TIME*1.8+p.x*0.21+p.y*0.09);
    float gust=sin(TIME*0.53+p.y*0.06);
    float force=0.62+wind_strength*1.75;
    VERTEX.x+=bend*(0.018+0.035*wave+0.018*gust)*force;
    VERTEX.z+=bend*(0.014*gust)*force;
    VERTEX.y*=mix(1.0,0.22,snow_cover);
}
void fragment() {
    ALBEDO=COLOR.rgb*mix(vec3(0.43,0.52,0.27),vec3(0.66,0.49,0.24),season_dryness);
    ROUGHNESS=1.0;
}
