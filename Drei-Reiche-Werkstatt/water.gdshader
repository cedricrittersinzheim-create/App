shader_type spatial;
render_mode cull_back,diffuse_burley;
uniform float weather_time=0.;
uniform vec2 wind_dir=vec2(.86,.51);
uniform float wind_strength=.32;
uniform float cloudiness=.16;
uniform float rain=0.;
uniform float wetness=0.;
varying vec3 wpos;
varying vec4 tint;
void vertex(){wpos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;tint=COLOR;}
float hsh(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float surface(vec2 p){
 vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);
 return mix(mix(hsh(i),hsh(i+vec2(1,0)),f.x),mix(hsh(i+vec2(0,1)),hsh(i+vec2(1)),f.x),f.y);
}
void fragment(){
 vec2 p=wpos.xz;
 float time=weather_time;
 vec2 flow=vec2(dot(p,wind_dir)*8.,dot(p,vec2(-wind_dir.y,wind_dir.x))*28.)+time*vec2(.42,.81)*(.2+wind_strength);
 float v=surface(flow)*.48+surface(flow*2.7-time*.65)*.34+surface(flow*4.9)*.18;
 float depth=clamp(tint.a,0.,1.);
 vec3 base=mix(vec3(.108,.214,.145),vec3(.039,.098,.132),smoothstep(.0,.93,depth));
 vec2 cell=floor(p*2.8);
 vec2 local=fract(p*2.8)-vec2(.3+.4*hsh(cell),.3+.4*hsh(cell+17.));
 float phase=fract(time*.9+hsh(cell+43.));
 float ripple=sin((length(local)-phase*.48)*73.)*exp(-abs(length(local)-phase*.48)*48.)*sin(phase*3.14159)*rain;
 ALBEDO=(base*(.63+.69*v)+vec3(.22,.24,.235)*smoothstep(.62,.85,v))*(1.-cloudiness*.23)+ripple*.025;
 float crest=.19+.053*sin(time*1.35+p.x*2.+v*3.);
 float edge=(1.-smoothstep(.018,.086,abs(depth-crest)))*smoothstep(.27,.62,v);
 ALBEDO=mix(ALBEDO,vec3(.68,.81,.76),edge*.56);
 ALBEDO+=vec3(.07,.135,.11)*(1.-smoothstep(.18,.67,depth));
 float shoal=1.-smoothstep(.15,.64,depth);
 float caustic=abs(sin(p.x*6.+v*4.+time*.8)+cos(p.y*7.-v*3.+time*.54));
 ALBEDO+=vec3(.055,.105,.086)*shoal*(1.-smoothstep(.01,.17,caustic))*(1.-cloudiness);
 float shore_crest=sin(depth*51.-time*2.7+v*5.);
 ALBEDO+=vec3(.16,.21,.19)*smoothstep(.76,.99,shore_crest)*shoal*(1.-smoothstep(.09,.31,depth));
 NORMAL_MAP=normalize(vec3((v-.5)*.49,(surface(flow+.25)-.5)*.26,1.))*.5+.5;
 ROUGHNESS=.25+rain*.17;METALLIC=.12;SPECULAR=.43;
}
