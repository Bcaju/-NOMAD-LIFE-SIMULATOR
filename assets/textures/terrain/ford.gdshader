shader_type spatial;
render_mode cull_disabled;
varying vec2 river;
void vertex(){
    river=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment(){
    float bank=abs(river.x+360.-12.*sin(river.y*.015));
    float phase=river.y*12.-TIME*4.+1.8*sin(river.x*4.+TIME);
    float waves=sin(phase)+.45*sin(phase*2.7+river.x*9.+TIME);
    float edge=smoothstep(2.7,4.,bank+.21*waves);
    float crest=smoothstep(.97,1.45,waves);
    ALBEDO=mix(vec3(.056,.176,.195),vec3(.227,.175,.119),edge);
    ALBEDO+=vec3(.55,.41,.26)*crest*(.32+edge*.6);
    NORMAL=normalize(VIEW_MATRIX*vec4(.085*cos(phase),1.,.12*waves,0.)).xyz;
    ROUGHNESS=.19;
    SPECULAR=.82;
}
