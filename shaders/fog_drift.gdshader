shader_type canvas_item;

uniform vec4 fog_color : source_color = vec4(0.18, 0.06, 0.14, 0.32);
uniform float speed : hint_range(0.01, 1.0) = 0.06;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 uv1 = UV * 3.5 + vec2(TIME * speed, TIME * speed * 0.3);
	vec2 uv2 = UV * 6.0 - vec2(TIME * speed * 0.7, -TIME * speed * 0.2);
	float n = noise(uv1) * 0.65 + noise(uv2) * 0.35;
	float edge = smoothstep(0.0, 0.45, UV.y) * smoothstep(1.0, 0.75, UV.y);
	COLOR = vec4(fog_color.rgb, fog_color.a * n * edge);
}
