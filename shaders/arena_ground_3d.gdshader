shader_type spatial;
// Arena floor: biome-tinted noise ground plus the 2D effect layer (blood decals,
// pickups, slashes, explosions, warnings), which a SubViewport renders around
// the player and this shader lays onto the ground.

uniform vec3 base_color : source_color = vec3(0.22, 0.2, 0.2);
uniform vec3 alt_color : source_color = vec3(0.3, 0.27, 0.25);
uniform vec3 crack_color : source_color = vec3(0.08, 0.06, 0.07);
uniform float tile_size = 2.4;
uniform float tile_amount = 0.6;
uniform int garden = 0;
uniform bool wet = false;
uniform bool canopy = false;
uniform sampler2D overlay : source_color, filter_linear, repeat_disable;
uniform vec2 overlay_center = vec2(0.0);
uniform float overlay_size_m = 73.0;
uniform float overlay_glow = 0.55;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			   mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float n = noise(p * 0.18) * 0.55 + noise(p * 0.9) * 0.3 + noise(p * 4.5) * 0.15;
	vec3 col = mix(base_color, alt_color, smoothstep(0.3, 0.75, n));
	// worn flagstones: offset rows, cracks fade with noise so it never looks like a grid
	vec2 t = p / tile_size;
	t.x += floor(t.y) * 0.5;
	vec2 f = abs(fract(t) - 0.5);
	float edge = smoothstep(0.47, 0.5, max(f.x, f.y));
	float stone = noise(floor(t) * 3.1);
	col *= mix(1.0, 0.82 + stone * 0.3, tile_amount);
	col = mix(col, crack_color, edge * tile_amount * smoothstep(0.25, 0.6, noise(p * 0.4)));

	if (garden != 0) {
		float bank = abs(p.x + 4.7 + 2.6*sin(.28*p.y) + 1.2*sin(.57*p.y));
		float grit = noise(p*9.0);
		float path = abs(p.y + 1.8*sin(p.x*.31) + .21*noise(p*2.0));
		col = mix(col, vec3(.51,.32,.15) * (.77+.38*grit), 1.0-smoothstep(.68,1.3,path+.35*n));
		if (garden == 1) {
			float flow = noise(p*vec2(4.,12.) + vec2(TIME*.8,TIME*2.0));
			vec3 river = mix(vec3(.02,.23,.27),vec3(.11,.62,.56),smoothstep(.0,1.8,bank)+flow*.25);
			river += .32*smoothstep(.73,.92,flow) + .24*smoothstep(1.38,1.67,bank);
			col = mix(col,river,1.-smoothstep(1.54,1.82,bank+.12*grit));
		}
	}
	float puddle = 0.;
	if (wet) {
		puddle = smoothstep(.44,.62,n);
		col *= 1.-.39*puddle;
		col += vec3(.022,.032,.06)*puddle*noise(p*6.+TIME*.9);
	}
	if (canopy) {
		float sun = noise(p*.55+vec2(.17,.08)*TIME)+.4*noise(p*2.1+sin(TIME)*.16);
		col *= mix(.70,1.28,smoothstep(.46,1.04,sun));
	}
	vec2 uv = (p - overlay_center) / overlay_size_m + 0.5;
	vec4 o = vec4(0.0);
	if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) {
		o = texture(overlay, uv);
	}
	ALBEDO = mix(col, o.rgb, clamp(o.a, 0.0, 1.0));
	EMISSION = o.rgb * o.a * overlay_glow;
	ROUGHNESS = mix(0.92-.74*puddle, 0.55, o.a);
	NORMAL_MAP = vec3(0.5 + (noise(p * 6.0) - 0.5) * 0.25, 0.5 + (noise(p * 6.0 + 7.0) - 0.5) * 0.25, 1.0);
}
