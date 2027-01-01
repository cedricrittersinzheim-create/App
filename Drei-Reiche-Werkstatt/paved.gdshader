shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform float weather_time=0.;
uniform vec2 wind_dir=vec2(.86,.51);
uniform float wind_strength=.32;
uniform float cloudiness=.16;
uniform float rain=0.;
varying vec3 world_pos;
void vertex(){world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
void fragment(){
 vec2 p=world_pos.xz*9.0;
 p.x+=mod(floor(p.y),2.0)*.5;
 vec2 f=fract(p);
 float grout=1.-smoothstep(.035,.12,min(min(f.x,1.-f.x),min(f.y,1.-f.y)));
 float v=.83+hash(floor(p))*.34;
 ALBEDO=mix(vec3(.225,.195,.162)*v,vec3(.086,.068,.052),grout);
 float shade=smoothstep(.3,.72,hash(floor(world_pos.xz*.09-wind_dir*weather_time*.035*wind_strength)));
 ALBEDO*= (1.-shade*cloudiness*.31)*(1.-rain*.24);
 ROUGHNESS=mix(.92,.5,rain);

 // Rounded limestone curbs on the two outer edges of each road.
 float lane=abs(UV.y-.5)*2.;
 float u=UV.x*8.;
 float seed=hash(vec2(floor(u),floor(UV.y+.5)));
 vec2 pebble=vec2(fract(u)-.5,(lane-.868)*3.25);
 float d=length(pebble*vec2(1.,.92+seed*.24));
 float rim=(1.-smoothstep(.42,.52,d))*smoothstep(.64,.76,lane);
 vec3 stone=mix(vec3(.29,.215,.143),vec3(.62,.54,.39),seed);
 stone*=.74+.46*smoothstep(-.36,.27,pebble.x-pebble.y);
 ALBEDO=mix(ALBEDO,stone*(1.-rain*.18),rim);
}
