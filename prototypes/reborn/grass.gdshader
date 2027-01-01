shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform float wind_strength=0.22;
uniform float season_dryness=0.0;
uniform float snow_cover=0.0;
void vertex() {
    vec2 p=MODEL_MATRIX[3].xz;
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
    ALBEDO=mix(color,vec3(luma),0.19);
    ROUGHNESS=1.0;
}

