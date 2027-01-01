shader_type spatial;
render_mode cull_back;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying vec3 ground;
varying vec3 up_normal;
void vertex() {
    ground = VERTEX;
    up_normal = NORMAL;
}
void fragment() {
    float small = texture(grain, ground.xz * 0.58).r;
    float broad = texture(grain, ground.xz * 0.016).r;
    float road_x = 27.0 + 16.0*sin(ground.z*0.012) + 6.0*sin(ground.z*0.027);
    float d = abs(ground.x-road_x);
    float track = 1.0-smoothstep(0.46,0.82,abs(d-1.13));
    float verge = 1.0-smoothstep(2.3,3.8,d);
    vec3 meadow = mix(vec3(0.19,0.25,0.087),vec3(0.40,0.43,0.19),broad);
    float slope = smoothstep(0.20,0.62,1.0-normalize(up_normal).y);
    vec3 rock = mix(vec3(0.31,0.29,0.24),vec3(0.52,0.48,0.40),broad);
    vec3 soil = mix(vec3(0.39,0.32,0.21),vec3(0.57,0.49,0.35),small);
    float river_x = -43.0+19.0*sin(ground.z*0.009)+7.0*sin(ground.z*0.021);
    float bank = 1.0-smoothstep(6.0,13.0,abs(ground.x-river_x));
    vec3 base = mix(meadow,rock,slope);
    base = mix(base,soil,bank*0.65);
    base = mix(base,soil,verge*0.47 + track*verge*0.49);
    ALBEDO = base*(0.79+small*0.40);
    ROUGHNESS = 0.95;
}
