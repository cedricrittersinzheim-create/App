shader_type spatial;
varying vec3 pos;
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float rnd(vec2 p){return fract(sin(dot(p,vec2(17.37,63.73)))*43758.54);}
float field(vec2 p){
 vec2 a=floor(p),u=smoothstep(vec2(0.),vec2(1.),fract(p));
 return mix(mix(rnd(a),rnd(a+vec2(1,0)),u.x),mix(rnd(a+vec2(0,1)),rnd(a+1.),u.x),u.y);
}
void fragment(){
 vec2 p=pos.xz;
 float tufts=field(p*5.)*.32+field(p*1.1)*.48+field(p*41.)*.20;
 float path=1.-smoothstep(.42,.91,abs(p.y-.36*sin(p.x*1.7))+tufts*.23);
 ALBEDO=mix(mix(vec3(.047,.088,.015),vec3(.32,.44,.087),tufts),vec3(.32,.165,.062),path);
 ROUGHNESS=.93;
}
