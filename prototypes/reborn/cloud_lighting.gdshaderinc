// Shared cloud layer for the visible sky, terrain and vegetation.
// One periodic tile, two taps, no volumetric raymarch or extra render pass.
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;
uniform vec2 cloud_offset=vec2(0.0);
uniform float cloud_cover=0.0;
uniform vec3 sun_direction=vec3(0.0,0.85,-0.45);
uniform float cloud_strength=0.0;
const float CLOUD_HEIGHT=360.0;
const float CLOUD_SCALE=960.0;
float cloud_field(vec2 world_xz) {
    vec2 p=world_xz/CLOUD_SCALE+cloud_offset;
    float n=texture(cloud_noise,p).r*0.77+texture(cloud_noise,p*2.0+vec2(0.27,0.61)).r*0.23;
    return n;
}
float cloud_density(float n) {
    return smoothstep(0.52-cloud_cover*0.29,0.70-cloud_cover*0.25,n);
}
float cloud_shadow(vec3 world_position) {
    vec3 s=normalize(sun_direction);
    float h=max(CLOUD_HEIGHT-world_position.y,0.0);
    vec2 projection=world_position.xz+s.xz*h/max(s.y,0.13);
    return cloud_density(cloud_field(projection))*cloud_strength;
}
