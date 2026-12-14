shader_type canvas_item;

uniform vec4 col_core : source_color = vec4(1.0, 0.12, 0.24, 1.0);
uniform vec4 col_outer : source_color = vec4(0.32, 0.04, 0.22, 1.0);

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float ang = atan(uv.y, uv.x);
	float swirl = sin(ang * 5.0 - TIME * 4.0 + r * 9.0) * 0.5 + 0.5;
	float rings = sin(r * 18.0 - TIME * 5.0) * 0.5 + 0.5;
	float mask = smoothstep(1.0, 0.25, r);
	vec3 col = mix(col_outer.rgb, col_core.rgb, swirl * 0.65 + rings * 0.35);
	col += vec3(1.0, 0.6, 0.7) * smoothstep(0.35, 0.0, r) * 0.8;
	COLOR = vec4(col, mask * (0.65 + 0.35 * swirl));
}
