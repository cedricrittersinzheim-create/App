shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float cutting_time=0.;
void vertex(){
    MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
float grain(vec2 p){return fract(sin(dot(p,vec2(29.71,91.13)))*47321.3);}
float cloud(vec2 p){
    vec2 a=floor(p), f=smoothstep(vec2(0.),vec2(1.),fract(p));
    return mix(mix(grain(a),grain(a+vec2(1.,0.)),f.x),mix(grain(a+vec2(0.,1.)),grain(a+1.),f.x),f.y);
}
void fragment(){
    vec2 p=UV*2.-1.;
    vec2 q=vec2(p.x-cutting_time*.27,p.y+cutting_time*.72);
    float n=.66*cloud(q*4.)+.34*cloud(q*10.);
    float edge=length(p+vec2(.09*sin(6.*p.y+cutting_time*3.),0.));
    ALBEDO=mix(vec3(.12,.046,.014),vec3(.58,.29,.097),n);
    ALPHA=(1.-smoothstep(.15,.98,edge))*smoothstep(.19,.75,n)*.72;
}
