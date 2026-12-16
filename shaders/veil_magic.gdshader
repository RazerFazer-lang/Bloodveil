shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

instance uniform vec4 hue : source_color = vec4(1.0);
instance uniform float life = 0.0;
instance uniform float power = 1.0;
instance uniform float lift = 0.0;

void vertex() {
	float angle = atan(VERTEX.z, VERTEX.x + 0.00001);
	float wave = sin(6.0*angle + life*12.0 + VERTEX.y*2.0);
	VERTEX.y += lift * (wave * .12 * VERTEX.y + life * .22);
}

void fragment() {
	float heat = clamp(UV.x,0.,1.);
	float center = smoothstep(.44,.94,heat);
	vec3 radiance = mix(hue.rgb, vec3(1.,.96,.81),center*.82);
	ALBEDO = radiance * (.92 + heat * 1.75);
	ALPHA = clamp(power * UV.y * (1.-smoothstep(.52,1.,life)),0.,1.);
}
