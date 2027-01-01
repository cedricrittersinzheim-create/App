shader_type spatial;
render_mode cull_disabled,diffuse_burley;
uniform vec4 fabric_color:source_color=vec4(.7,.5,.1,1.);
uniform int realm=0;
uniform int signal_id=0;
uniform float weather_time=0.;
uniform vec2 wind_dir=vec2(.86,.51);
uniform float wind_strength=.32;
uniform float cloudiness=.16;
uniform float rain=0.;
void vertex(){
 float edge=UV.x;
 float flutter=sin(edge*8.-weather_time*5.8)+.38*sin(edge*15.-weather_time*8.6);
 VERTEX.z+=flutter*.065*edge*wind_strength;
 VERTEX.x-=edge*edge*.017*abs(flutter)*wind_strength;
 VERTEX.y-=edge*(.045*(1.-wind_strength)+.018*cos(edge*4.-weather_time*4.));
}
void fragment(){
 float thread=.95+.05*sin(UV.x*170.)*sin(UV.y*130.);
 float stripe=step(.84,UV.y)+step(UV.y,.13);
 vec3 trim=vec3(.85,.65,.26);
 vec2 q=abs(UV-vec2(.42,.50));
 float emblem=realm==0 ? step(q.x+q.y*.65,.17) : (realm==1 ? step(min(q.x,q.y),.052) : step(abs(UV.y-.5-.1*sin(UV.x*10.)),.068));
 vec3 base=signal_id==2 ? vec3(.82,.055,.025) : (signal_id==1 ? vec3(.94,.49,.035) : fabric_color.rgb);
 base=mix(base,vec3(.98,.89,.64),emblem);
 ALBEDO=mix(base,trim,clamp(stripe,0.,1.))*(1.-rain*.16)*thread;ROUGHNESS=.83;
}
