shader_type sky;
render_mode use_debanding;
uniform vec3 sun_direction=vec3(0.0,0.85,-0.45);
uniform float daylight=1.0;
uniform float twilight=0.0;
uniform float cloud_phase=0.5;
uniform float cloud_cover=0.0;
uniform float mist=0.0;
uniform float rain_amount=0.0;
float hash21(vec2 p) {
    return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);
}
float noise2(vec2 p) {
    vec2 i=floor(p), f=fract(p);
    f=f*f*(3.0-2.0*f);
    return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),
               mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);
}
void sky() {
    vec3 d=normalize(EYEDIR);
    float y=max(d.y,0.0);
    vec3 sun=normalize(sun_direction);
    float toward_sun=max(dot(d,sun),0.0);
    vec3 horizon=mix(vec3(0.025,0.045,0.085),vec3(0.66,0.78,0.88),daylight);
    vec3 zenith=mix(vec3(0.006,0.013,0.036),vec3(0.17,0.42,0.72),daylight);
    vec3 sun_horizontal=normalize(vec3(sun.x,0.0001,sun.z));
    vec3 view_horizontal=normalize(vec3(d.x,0.0001,d.z));
    float sun_side=clamp(dot(sun_horizontal,view_horizontal)*0.5+0.5,0.0,1.0);
    float warm=twilight*pow(sun_side,2.6)*(1.0-smoothstep(0.02,0.60,y));
    horizon=mix(horizon,vec3(0.97,0.53,0.26),warm*0.87);
    zenith=mix(zenith,vec3(0.22,0.32,0.58),twilight*0.30);
    vec3 base=mix(horizon,zenith,pow(y,0.48));
    // Opposite-horizon belt and a soft warm atmospheric layer.
    base+=vec3(0.13,0.07,0.06)*twilight*(1.0-sun_side)*exp(-pow((y-0.12)*8.0,2.0));
    float cloud=0.0;
    if (d.y>0.025) {
        vec2 drift=vec2(sin(cloud_phase*6.2831853),cos(cloud_phase*6.2831853))*0.28;
        vec2 p=d.xz/(0.30+y)*3.7+drift;
        float n=noise2(p)*0.53+noise2(p*2.04+13.3)*0.26+noise2(p*4.12-4.2)*0.13+noise2(p*8.3+3.1)*0.08;
        cloud=smoothstep(0.45-cloud_cover*0.27,0.66-cloud_cover*0.23,n)*smoothstep(0.025,0.15,y);
        float rim=smoothstep(0.46,0.58,n)*(1.0-smoothstep(0.58,0.73,n));
        vec3 white=mix(vec3(0.53,0.60,0.68),vec3(0.99,0.98,0.94),smoothstep(0.45,0.78,n));
        white=mix(vec3(0.030,0.045,0.080),white,daylight);
        white=mix(white,vec3(0.98,0.62,0.36),warm*(0.42+rim*0.38));
        white=mix(white,mix(vec3(0.035,0.045,0.07),vec3(0.47,0.51,0.55),daylight),rain_amount*0.72);
        base=mix(base,white,cloud*0.88);
        // Sparse stylised stars, not a real constellation map.
        vec2 star_uv=d.xz/(0.24+y)*175.0;
        vec2 star_cell=floor(star_uv);
        float star=step(0.991,hash21(star_cell))*(1.0-smoothstep(0.045,0.16,length(fract(star_uv)-0.5)));
        base+=vec3(0.72,0.82,1.0)*star*(1.0-daylight)*(1.0-cloud)*smoothstep(0.06,0.20,y)*0.65;
    }
    float solar_visibility=smoothstep(-0.02,0.045,sun.y)*(1.0-cloud_cover*0.90);
    float glow=pow(toward_sun,36.0);
    float disk=smoothstep(0.99972,0.99994,toward_sun);
    base+=vec3(0.19,0.13,0.055)*glow*solar_visibility;
    base+=mix(vec3(1.0,0.78,0.48),vec3(1.0,0.96,0.82),1.0-twilight)*disk*solar_visibility*(1.0-cloud*0.8);
    vec3 moon_dir=-sun;
    float moon=smoothstep(0.99955,0.99983,dot(d,moon_dir))*smoothstep(0.015,0.10,moon_dir.y);
    base+=vec3(0.66,0.73,0.87)*moon*(1.0-daylight)*(1.0-cloud*0.85);
    vec3 haze=mix(vec3(0.045,0.055,0.08),vec3(0.64,0.69,0.72),daylight);
    base=mix(base,haze,mist*(0.30+0.65*(1.0-smoothstep(0.03,0.55,y))));
    COLOR=base;
}
