shader_type canvas_item;
// Procedural ground for the fortress-village hub.
// A small mask texture says where paving (R) and packed dirt (G) go; everything
// else is grass. Edges are broken up with noise so paths look laid by hand.

uniform sampler2D layout_mask : filter_linear, repeat_disable;
uniform vec2 world_origin = vec2(-1800.0, -1300.0);
uniform vec2 world_size = vec2(3600.0, 2600.0);
uniform float stone_size = 13.0;
uniform vec3 grass_dark : source_color = vec3(0.23, 0.34, 0.13);
uniform vec3 grass_light : source_color = vec3(0.40, 0.52, 0.20);
uniform vec3 dirt_dark : source_color = vec3(0.34, 0.25, 0.15);
uniform vec3 dirt_light : source_color = vec3(0.50, 0.39, 0.25);
uniform vec3 stone_dark : source_color = vec3(0.40, 0.38, 0.35);
uniform vec3 stone_light : source_color = vec3(0.62, 0.59, 0.53);
uniform vec3 mortar : source_color = vec3(0.17, 0.16, 0.14);

varying vec2 world_pos;

void vertex() {
	world_pos = world_origin + UV * world_size;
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

// Returns (distance to the nearest stone edge, stone id, shading term).
vec3 cobble(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 nearest = vec2(0.0);
	vec2 to_center = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = 0.15 + 0.7 * hash22(cell + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				nearest = cell + g;
				to_center = r;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float edge = sqrt(d2) - sqrt(d1);
	// light from the top-left: stones bulge towards the viewer
	float shade = clamp(0.5 + dot(normalize(-to_center + 1e-4), normalize(vec2(-0.6, -0.8))) * 0.5 * clamp(length(to_center) * 1.6, 0.0, 1.0), 0.0, 1.0);
	return vec3(edge, hash12(nearest), shade);
}

void fragment() {
	vec2 p = world_pos;
	vec2 uv = (p - world_origin) / world_size;
	// wobble the mask lookup so path borders are irregular
	vec2 wobble = vec2(fbm(p * 0.02), fbm(p * 0.02 + 31.7)) - 0.5;
	vec4 mask = texture(layout_mask, uv + wobble * (36.0 / world_size));
	float detail = fbm(p * 0.05);
	float paving = smoothstep(0.42, 0.58, mask.r + (detail - 0.5) * 0.35);
	float dirt = smoothstep(0.4, 0.6, mask.g + (detail - 0.5) * 0.4) * (1.0 - paving);

	// grass: large patches, fine blades and the odd flower
	float patches = fbm(p * 0.006);
	float blades = value_noise(p * vec2(0.9, 0.35)) * 0.6 + value_noise(p * 0.45) * 0.4;
	vec3 grass = mix(grass_dark, grass_light, clamp(patches * 1.2 - 0.1 + (blades - 0.5) * 0.35, 0.0, 1.0));
	float flower_cell = hash12(floor(p / 7.0));
	if (flower_cell > 0.992) {
		vec2 fp = fract(p / 7.0) - 0.5;
		float petal = 1.0 - smoothstep(0.12, 0.22, length(fp));
		vec3 flower = mix(vec3(0.95, 0.85, 0.3), vec3(0.85, 0.35, 0.6), step(0.996, flower_cell));
		grass = mix(grass, flower, petal * 0.9);
	}

	// packed dirt with pebbles and ruts
	float dn = fbm(p * 0.03);
	vec3 ground = mix(dirt_dark, dirt_light, dn);
	float pebble_cell = hash12(floor(p / 5.0));
	if (pebble_cell > 0.9) {
		float pebble = 1.0 - smoothstep(0.15, 0.3, length(fract(p / 5.0) - 0.5));
		ground = mix(ground, ground * 1.35, pebble);
	}

	// cobblestones
	vec3 cb = cobble(p / stone_size);
	vec3 stone = mix(stone_dark, stone_light, cb.y * 0.7 + fbm(p * 0.12) * 0.3);
	stone *= 0.78 + cb.z * 0.42;
	float gap = smoothstep(0.04, 0.12, cb.x);
	vec3 paved = mix(mortar + vec3(0.04, 0.05, 0.0) * fbm(p * 0.2), stone, gap);
	// moss creeping into the joints near the grass
	paved = mix(paved, grass_dark, (1.0 - gap) * (1.0 - smoothstep(0.55, 0.9, paving)) * 0.6);

	vec3 color = mix(grass, ground, dirt);
	color = mix(color, paved, paving);
	// soft darkening where materials meet, so edges read as slightly sunken
	float seam = (1.0 - abs(paving * 2.0 - 1.0)) * 0.12 + (1.0 - abs(dirt * 2.0 - 1.0)) * 0.08;
	color *= 1.0 - seam;
	COLOR = vec4(color, 1.0);
}
