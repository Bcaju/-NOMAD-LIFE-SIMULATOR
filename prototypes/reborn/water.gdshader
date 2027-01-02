shader_type spatial;
render_mode cull_back, diffuse_lambert;
uniform sampler2D bed_photo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bed_detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D stream_features : filter_linear_mipmap, repeat_disable;
uniform bool has_gravel=false;
uniform bool has_bed_detail=false;
uniform bool fine_water=true;
#include "res://cloud_lighting.gdshaderinc"
uniform float daylight=1.0;
uniform float sun_strength=1.0;
uniform float twilight=0.0;
uniform float rain_amount=0.0;
uniform float wind_strength=0.22;
uniform float ice_cover=0.0;
uniform vec3 reflection_tint=vec3(0.66,0.77,0.88);
varying vec3 river_pos;
varying float signed_depth;
void vertex() {
    river_pos=VERTEX;
    signed_depth=UV.x;
}
vec3 reflected_sky(vec3 ray,vec3 p) {
    float y=max(ray.y,0.0);
    vec3 horizon=mix(vec3(0.025,0.043,0.075),vec3(0.74,0.83,0.90),daylight);
    vec3 zenith=mix(vec3(0.006,0.012,0.030),vec3(0.12,0.34,0.60),daylight);
    vec3 col=mix(zenith,horizon,exp(-pow(y*2.2,0.72)));
    float mu=max(dot(ray,normalize(sun_direction)),0.0);
    col=mix(col,vec3(0.97,0.47,0.22),twilight*pow(mu,2.0)*exp(-y*4.2)*0.85);
    col=mix(col,reflection_tint,cloud_cover*0.52);
    if (y>0.018) {
        vec2 projection=p.xz+ray.xz*max(CLOUD_HEIGHT-p.y,0.0)/max(y,0.055);
        float n=cloud_field(projection);
        float cloud=cloud_density(n)*smoothstep(0.035,0.23,y);
        vec3 tint=mix(vec3(0.53,0.61,0.70),vec3(0.94,0.96,0.98),smoothstep(0.52,0.86,n));
        tint=mix(tint,vec3(0.52,0.59,0.65),cloud_cover*0.75);
        tint=mix(tint,vec3(1.0,0.63,0.38),twilight*pow(mu,2.0)*0.65);
        col=mix(col,tint*mix(0.07,1.0,daylight),cloud*0.92);
    }
    return col;
}
void fragment() {
    if (signed_depth<=0.0) { discard; }
    float depth_m=max(signed_depth,0.0);
    float x=river_pos.x,z=river_pos.z;
    float cx=-43.0+19.0*sin(z*0.009)+7.0*sin(z*0.021);
    float across=x-cx;
    float tangent=19.0*0.009*cos(z*0.009)+7.0*0.021*cos(z*0.021);
    float damp=smoothstep(0.025,0.40,depth_m);
    float speed=mix(0.34,1.0,smoothstep(0.08,0.95,depth_m));
    // Advect a few differently oriented wave trains downhill; no single repeating sine stripe.
    float flow=z+TIME*1.32;
    float a=across*2.4+flow*0.85+0.78*sin(z*0.31);
    float b=across*0.83-flow*2.27+0.64*sin(across*1.18);
    float c=across*5.1+flow*0.62+0.9*sin(z*0.44+across*0.57);
    float d=across*3.3-flow*3.9;
    vec2 micro=vec2(0.0);
    // A cached shore/bed field provides finer-scale wave modulation and material detail.
    vec2 gravel_uv=river_pos.xz*0.83+vec2(sin(a),sin(b))*0.025*damp;
    if (has_bed_detail && fine_water) { micro=texture(bed_detail,gravel_uv*0.62+vec2(0.0,TIME*0.042)).rg*2.0-1.0; }
    float wave_gain=(0.55+wind_strength*0.95)*mix(0.33,1.0,damp)*mix(0.78,1.0,speed);
    float gx=(cos(a)*0.048+cos(b)*0.025+cos(c)*0.023+cos(d)*0.012+micro.x*0.029)*wave_gain;
    float gz=(cos(a)*0.018-cos(b)*0.036+cos(c)*0.010-cos(d)*0.015+micro.y*0.029)*wave_gain-gx*tangent;
    // Rain ripple rings in world-space cells, with offset phases.
    vec2 cell=river_pos.xz*1.85;
    vec2 local=fract(cell)-0.5;
    float phase=fract(sin(dot(floor(cell),vec2(17.3,41.7)))*43758.5);
    float rr=length(local);
    float ring=sin(rr*30.0-TIME*9.5+phase*6.283)*smoothstep(0.03,0.10,rr)*(1.0-smoothstep(0.37,0.51,rr));
    vec2 radial=local/max(rr,0.01);
    gx+=rain_amount*ring*radial.x*0.043;
    gz+=rain_amount*ring*radial.y*0.043;
    float freeze=ice_cover*mix(0.82,1.0,1.0-smoothstep(0.15,1.0,depth_m));
    vec3 n=normalize(vec3(-gx*(1.0-freeze),1.0,-gz*(1.0-freeze)-0.003));
    NORMAL=normalize((VIEW_MATRIX*vec4(n,0.0)).xyz);
    vec3 eye=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.0)).xyz);
    float ndv=clamp(dot(n,eye),0.0,1.0);
    vec3 reflected=reflect(-eye,n);
    float fresnel=0.021+0.979*pow(1.0-ndv,5.0);
    // Beer-Lambert-style channel absorption, simulated bed optics (no scene refraction pass).
    float optical=depth_m/mix(0.47,1.0,ndv);
    vec3 transmission=exp(-optical*mix(vec3(2.7,1.27,0.93),vec3(3.4,2.4,1.9),rain_amount*0.58));
    vec3 bed=vec3(0.36,0.32,0.23);
    if (has_gravel) {
        vec3 t0=texture(bed_photo,gravel_uv).rgb;
        vec3 t1=texture(bed_photo,vec2(-gravel_uv.y,gravel_uv.x)*0.37+vec2(0.19,0.73)).rgb;
        bed=mix(bed,mix(t0,t1,0.24),0.91);
    }
    vec2 features=vec2(0.0);
    if (abs(z)<230.0) { features=texture(stream_features,vec2((across+13.0)/26.0,(z+230.0)/460.0)).rg; }
    bed=mix(bed,bed*vec3(0.46,0.53,0.55)+vec3(0.065,0.069,0.068),features.r*0.78);
    // Crossed, gently warped caustic highlights are constrained to clear, sunlit shallows.
    float ca=abs(sin(across*3.2+z*2.05+sin(z*1.66+TIME*0.43)+TIME*0.61));
    float cb=abs(sin(across*2.1-z*3.4+sin(across*1.55+TIME*0.38)-TIME*0.55));
    float caustic=pow(max(1.0-min(ca,cb),0.0),10.0)*smoothstep(0.05,0.18,depth_m)*(1.0-smoothstep(0.40,1.15,depth_m));
    float cloud=cloud_shadow(river_pos);
    bed*=1.0+caustic*(fine_water?0.52:0.0)*sun_strength*(1.0-cloud)*(1.0-rain_amount)*(1.0-freeze);
    vec3 deep=mix(vec3(0.035,0.22,0.20),vec3(0.16,0.22,0.16),rain_amount*0.67);
    vec3 transmitted=bed*transmission+deep*(1.0-transmission);
    vec3 sky=reflected_sky(reflected,river_pos);
    // Grazing reflections appear stronger while steep views reveal the textured bed.
    float reflection_weight=clamp(fresnel*0.91+0.06*damp,0.0,0.95);
    float glint=pow(max(dot(reflected,normalize(sun_direction)),0.0),mix(115.0,37.0,rain_amount));
    float bankline=smoothstep(0.015,0.08,depth_m)*(1.0-smoothstep(0.10,0.26,depth_m));
    float streak=smoothstep(0.48,0.91,sin(across*7.0+z*2.1+TIME*2.1+sin(z*2.7))*0.5+0.5);
    float wake=features.g*(0.48+0.52*streak);
    float foam=clamp(bankline*streak*0.15+wake*0.68,0.0,0.72)*(1.0-freeze);
    vec3 liquid=mix(transmitted,sky,reflection_weight);
    liquid=mix(liquid,vec3(0.88,0.91,0.85),foam);
    // Thin, pale shore ice grades toward a darker moving channel.
    float ice_edge=pow(1.0-abs(sin(x*0.83+z*0.32+sin(z*0.44)*1.7)),18.0);
    vec3 ice=mix(vec3(0.37,0.55,0.64),vec3(0.81,0.88,0.91),clamp(ice_edge*0.58+(1.0-damp)*0.36,0.0,1.0));
    ALBEDO=mix(liquid,ice,freeze)*mix(vec3(1.0),vec3(0.66,0.76,0.87),cloud*0.85);
    // Sky reflection is not attenuated a second time by the diffuse sun.
    EMISSION=(sky*reflection_weight*0.18+vec3(1.0,0.86,0.64)*glint*0.44*sun_strength*(1.0-cloud))*(1.0-freeze*0.88);
    ROUGHNESS=mix(mix(mix(0.43,0.23,damp),0.53,rain_amount),0.43,freeze);
    SPECULAR=mix(0.52,0.35,freeze);
}
