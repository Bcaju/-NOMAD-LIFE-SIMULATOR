shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
void fragment() {
    vec2 p=abs(UV*2.0-1.0);
    float shape=length(pow(p,vec2(3.0)));
    float tires=length((p-vec2(.655,.45))*vec2(1.,2.));
    ALBEDO=vec3(.015,.012,.011);
    ALPHA=.57*(1.-smoothstep(.045,.94,shape))+.39*(1.-smoothstep(.03,.23,tires));
}
