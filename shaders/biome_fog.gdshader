shader_type canvas_item;

uniform vec4 fog_color : source_color = vec4(0.18, 0.06, 0.14, 0.2);
uniform float speed : hint_range(-0.2, 0.2) = 0.025;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise21(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float value = 0.0;
	float amplitude = 0.5;
	for (int i = 0; i < 4; i++) {
		value += noise21(p) * amplitude;
		p = p * 2.03 + vec2(13.7, 7.1);
		amplitude *= 0.5;
	}
	return value;
}

void fragment() {
	vec2 p = UV * vec2(3.2, 2.2);
	vec2 drift = vec2(TIME * speed, TIME * speed * 0.31);
	float warp_x = fbm(p * 0.67 + drift * 0.4);
	float warp_y = fbm(p * 0.73 - drift * 0.32 + vec2(4.3, 8.1));
	vec2 warped = p + (vec2(warp_x, warp_y) - 0.5) * 1.5;
	float body = fbm(warped + drift);
	float wisps = fbm(UV * vec2(8.0, 5.0) - drift * 1.9);
	float density = smoothstep(0.31, 0.77, body * 0.78 + wisps * 0.22);
	float vertical_falloff = smoothstep(0.0, 0.26, UV.y) * (1.0 - smoothstep(0.82, 1.0, UV.y));
	float broken_edge = 0.82 + wisps * 0.18;
	COLOR = vec4(fog_color.rgb, fog_color.a * density * vertical_falloff * broken_edge);
}
