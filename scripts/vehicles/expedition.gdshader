shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec3 paint : source_color = vec3(0.82,0.74,0.61);
uniform float dirt = 0.0;
uniform float lamps = 0.0;
uniform float braking = 0.0;
uniform float turn_left = 0.0;
uniform float turn_right = 0.0;
varying vec3 local;
varying vec3 wn;

float grain(vec2 p) {
    vec3 h = fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
    h += dot(h,h.yzx+19.19);
    return fract((h.x+h.y)*h.z);
}

void vertex(){
    local=VERTEX;
    wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
    int id=int(UV.x+0.5);
    vec3 n=normalize(wn);
    vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    float edge=pow(1.0-clamp(dot(NORMAL,VIEW),0.,1.),3.);
    vec3 sky=mix(vec3(.071,.075,.068),vec3(.47,.62,.78),smoothstep(-.04,.12,r.y));
    sky+=vec3(.34,.31,.23)*pow(max(0.,1.-abs(r.y-.14)),12.);
    vec3 base=COLOR.rgb;
    if (!OUTPUT_IS_SRGB) {base=pow(base,vec3(2.2));}
    float rough=.63;
    vec3 glow=vec3(0.);
    if (id==1){
        base=paint*(.88+.12*smoothstep(.04,.72,local.y));
        glow=sky*(.055+edge*.24);
        rough=.26;
    } else if (id==2){
        base=vec3(.012,.022,.032);
        glow=sky*(.13+.32*edge)+vec3(.04,.052,.062)*smoothstep(.75,1.35,local.y);
        rough=.12;
    } else if (id==3){
        base*=.36;
        glow=sky*(.53+edge*.2);
        rough=.18;
    } else if (id>=4 && id<=8){
        float strength=lamps;
        if(id==6){strength=braking;}
        if(id==7){strength=turn_left;}
        if(id==8){strength=turn_right;}
        float rib=.79+.21*cos(local.x*360.);
        glow=base*(.22+strength*1.67)*rib;
        rough=.19;
    }
    if(dirt>.001 && id<4){
        vec2 uv=vec2(local.x+local.z,local.y);
        float splatter=grain(floor(uv*110.));
        float coverage=clamp(.75-local.y*.84,0.,1.)*dirt;
        float mud=coverage*.54+smoothstep(.91,1.,splatter)*coverage;
        base=mix(base,vec3(.215,.129,.066),clamp(mud,0.,1.));
        glow*=1.-coverage*.6;
    }
    ALBEDO=base;
    ROUGHNESS=rough;
    SPECULAR=.36;
    EMISSION=glow+base*.12;
}
