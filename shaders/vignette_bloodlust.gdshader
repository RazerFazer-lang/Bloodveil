shader_type canvas_item;

uniform float vignette_strength : hint_range(0.0, 1.5) = 0.55;
uniform float bloodlust_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float low_hp_intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv) * 1.414;
	float vig = smoothstep(0.45, 1.15, dist) * vignette_strength;
	float pulse = 0.75 + 0.25 * sin(TIME * 7.0);
	float red_edge = smoothstep(0.5, 1.15, dist) * max(bloodlust_intensity * 0.65, low_hp_intensity * 0.85) * pulse;
	vec3 col = mix(vec3(0.02, 0.01, 0.03), vec3(0.75, 0.02, 0.1), clamp(red_edge * 1.5, 0.0, 1.0));
	float alpha = clamp(vig + red_edge, 0.0, 0.88);
	COLOR = vec4(col, alpha);
}
