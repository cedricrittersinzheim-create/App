shader_type spatial;
varying vec3 rock;
void vertex(){
 vec3 p=VERTEX;
 float chip=sin(p.x*8.+p.z*7.)*sin(p.y*5.-p.z*3.);
 VERTEX*=1.+chip*.17;
 VERTEX.y=min(.74,VERTEX.y);
 rock=VERTEX;
}
void fragment(){
 float layer=sin(rock.y*24.+rock.x*9.+sin(rock.z*13.)*.9);
 vec3 stone=mix(vec3(.073,.061,.05),vec3(.29,.25,.20),.51+.16*layer+.21*rock.y);
 ALBEDO=mix(vec3(.064,.087,.024),stone,smoothstep(-.44,.28,rock.y));
 ROUGHNESS=.94;
}
