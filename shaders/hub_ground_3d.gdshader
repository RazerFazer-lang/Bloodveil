shader_type spatial;
// Procedural ground for the 3D fortress village (port of hub_ground.gdshader).
// The layout mask (R = paving, G = packed dirt, rest grass) is painted in the
// 2D layout's pixel space; world metres are converted back to it here.

uniform sampler2D layout_mask : filter_linear, repeat_disable;
uniform vec2 mask_origin = vec2(-1800.0, -1300.0);
uniform vec2 mask_size = vec2(3600.0, 2600.0);
uniform vec2 px_per_m = vec2(64.0, 41.14);
uniform float stone_size = 22.0;
uniform vec3 grass_dark : source_color = vec3(0.20, 0.31, 0.11);
uniform vec3 grass_light : source_color = vec3(0.36, 0.48, 0.18);
uniform vec3 dirt_dark : source_color = vec3(0.32, 0.23, 0.14);
uniform vec3 dirt_light : source_color = vec3(0.48, 0.37, 0.24);
uniform vec3 stone_dark : source_color = vec3(0.38, 0.36, 0.33);
uniform vec3 stone_light : source_color = vec3(0.60, 0.57, 0.51);
uniform vec3 mortar : source_color = vec3(0.16, 0.15, 0.13);

varying vec3 world_vertex;

void vertex() {
	world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
			mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * value_noise(p);
		p = p * 2.03 + vec2(17.1, 9.7);
		a *= 0.5;
	}
	return v;
}

// (distance to the nearest stone edge, stone id, dome height 0..1)
vec3 cobble(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 nearest = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 r = g + 0.15 + 0.7 * hash22(cell + g) - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				nearest = cell + g;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float edge = sqrt(d2) - sqrt(d1);
	return vec3(edge, hash12(nearest), clamp(edge * 4.0, 0.0, 1.0));
}

void fragment() {
	// pattern space: 64 units per metre on both axes, like the 2D art
	vec2 p = world_vertex.xz * 64.0;
	vec2 mask_px = world_vertex.xz * px_per_m;
	vec2 wobble = vec2(fbm(p * 0.02), fbm(p * 0.02 + 31.7)) - 0.5;
	vec4 mask = texture(layout_mask, (mask_px - mask_origin) / mask_size + wobble * (36.0 / mask_size));
	float detail = fbm(p * 0.05);
	float paving = smoothstep(0.42, 0.58, mask.r + (detail - 0.5) * 0.35);
	float dirt = smoothstep(0.4, 0.6, mask.g + (detail - 0.5) * 0.4) * (1.0 - paving);

	float patches = fbm(p * 0.006);
	float blades = value_noise(p * vec2(0.9, 0.35)) * 0.6 + value_noise(p * 0.45) * 0.4;
	vec3 grass = mix(grass_dark, grass_light, clamp(patches * 1.2 - 0.1 + (blades - 0.5) * 0.35, 0.0, 1.0));
	float flower_cell = hash12(floor(p / 7.0));
	if (flower_cell > 0.992) {
		float petal = 1.0 - smoothstep(0.12, 0.22, length(fract(p / 7.0) - 0.5));
		vec3 flower = mix(vec3(0.95, 0.85, 0.3), vec3(0.85, 0.35, 0.6), step(0.996, flower_cell));
		grass = mix(grass, flower, petal * 0.9);
	}

	vec3 ground = mix(dirt_dark, dirt_light, fbm(p * 0.03));
	if (hash12(floor(p / 5.0)) > 0.9) {
		float pebble = 1.0 - smoothstep(0.15, 0.3, length(fract(p / 5.0) - 0.5));
		ground = mix(ground, ground * 1.35, pebble);
	}

	vec3 cb = cobble(p / stone_size);
	vec3 stone = mix(stone_dark, stone_light, cb.y * 0.7 + fbm(p * 0.12) * 0.3);
	float gap = smoothstep(0.04, 0.12, cb.x);
	vec3 paved = mix(mortar, stone, gap);
	paved = mix(paved, grass_dark, (1.0 - gap) * (1.0 - smoothstep(0.55, 0.9, paving)) * 0.6);

	vec3 color = mix(grass, ground, dirt);
	color = mix(color, paved, paving);
	float seam = (1.0 - abs(paving * 2.0 - 1.0)) * 0.12 + (1.0 - abs(dirt * 2.0 - 1.0)) * 0.08;
	ALBEDO = color * (1.0 - seam);

	// height for lighting: domed cobbles, sunken joints, bumpy grass
	float h = mix(mix(blades * 0.4, fbm(p * 0.03) * 0.3, dirt), sqrt(cb.z) * 0.9, paving);
	vec3 n = normalize(vec3(-dFdx(h), -dFdy(h), 0.02));
	NORMAL_MAP = n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = mix(0.95, 0.8, paving);
}
