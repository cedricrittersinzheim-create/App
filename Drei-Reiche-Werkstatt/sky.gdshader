shader_type sky;
uniform bool volume=false;
uniform float weather_time=0.;
uniform vec2 wind_dir=vec2(.86,.51);
uniform float wind_strength=.32;
uniform float cloudiness=.16;
uniform float daylight=.8;
uniform float warmth=.1;
uniform vec3 sun_direction=vec3(.4,.8,.2);
float rnd(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);vec2 u=f*f*(3.-2.*f);return mix(mix(rnd(i),rnd(i+vec2(1.,0.)),u.x),mix(rnd(i+vec2(0.,1.)),rnd(i+vec2(1.,1.)),u.x),u.y);}
float fbm(vec2 p){return .51*n(p)+.28*n(p*2.08)+.14*n(p*4.2)+.07*n(p*8.3);}
float field(vec3 pos){
 float z=floor(pos.z);
 float f=smoothstep(0.,1.,fract(pos.z));
 return mix(n(pos.xy+z*13.4),n(pos.xy+(z+1.)*13.4),f);
}
void sky(){
 vec3 d=EYEDIR;float h=max(d.y,0.);
 vec3 horizon=mix(vec3(.026,.043,.095),vec3(.70,.82,.91),daylight);
 horizon=mix(horizon,vec3(.93,.50,.29),warmth*.54);
 vec3 zenith=mix(vec3(.007,.013,.043),vec3(.13,.34,.64),daylight);
 vec3 sky=mix(horizon,zenith,pow(h,.48));
 float sun_dot=max(dot(d,normalize(sun_direction)),0.);
 sky+=vec3(1.,.61,.28)*pow(sun_dot,18.)*warmth*.31*(1.-cloudiness*.65);
 sky+=vec3(1.,.92,.74)*smoothstep(.9989,.9995,sun_dot)*daylight*(1.-cloudiness);
 vec2 p=d.xz/max(.11,d.y+.13)*1.55+wind_dir*weather_time*.022*wind_strength;
 vec2 distortion=vec2(fbm(p*.72),fbm(p*.78+21.));
 p+=distortion*.44;
 float form=fbm(p);
 float coverage=.68-cloudiness*.37;
 float cloud=smoothstep(coverage,coverage+.14,form)*smoothstep(0.,.10,h);
 float bright=clamp(.65+(form-fbm(p+vec2(.08,.14)))*2.,.28,1.);
 vec3 shadow=mix(vec3(.035,.05,.083),vec3(.53,.60,.68),daylight);
 vec3 lit=mix(vec3(.09,.12,.19),vec3(.98,.97,.91),daylight);
 lit=mix(lit,vec3(.75,.49,.35),warmth*.48);
 vec3 cc=mix(shadow,lit,bright*(1.-cloudiness*.56));
 if(volume && h>.02){
  float transmission=1.;
  vec3 radiance=vec3(0.);
  for(int i=0;i<8;i++){
   float y=(float(i)+.5)/8.;
   vec3 q=vec3(p+d.xz*y*.52,y*1.6);
   float mass=field(q)+field(q*2.7)*.29-coverage-.56*abs(y-.5);
   float opacity=1.-exp(-max(0.,mass)*1.6);
   float sunlit=clamp(.65+1.6*(field(q)-field(q+sun_direction.xzy*.23)),.05,1.);
   radiance+=transmission*opacity*mix(shadow,lit,sunlit);
   transmission*=1.-opacity;
  }
  sky=mix(sky,sky*transmission+radiance,smoothstep(.02,.2,h));
  cloud=0.;
 }
 COLOR=mix(sky,cc,cloud);
 if(!AT_CUBEMAP_PASS){
  vec3 haze=mix(vec3(.79,.85,.91),vec3(.98,.985,.99),form);
  COLOR=mix(haze,COLOR,smoothstep(.025,.16,h));
 }
}
