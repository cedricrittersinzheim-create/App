shader_type spatial;
varying vec3 position;
void vertex(){position=VERTEX;}
float hash(vec2 p){return fract(sin(dot(p,vec2(123.2,74.11)))*47329.18);}
float ripple(vec2 p){
 vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}
void fragment(){
 vec2 p=position.xz;
 vec2 flow=p*vec2(3.8,13.)+vec2(TIME*.22,-TIME*1.35);
 float v=ripple(flow)*.48+ripple(flow*2.6+TIME*.75)*.32+ripple(flow*5.2)*.2;
 float bank=smoothstep(1.3,3.,abs(p.x+(v-.5)*1.5));
 float shade=smoothstep(.15,1.35,abs(p.y+v*.45));
 ALBEDO=(mix(vec3(.029,.092,.146),vec3(.061,.099,.042),bank)*(.56+v*.81)+vec3(.22,.25,.27)*smoothstep(.59,.87,v))*(.48+.52*shade);
 NORMAL_MAP=normalize(vec3((v-.5)*.8,(ripple(flow+vec2(.4,.1))-.5)*.47,1.))*.5+.5;
 ROUGHNESS=.26; METALLIC=.19;
}
