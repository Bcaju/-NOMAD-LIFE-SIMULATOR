shader_type sky;
render_mode use_debanding;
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
    vec3 horizon=vec3(0.66,0.78,0.88);
    vec3 zenith=vec3(0.17,0.42,0.72);
    vec3 base=mix(horizon,zenith,pow(y,0.48));
    if (d.y > 0.025) {
        vec2 p=d.xz/(0.30+y)*3.7;
        float n=noise2(p)*0.53+noise2(p*2.04+13.3)*0.26+noise2(p*4.12-4.2)*0.13+noise2(p*8.3+3.1)*0.08;
        float cloud=smoothstep(0.46,0.67,n)*smoothstep(0.025,0.15,y);
        vec3 white=mix(vec3(0.67,0.72,0.77),vec3(0.99,0.98,0.94),smoothstep(0.45,0.78,n));
        base=mix(base,white,cloud*0.92);
    }
    // Soft solar glow matching the authored daylight. No expensive volumetric clouds.
    vec3 sun_dir=normalize(vec3(0.60,0.68,0.42));
    float solar=pow(max(dot(d,sun_dir),0.0),48.0);
    base+=vec3(0.12,0.09,0.045)*solar;
    COLOR=base;
}
