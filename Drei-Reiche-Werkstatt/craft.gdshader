shader_type spatial;
render_mode cull_disabled,diffuse_burley;
uniform vec4 pigment:source_color;
uniform int kind;
uniform float surface_roughness = 0.86;
uniform float metal_fraction = 0.0;
uniform float reflectance = 0.42;
uniform float relief_strength = 0.0;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
varying vec3 local;
varying vec3 facing;
void vertex(){local=VERTEX;facing=NORMAL;}
float hash(vec2 p){return fract(sin(dot(p,vec2(41.83,75.61)))*43758.54);}
void fragment(){
 vec3 n=abs(facing);
 vec2 p=n.y>.89?local.xz:vec2(n.x>n.z?local.z:local.x,local.y);
 float grain=hash(floor(p*68.));
 float tone=.87+.14*grain;
 float scale=clamp(1.-length(fwidth(p))*5.,0.,1.);
 if(kind==1 || kind==2){
  vec2 uv=p*(kind==1?vec2(3.2,5.1):vec2(1.7,3.8));
  uv.x+=mod(floor(uv.y),2.)*.5;
  vec2 q=fract(uv);
  float tile=hash(floor(uv));
  float seam=smoothstep(.01,.08,min(min(q.x,1.-q.x),q.y));
  float ridge=kind==1?.76+.36*q.y:1.;
  tone*=mix(1.,(.76+tile*.46)*ridge*(.53+.47*seam),scale);
 }else if(kind==3){
  float fiber=sin(p.x*71.+sin(p.y*8.)+p.y*2.);
  tone*=.88+.12*fiber*scale;
 }
 tone*=mix(.67,1.,smoothstep(.0,.8,local.y));
 ALBEDO=pigment.rgb*tone;
 ROUGHNESS=surface_roughness;
 METALLIC=metal_fraction;
 SPECULAR=reflectance;
 // Projected UVs need a local tangent frame even for unwrapped imported meshes.
 if(relief_strength>0.){
  vec2 uv=p*(kind==1?vec2(.8,1.275):vec2(.425,.95));
  vec3 r=texture(relief,uv).rgb*2.-1.;
  vec3 a=cross(dFdy(VERTEX),NORMAL);
  vec3 b=cross(NORMAL,dFdx(VERTEX));
  vec3 t=a*dFdx(uv.x)+b*dFdy(uv.x);
  vec3 v=a*dFdx(uv.y)+b*dFdy(uv.y);
  float k=inversesqrt(max(max(dot(t,t),dot(v,v)),1e-10));
  NORMAL=normalize(NORMAL+(t*r.x+v*r.y)*k*relief_strength);
 }
 if(kind==4){EMISSION=vec3(.32,.147,.036);}
}
