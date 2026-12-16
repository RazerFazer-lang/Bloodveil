shader_type spatial;
// Instanced arena enemies (blender/export_enemies_glb.py bakes the data):
//   COLOR rgb = base colour, a = metallic
//   UV.x = pivot A, UV.y = 1 - emission/4          (glTF flips V)
//   UV2.x = swing group, UV2.y = 1 - pivot height
// INSTANCE_CUSTOM: x = walk phase (radians), y = hit flash, z = attack 0..1, w = look
//   look: 0 normal, 1 elite, 2 frozen, 3 mini-boss, 4 boss

uniform float stride_deg = 34.0;
uniform float wing_deg = 46.0;

varying vec3 v_albedo;
varying float v_metal;
varying float v_emit;
varying float v_flash;
varying float v_look;

vec3 rot_x(vec3 v, float a) {
	float c = cos(a), s = sin(a);
	return vec3(v.x, v.y * c - v.z * s, v.y * s + v.z * c);
}

vec3 rot_z(vec3 v, float a) {
	float c = cos(a), s = sin(a);
	return vec3(v.x * c + v.y * s, -v.x * s + v.y * c, v.z);
}

void vertex() {
	float group = floor(UV2.x + 0.5);
	float pivot_a = UV.x;
	float pivot_h = 1.0 - UV2.y;
	float phase = INSTANCE_CUSTOM.x;
	float attack = INSTANCE_CUSTOM.z;
	if (group == 1.0 || group == 2.0) {
		float sgn = group == 1.0 ? 1.0 : -1.0;
		float a = radians(stride_deg) * sin(phase) * sgn;
		// arms (pivot above the hips) lift forward on attack
		if (pivot_h > 1.0) {
			a = mix(a * 0.7, radians(-95.0) * (0.6 + 0.4 * sgn), attack);
		}
		vec3 pivot = vec3(0.0, pivot_h, pivot_a);
		VERTEX = rot_x(VERTEX - pivot, a) + pivot;
		NORMAL = rot_x(NORMAL, a);
	} else if (group >= 3.0) {
		float sgn = group == 3.0 ? 1.0 : -1.0;
		float a = radians(wing_deg) * sin(phase) * sgn;
		vec3 pivot = vec3(pivot_a, pivot_h, 0.0);
		VERTEX = rot_z(VERTEX - pivot, a) + pivot;
		NORMAL = rot_z(NORMAL, a);
	}
	v_albedo = COLOR.rgb;
	v_metal = COLOR.a;
	v_emit = (1.0 - UV.y) * 4.0;
	v_flash = INSTANCE_CUSTOM.y;
	v_look = INSTANCE_CUSTOM.w;
}

void fragment() {
	vec3 col = v_albedo;
	vec3 glow = col * v_emit * 1.4;
	if (v_look > 0.5 && v_look < 1.5) {          // elite: crimson rim
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
		glow += vec3(1.0, 0.08, 0.15) * rim * 1.6;
	} else if (v_look > 1.5 && v_look < 2.5) {   // frozen
		col = mix(col, vec3(0.55, 0.8, 1.0), 0.55);
		glow += vec3(0.1, 0.3, 0.5) * 0.4;
	} else if (v_look > 2.5) {                   // bosses: blood-red armour sheen
		col *= vec3(1.25, 0.7, 0.75);
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		glow += vec3(1.0, 0.1, 0.12) * rim * 1.2;
	}
	ALBEDO = mix(col, vec3(1.0), v_flash);
	METALLIC = v_metal;
	ROUGHNESS = mix(0.62, 0.3, v_metal);
	EMISSION = glow + vec3(1.0, 0.9, 0.9) * v_flash * 0.8;
}
