shader_type sky;
render_mode use_debanding;
#include "res://cloud_lighting.gdshaderinc"
uniform float daylight=1.0;
uniform float twilight=0.0;
uniform float mist=0.0;
uniform float rain_amount=0.0;
float hash21(vec2 p) {
    return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);
}
void sky() {
    vec3 d=normalize(EYEDIR);
    float y=max(d.y,0.0);
    vec3 sun=normalize(sun_direction);
    float mu=max(dot(d,sun),0.0);
    vec3 horizon=mix(vec3(0.025,0.043,0.075),vec3(0.74,0.83,0.90),daylight);
    vec3 zenith=mix(vec3(0.006,0.012,0.030),vec3(0.12,0.34,0.60),daylight);
    float sun_side=clamp(dot(normalize(vec3(sun.x,0.0001,sun.z)),normalize(vec3(d.x,0.0001,d.z)))*0.5+0.5,0.0,1.0);
    float horizon_layer=exp(-y*4.2);
    float warm=twilight*pow(sun_side,2.3)*horizon_layer;
    vec3 base=mix(zenith,horizon,exp(-pow(y*2.2,0.72)));
    base=mix(base,vec3(0.97,0.47,0.22),warm*0.94);
    base=mix(base,mix(vec3(0.035,0.046,0.072),vec3(0.63,0.70,0.76),daylight),cloud_cover*0.56);
    base+=vec3(0.12,0.045,0.065)*twilight*(1.0-sun_side)*exp(-pow((y-0.12)*9.0,2.0));
    // Broad atmospheric aureole, a tight warm halo, and a small solar disk.
    float sun_vis=smoothstep(-0.025,0.05,sun.y)*(1.0-cloud_cover*0.90);
    base+=vec3(0.16,0.11,0.055)*pow(mu,10.0)*sun_vis;
    base+=vec3(0.34,0.19,0.075)*pow(mu,110.0)*sun_vis;
    float cloud=0.0;
    if (d.y>0.015) {
        vec2 projection=POSITION.xz+d.xz*max(CLOUD_HEIGHT-POSITION.y,0.0)/max(d.y,0.05);
        float n=cloud_field(projection);
        cloud=cloud_density(n)*smoothstep(0.035,0.23,y);
        // Forward scattering lights the sun-facing edge; thick centers stay shaded.
        vec2 sun_xz=normalize(vec2(sun.x+0.0001,sun.z));
        float lit_edge=clamp((n-cloud_field(projection+sun_xz*22.0))*4.0+0.48,0.0,1.0);
        float thickness=smoothstep(0.54-cloud_cover*0.17,0.86,n);
        vec3 cloud_dark=mix(vec3(0.57,0.64,0.71),vec3(0.43,0.49,0.54),cloud_cover*0.7);
        vec3 cloud_bright=mix(vec3(0.98,0.97,0.94),vec3(0.73,0.77,0.80),cloud_cover*0.75);
        vec3 tint=mix(cloud_dark,cloud_bright,clamp(lit_edge*0.65+thickness*0.40,0.0,1.0));
        tint=mix(tint,vec3(0.99,0.64,0.39),warm*(0.55+lit_edge*0.42));
        tint=mix(tint,vec3(0.39,0.44,0.50),rain_amount*0.75+mist*0.10);
        tint=mix(vec3(0.028,0.040,0.066),tint,daylight);
        base=mix(base,tint,cloud*0.96);
        vec2 star_uv=d.xz/(0.25+y)*175.0;
        float star=step(0.992,hash21(floor(star_uv)))*(1.0-smoothstep(0.03,0.13,length(fract(star_uv)-0.5)));
        base+=vec3(0.72,0.82,1.0)*star*(1.0-daylight)*(1.0-cloud)*smoothstep(0.06,0.22,y)*0.78;
    }
    float disk=smoothstep(0.99986,0.99996,mu);
    base+=mix(vec3(1.0,0.76,0.47),vec3(1.0,0.98,0.87),1.0-twilight)*disk*sun_vis*(1.0-cloud*0.97);
    vec3 moon_dir=-sun;
    float moon=smoothstep(0.99976,0.99993,dot(d,moon_dir))*smoothstep(0.015,0.10,moon_dir.y);
    base+=vec3(0.57,0.69,0.86)*moon*(1.0-daylight)*(1.0-cloud*0.95);
    vec3 haze=mix(vec3(0.043,0.052,0.080),vec3(0.68,0.73,0.77),daylight);
    base=mix(base,haze,mist*(0.35+0.60*(1.0-smoothstep(0.03,0.55,y))));
    COLOR=max(base,vec3(0.0));
}
