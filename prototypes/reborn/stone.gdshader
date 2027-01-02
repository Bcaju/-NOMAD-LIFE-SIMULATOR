shader_type spatial;
render_mode cull_back, diffuse_burley;
#include "res://cloud_lighting.gdshaderinc"
uniform sampler2D rock_photo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_detail : filter_linear_mipmap, repeat_enable;
uniform bool has_photo=false;
uniform bool has_detail=false;
uniform float detail_range=40.0;
uniform float weather_wetness=0.0;
uniform float snow_cover=0.0;
varying vec3 local_pos;
varying vec3 local_normal;
varying vec3 world_pos;
varying vec3 view_x;
varying vec3 view_y;
varying vec3 view_z;
void vertex() {
    local_pos=VERTEX;
    local_normal=NORMAL;
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    view_x=normalize(MODELVIEW_MATRIX[0].xyz);
    view_y=normalize(MODELVIEW_MATRIX[1].xyz);
    view_z=normalize(MODELVIEW_MATRIX[2].xyz);
}
void fragment() {
    vec3 n=normalize(local_normal);
    vec3 w=pow(abs(n),vec3(4.0));
    w/=max(w.x+w.y+w.z,0.001);
    vec3 base=vec3(0.43,0.40,0.35);
    float rough=0.91;
    float near_fade=detail_range>0.0?1.0-smoothstep(detail_range*0.30,detail_range,length(VERTEX)):0.0;
    vec3 a=vec3(0.5,0.5,0.8),b=a,c=a;
    if (has_photo) {
        vec3 p1=texture(rock_photo,local_pos.yz*0.68).rgb;
        vec3 p2=texture(rock_photo,local_pos.xz*0.68+vec2(0.13,0.27)).rgb;
        vec3 p3=texture(rock_photo,local_pos.xy*0.68+vec2(0.43,0.11)).rgb;
        base=mix(base,p1*w.x+p2*w.y+p3*w.z,0.86);
    }
    if (has_detail && near_fade>0.005) {
        a=texture(rock_detail,local_pos.yz*0.68).rgb;
        b=texture(rock_detail,local_pos.xz*0.68+vec2(0.13,0.27)).rgb;
        c=texture(rock_detail,local_pos.xy*0.68+vec2(0.43,0.11)).rgb;
        vec2 ax=a.rg*2.0-1.0,by=b.rg*2.0-1.0,cz=c.rg*2.0-1.0;
        vec3 delta=vec3(0.0,ax.x,-ax.y)*w.x+vec3(by.x,0.0,-by.y)*w.y+vec3(cz.x,-cz.y,0.0)*w.z;
        delta-=n*dot(delta,n);
        NORMAL=normalize(NORMAL+(view_x*delta.x+view_y*delta.y+view_z*delta.z)*0.50*near_fade);
        rough=mix(rough,dot(vec3(a.b,b.b,c.b),w),near_fade*0.65);
    }
    float sediment=0.58+0.42*smoothstep(-0.46,0.25,local_pos.y);
    float river_x=-43.0+19.0*sin(world_pos.z*0.009)+7.0*sin(world_pos.z*0.021);
    float shoreline=(1.0-smoothstep(10.0,15.0,abs(world_pos.x-river_x)))*(1.0-smoothstep(0.06,0.35,world_pos.y-(1.312+world_pos.z*0.003)));
    float wet=max(weather_wetness*0.76,shoreline*0.88);
    float snow=snow_cover*smoothstep(0.20,0.85,n.y)*smoothstep(-0.1,0.4,local_pos.y);
    vec3 shaded=base*COLOR.rgb*sediment*mix(vec3(1.0),vec3(0.55,0.60,0.67),wet);
    shaded=mix(shaded,vec3(0.83,0.88,0.92),snow);
    ALBEDO=shaded*mix(vec3(1.0),vec3(0.66,0.75,0.84),cloud_shadow(world_pos));
    ROUGHNESS=mix(mix(rough,0.36,wet),0.86,snow);
    SPECULAR=mix(0.30,0.46,wet);
}
