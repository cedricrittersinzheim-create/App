shader_type spatial;
render_mode cull_back, diffuse_burley;
uniform bool winter=false;
uniform bool build_grid=false;
uniform int realm=0;
uniform float weather_time=0.;
uniform vec2 wind_dir=vec2(.86,.51);
uniform float wind_strength=.32;
uniform float cloudiness=.16;
uniform float rain=0.;
uniform float wetness=0.;
varying vec3 world_pos;
varying float grade;
varying vec4 tint;
void vertex(){ world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; tint=COLOR; grade=1.-abs(NORMAL.y); }
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p);vec2 f=fract(p);vec2 u=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),u.x),u.y);}
void fragment(){
 vec2 p=world_pos.xz;
 float field=noise(p*.40+noise(p*.9)*1.2);
 float moss=smoothstep(.35,.68,field)*.15;
 float mottling=(noise(p*.72)-.5)*.30+(noise(p*6.4)-.5)*.22+(noise(p*23.)-.5)*.11;
 float fog_factor=smoothstep(.15,.35,tint.g)*tint.a;
 float shade=smoothstep(.3,.72,noise(p*.09-wind_dir*weather_time*.035*wind_strength));
 ALBEDO=mix(tint.rgb,tint.rgb*vec3(.85,1.05,.74),moss*fog_factor)*(1.0+mottling*fog_factor)*(1.-shade*cloudiness*.31)*(1.-wetness*.21);
 float puddle= smoothstep(.60,.78,noise(p*2.3))*wetness*wetness;
 ROUGHNESS=mix(.96,.47,wetness); 
 SPECULAR=.20+puddle*.35;
 float grass=smoothstep(.03,.13,tint.g-tint.r)*fog_factor;
 float fleck=noise(p*13.)*.28+noise(p*3.5)*.4+noise(p*.7)*.32;
 vec3 dry=realm==2 ? vec3(.53,.299,.117) : (realm==1 ? vec3(.23,.177,.10) : vec3(.29,.215,.085));
 vec3 meadow=realm==2 ? vec3(.372,.213,.071) : (realm==1 ? vec3(.078,.124,.065) : vec3(.139,.281,.054));
 float patch=smoothstep(.28,.65,field*.46+fleck*.54+.045);
 float lush=smoothstep(.29,.77,noise(p*.27+fleck*.45));
 meadow*=mix(vec3(1.19,1.1,.94),vec3(.61,.86,.75),lush);
 dry*=mix(.85,1.14,field);
 vec3 turf=mix(dry,meadow,patch)*( .73+fleck*.49+mottling*.43);
 vec3 soil=mix(vec3(.26,.205,.15),vec3(.13,.116,.107),fleck);
 ALBEDO=mix(ALBEDO,mix(soil,turf,grass)*(1.-wetness*.21)*(1.-shade*cloudiness*.31),fog_factor*.88);
 float closeup=1.-smoothstep(.007,.032,length(fwidth(p)));
 float crags=noise(p*4.8+noise(p*2.7));
 float cliff=smoothstep(.085,.30,grade+.065*(crags-.5));
 float layer=sin(world_pos.y*37.+noise(p*3.)*5.);
 vec3 shale=mix(vec3(.145,.119,.096),vec3(.40,.352,.285),clamp(.12+.79*crags+.035*layer,0.,1.));
 float sand=1.-smoothstep(-.04,.18,world_pos.y+.047*(crags-.5));
 vec3 beach=mix(vec3(.156,.109,.063),vec3(.41,.309,.162),fleck);
 ALBEDO=mix(ALBEDO,beach,sand*.56*fog_factor);
 ALBEDO=mix(ALBEDO,shale,cliff*fog_factor);
 float grit=noise(p*64.);
 float blades=noise(vec2(p.x*46.,p.y*17.)+crags*4.);
 ALBEDO*=1.+closeup*fog_factor*((grit-.5)*.24+(blades-.5)*.22);
 float nx=noise((p+vec2(.04,0.))*24.)-noise((p-vec2(.04,0.))*24.);
 float nz=noise((p+vec2(0.,.04))*24.)-noise((p-vec2(0.,.04))*24.);
 NORMAL_MAP=normalize(vec3(nx*1.35+(grit-.5)*.28,nz*1.35+(blades-.5)*.28,2.6))*.5+.5;
 NORMAL_MAP_DEPTH=mix(.55,.95,closeup)*fog_factor;
 ROUGHNESS=mix(mix(.86,.74,cliff),0.32,clamp(wetness*.75+puddle*.65,0.,1.));
 SPECULAR=mix(.36,.52,clamp(wetness+cliff*.4,0.,1.));
 ALBEDO*=1.-puddle*.12;
 if(winter){
  float cover=smoothstep(.22,.62,.35*field+.5*fleck+.22*noise(p*1.6)-grade*.45);
  vec3 snow=mix(vec3(.21,.245,.274),vec3(.52,.56,.63),cover);
  ALBEDO=mix(ALBEDO,snow*(.89+grit*.13),(.28+.63*cover)*tint.a);
  ROUGHNESS=.89;
 }
 if(build_grid){
  float r=p.y/0.8660254;
  float q=p.x-r*.5;
  vec3 axes=vec3(q,r,q+r);
  vec3 lines=abs(fract(axes+.5)-.5)/max(fwidth(axes),vec3(.0001));
  float rule=1.-smoothstep(.38,1.28,min(lines.x,min(lines.y,lines.z)));
  ALBEDO=mix(ALBEDO,vec3(.92,.83,.56),rule*.16*fog_factor);
 }
 // Retain diffuse relief below a thin, drifting grey-white veil.
 if(tint.a<1.0){
  vec2 drift=wind_dir*weather_time*(.025+.055*wind_strength);
  float veil=noise(p*.25-drift);
  float clouds=.62*veil+.28*noise(p*.61+drift*.64)+.10*field;
  float mist=1.-smoothstep(.06,.98,tint.a+(clouds-.5)*tint.a*(1.-tint.a)*1.6);
  mist*=mix(.34,.55,smoothstep(.12,.88,clouds));
  vec3 pearl=vec3(.85,.865,.87);
  ALBEDO*=1.-mist;
  SPECULAR*=1.-mist;
  EMISSION=pearl*mist;
 }
}
