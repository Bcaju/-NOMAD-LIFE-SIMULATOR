shader_type spatial;
render_mode cull_back, diffuse_lambert;
uniform sampler2D bed_photo : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_gravel = false;
#include "res://cloud_lighting.gdshaderinc"
uniform float daylight=1.0;
uniform float sun_strength=1.0;
uniform float rain_amount=0.0;
uniform float wind_strength=0.22;
uniform float ice_cover=0.0;
uniform vec3 reflection_tint=vec3(0.66,0.77,0.88);
varying vec3 river_pos;
varying float depth_m;
void vertex() {
    river_pos=VERTEX;
    depth_m=UV.x;
}
void fragment() {
    float x=river_pos.x,z=river_pos.z;
    float cx=-43.0+19.0*sin(z*0.009)+7.0*sin(z*0.021);
    float across=x-cx;
    float slope=19.0*0.009*cos(z*0.009)+7.0*0.021*cos(z*0.021);
    // Downhill flow travels toward negative Z (water_y increases with Z).
    float a=across*2.35+z*0.73+TIME*1.25;
    float b=across*0.81-z*1.82-TIME*1.58;
    float c=across*4.15+z*0.36+TIME*0.61;
    float damp=smoothstep(0.03,0.46,depth_m);
    float gx=(cos(a)*0.044+cos(b)*0.024+cos(c)*0.018)*damp;
    float gz=(cos(a)*0.019-cos(b)*0.035+cos(c)*0.009)*damp-gx*slope;
    float wind_wave=0.8+wind_strength*0.8;
    gx*=wind_wave;
    gz*=wind_wave;
    gx+=rain_amount*sin(x*14.0+z*7.0+TIME*9.0)*0.012;
    gz+=rain_amount*sin(z*13.0-x*6.0+TIME*10.0)*0.012;
    float freeze=ice_cover*mix(0.82,1.0,1.0-smoothstep(0.15,1.0,depth_m));
    gx*=1.0-freeze;
    gz*=1.0-freeze;
    vec3 n=normalize(vec3(-gx,1.0,-gz-0.003));
    NORMAL=normalize((VIEW_MATRIX*vec4(n,0.0)).xyz);
    float absorption=exp(-max(depth_m,0.0)*2.3);
    vec3 bed=vec3(0.30,0.27,0.19);
    if (has_gravel) {
        bed=mix(bed,texture(bed_photo,river_pos.xz*0.83+vec2(sin(a),sin(b))*0.012*damp).rgb,0.82);
    }
    vec3 deep=vec3(0.055,0.18,0.16);
    vec3 transmitted=deep*(1.0-absorption)+bed*vec3(0.67,0.87,0.81)*absorption;
    float fresnel=0.025+0.975*pow(1.0-clamp(dot(NORMAL,normalize(VIEW)),0.0,1.0),5.0);
    vec3 sky_color=reflection_tint*(0.84+0.04*sin(c));
    // Fresnel-tinted ambient reflection remains visible under indirect twilight light.
    float cloud=cloud_shadow(river_pos);
    float glints=pow(max(dot(reflect(-normalize(sun_direction),n),normalize((INV_VIEW_MATRIX*vec4(VIEW,0.0)).xyz)),0.0),72.0);
    float foam=smoothstep(0.03,0.14,depth_m)*(1.0-smoothstep(0.14,0.30,depth_m));
    foam*=smoothstep(0.83,0.98,sin(across*3.7+z*1.6+TIME*1.35)*0.5+0.5)*0.16;
    ALBEDO=mix(mix(transmitted,sky_color,fresnel*0.88),vec3(0.72,0.77,0.71),foam);
    EMISSION=vec3(1.0,0.84,0.63)*glints*0.24*sun_strength*(1.0-cloud) + sky_color*fresnel*(0.025+0.075*(1.0-daylight));
    float ice_lines=pow(1.0-abs(sin(x*0.77+z*0.29+sin(z*0.40)*1.7)),18.0);
    vec3 ice=mix(vec3(0.41,0.57,0.65),vec3(0.78,0.85,0.89),ice_lines*0.7+(1.0-damp)*0.23);
    ALBEDO=mix(ALBEDO,ice,freeze)*mix(vec3(1.0),vec3(0.70,0.78,0.88),cloud);
    EMISSION*=1.0-freeze*0.65;
    ROUGHNESS=mix(mix(mix(0.40,0.24,damp),0.46,rain_amount),0.36,freeze);
    SPECULAR=0.52;
}

