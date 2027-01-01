shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE,UV);
	float river = smoothstep(.625,.69,UV.y)*smoothstep(.20,.43,UV.x)*(1.0-smoothstep(.88,.97,UV.x));
	float wave = sin(247.0*UV.y + sin(17.0*UV.x+TIME*.72)*1.8 + TIME*1.25);
	float shine = pow(max(0.,wave),9.) * pow(max(0.,sin(40.*UV.x + 113.*UV.y - TIME*.85)),4.);
	COLOR = vec4(c.rgb+river*shine*vec3(.11,.12,.13),1.);
}
