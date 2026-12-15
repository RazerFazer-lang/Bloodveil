shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Swirling portal inside the gate arch. UV (0,0) top-left; the quad is cut to
// the arch shape: straight jambs below, semicircle on top.

uniform vec3 col_core : source_color = vec3(0.95, 0.5, 1.0);
uniform vec3 col_outer : source_color = vec3(0.35, 0.08, 0.7);
uniform float arch_split = 0.37;   // UV.y where the semicircle starts (from top)
uniform float strength = 1.6;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void fragment() {
	vec2 uv = UV;
	// arch mask
	if (uv.y < arch_split) {
		vec2 d = vec2((uv.x - 0.5) * 2.0, (uv.y - arch_split) / arch_split);
		if (length(d) > 1.0) discard;
	}
	vec2 c = vec2(uv.x - 0.5, (uv.y - 0.55) * 1.3);
	float r = length(c);
	float a = atan(c.y, c.x);
	float t = TIME * 0.9;
	float swirl = noise(vec2(a * 3.0 + r * 9.0 - t * 2.0, r * 6.0 - t));
	swirl += 0.5 * noise(vec2(a * 6.0 - r * 14.0 + t * 3.0, r * 10.0));
	float glow = smoothstep(0.75, 0.0, r);
	vec3 col = mix(col_outer, col_core, clamp(swirl * glow * 1.4, 0.0, 1.0));
	float edge = smoothstep(0.0, 0.08, min(uv.x, 1.0 - uv.x)) * smoothstep(0.0, 0.05, 1.0 - uv.y);
	ALBEDO = col * (0.35 + swirl * 0.9) * strength * edge;
}
