shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec3 paint : source_color = vec3(0.82,0.74,0.61);
uniform float daylight=1.;
uniform float impact = 0.0;
uniform float compression = 0.0;
uniform float snow = 0.0;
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
    if (compression > 0.0) {
        vec3 up = vec3(MODEL_MATRIX[0].y, MODEL_MATRIX[1].y, MODEL_MATRIX[2].y);
        float load = smoothstep(.31,.403,-dot(up,VERTEX));
        VERTEX += up*load*compression;
        VERTEX.x *= 1.0+load*compression*2.2;
    }
    float crush=smoothstep(1.69,2.39,VERTEX.z)*impact;
    VERTEX.z-=crush*(0.15+0.043*sin(VERTEX.x*12.0));
    VERTEX.y+=crush*0.047*cos(VERTEX.x*17.0);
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
    float ridge=.052*sin(4.*r.x+2.*r.z)+.018*sin(19.*r.z+5.*r.x);
    sky=mix(vec3(.12,.103,.075),sky,smoothstep(ridge-.035,ridge+.04,r.y));
    vec3 base=COLOR.rgb;
    if (!OUTPUT_IS_SRGB) {base=pow(base,vec3(2.2));}
    float rough=.63;
    vec3 glow=vec3(0.);
    if (id==1){
        base=paint*(.88+.12*smoothstep(.04,.72,local.y));
        glow=sky*(.095+edge*.32) + vec3(.095)*pow(max(0.,1.-abs(r.y-.31)),24.);
        float belt=smoothstep(.23,.56,local.y);
        base*=.86+.14*belt;
        glow+=vec3(.24,.21,.17)*smoothstep(.86,1.,1.-abs(r.y-ridge-.046))*edge;
        rough=.19+.09*(1.-belt);
        METALLIC=.22;
    } else if (id==2){
        base=vec3(.012,.022,.032);
        float horizon=smoothstep(.02,.23,r.y+.047*sin(16.*r.x)+.025*cos(39.*r.z));
        float streak=smoothstep(.77,1.,cos(7.*r.x+2.3*r.y));
        glow=sky*(.06+.2*edge)+vec3(.095,.12,.15)*horizon*(.4+.6*streak)
            +vec3(.08,.095,.115)*smoothstep(.75,1.35,local.y);
        rough=.12;
    } else if (id==3){
        base*=.36;
        glow=vec3(.18)+sky*(.62+edge*.2);
        rough=.18;
    } else if (id>=4 && id<=8){
        float strength=lamps;
        if(id==6){strength=braking;}
        if(id==7){strength=turn_left;}
        if(id==8){strength=turn_right;}
        float rib=.85+.15*cos(local.x*360.);
        if (id==4 || id==5) {
            base=vec3(.62,.66,.69);
            glow=sky*.32 + vec3(.16,.18,.21)*rib + (id==4 ? vec3(1.,.68,.315) : vec3(1.,.47,.105))*(.015+strength*1.03)*rib;
        } else {
            base=id==6 ? vec3(.52,.017,.006) : vec3(.83,.25,.016);
            glow=base*(.2+strength*.96)*rib;
        }
        rough=.19;
    }
    if(id<4) glow*=.09+.91*daylight;
    if(dirt>.001 && id<4){
        vec2 uv=vec2(local.x+local.z,local.y);
        float splatter=grain(floor(uv*110.));
        float band=grain(floor(uv*vec2(18.,24.)));
        float coverage=clamp(.67-local.y*.86+band*.21,0.,1.)*dirt;
        float wheel=1.-smoothstep(.36,1.07,abs(abs(local.z)-1.43));
        float mud=coverage*(.27+smoothstep(.71,1.,splatter))*(.88+.72*wheel);
        rough=mix(rough,.86,clamp(mud,0.,1.));
        mud+=smoothstep(.92,1.,band)*dirt*max(.0,.75-local.y);
        base=mix(base,vec3(.215,.129,.066),clamp(mud,0.,1.));
        glow*=1.-coverage*.6;
    }
    if(id<4 && snow>0.0){
        float frost=smoothstep(.35,.94,wn.y)*snow*(.8+.2*grain(floor(local.xz*60.)));
        base=mix(base,vec3(.85,.91,.98),frost);
        rough=mix(rough,.93,frost);
    }
    ALBEDO=base;
    ROUGHNESS=rough;
    SPECULAR=.36;
    EMISSION=glow+base*(.018+.102*daylight);
}
