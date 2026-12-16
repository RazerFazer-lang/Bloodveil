shader_type spatial;
render_mode cull_disabled;
uniform vec4 tint : source_color;
uniform bool tree;
uniform float seconds;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	float bend = tree ? .19*smoothstep(1.1,5.6,p.y) : .093*smoothstep(.04,.52,p.y);
	float gust = sin(p.x*.62+p.z*.42-seconds*2.15);
	float flutter = sin(p.z*1.72-seconds*3.86);
	VERTEX.xz += vec2(gust+.22*flutter,.27*flutter) * bend;
}
void fragment() {
	ALBEDO = tint.rgb;
	ROUGHNESS = .78;
}
