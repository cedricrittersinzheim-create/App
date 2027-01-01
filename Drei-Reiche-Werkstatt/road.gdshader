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
float noise(vec2 p){vec2 i=floor(p);vec2 f=fract(p);vec2 u=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),u.x),u.y);}
void fragment(){float m=.88+noise(world_pos.xz*8.)*.23+noise(world_pos.xz*24.)*.13;float shade=smoothstep(.3,.72,noise(world_pos.xz*.09-wind_dir*weather_time*.035*wind_strength));float rut=smoothstep(.44,.67,noise(world_pos.xz*2.7+noise(world_pos.xz*9.5)));ALBEDO=mix(vec3(.32,.204,.106),vec3(.157,.092,.047),rut*.88)*m*(1.-shade*cloudiness*.31)*(1.-rain*.24);ROUGHNESS=mix(.96,.50,rain);
 // Rounded limestone curbs on the two outer edges of each road.
 float lane=abs(UV.y-.5)*2.;
 float u=UV.x*7.+.115*sin(UV.x*12.);
 float seed=hash(vec2(floor(u),floor(UV.y+.5)));
 vec2 pebble=vec2(fract(u)-.5,(lane-.868)*3.25);
 float d=length(pebble*vec2(1.,.92+seed*.24));
 float rim=(1.-smoothstep(.42,.52,d))*smoothstep(.64,.76,lane);
 vec3 stone=mix(vec3(.29,.215,.143),vec3(.62,.54,.39),seed);
 stone*=.74+.46*smoothstep(-.36,.27,pebble.x-pebble.y);
 float track=1.-smoothstep(.032,.15,abs(lane-.39+sin(UV.x*4.)*.035));
 ALBEDO*=1.-track*(.13+.14*rain);
 ROUGHNESS=mix(ROUGHNESS,.31,track*rain);
 ALBEDO=mix(ALBEDO,stone*(1.-rain*.18),rim);
}
