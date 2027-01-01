shader_type spatial;
render_mode cull_disabled,diffuse_burley;
uniform float weather_time=0.;
uniform vec2 wind_dir=vec2(.86,.51);
uniform float wind_strength=.32;
uniform float cloudiness=.16;
uniform float rain=0.;
uniform bool winter=false;
uniform float layer=0.;
varying vec4 tint;
varying vec3 leaf;
void vertex(){
 vec3 q=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float gust=.65+.35*sin(weather_time*.7+(q.x*wind_dir.x+q.z*wind_dir.y)*.19);
 float sway=(sin(weather_time*1.35+q.x*.47+q.z*.31)*.031+sin(weather_time*2.6+q.z*.8)*.013)*gust;
 vec3 offset=vec3(wind_dir.x,0.,wind_dir.y)*sway*wind_strength*(.08+clamp(VERTEX.y,0.,1.8)*.72)*(.50+layer*.6);
 VERTEX += inverse(mat3(MODEL_MATRIX))*offset;
 tint=COLOR;leaf=VERTEX;
}
void fragment(){float detail=sin(leaf.x*58.+sin(leaf.y*83.)+leaf.z*14.)*sin(leaf.z*61.+leaf.y*52.+sin(leaf.x*67.));
 float light=mix(.54,.91,smoothstep(.18,1.8,leaf.y));
 ALBEDO=tint.rgb*(1.-rain*.13-cloudiness*.09)*(layer>.5?light:.8)*vec3(.89,.82,.67)*(1.+detail*.19);
 if(winter){float cap=smoothstep(.09,.69,dot(NORMAL,VIEW_MATRIX[1].xyz)+detail*.22);ALBEDO=mix(ALBEDO,vec3(.50,.55,.63),cap*.84);}
 ROUGHNESS=mix(.78,.52,rain);
 SPECULAR=0.35;
 BACKLIGHT=vec3(0.28,0.34,0.14)*(1.-cloudiness*.55);}
