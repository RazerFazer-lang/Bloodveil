shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform vec4 shadow_tint : source_color;
uniform vec4 light_tint : source_color;
uniform float gain;
uniform float coverage;
uniform int motion;
uniform float seconds;
uniform vec2 focus;
uniform float arena;
uniform float density_scale;
varying float weight;

mat2 turn(float a) {
	return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
}
float pulse(float t) {
	return smoothstep(0.,.11,t)*(1.-smoothstep(.75,1.,t));
}
float river(float z) {
	return -4.7 - 2.6*sin(.28*z) - 1.2*sin(.57*z);
}
void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	float speed = .68+.65*seed.x;
	float t = seconds*speed;
	float a = seed.y*6.283185;
	float phase = a+t;
	float k = fract(seed.z+t*.14);
	vec3 v = VERTEX * density_scale * (.68+.64*seed.w);
	// A repeating world-space field follows the player without rotating with the camera.
	vec2 p = MODEL_MATRIX[3].xz;
	float h = .056;
	float fade = 1.;
	if (motion == 0) { // tumbling leaves / petals
		h += 7.*(1.-k);
		p += vec2(t*.67+sin(phase),.9*cos(phase*.82));
		v.xy = turn(sin(phase*2.)*1.22)*v.xy;
		v.xz = turn(a+t*1.9)*v.xz;
		fade = pulse(k);
	} else if (motion == 1) { // drifting fireflies
		p += vec2(.85*sin(phase),.52*cos(phase*1.37));
		h += .3+seed.z*2.7+.26*sin(t*1.46+a);
		fade = .15+.85*pow(.5+.5*cos(t*2.48+a),2.);
	} else if (motion == 2) { // sun shafts
		p += vec2(.6*sin(phase*.45),0.);
		fade = .66+.31*sin(phase*.53);
	} else if (motion == 3) { // wings hinged at body
		p += vec2(t*.88+sin(a+t*.8),1.37*cos(phase*.89));
		v.y += abs(v.x)*sin(phase*29.)*.99;
		v.x *= .74+.26*cos(phase*29.);
		v.xz = turn(1.57-.92*sin(phase*.89))*v.xz;
		h += .75+seed.z+.27*sin(phase*3.1);
	} else if (motion == 4) { // floating seeds
		h += 1.6+sin(phase*1.5)*.51+seed.w*1.1;
		p += vec2(t*1.4,.74*sin(phase));
		v.xy = turn(.6*sin(phase))*v.xy;
		v.xz = turn(phase)*v.xz;
	} else if (motion == 5) { // will-o'-the-wisps
		h += .24+.22*sin(phase*1.8);
		v.xz = turn(phase*2.+v.y*sin(t*4.))*v.xz;
		p += vec2(sin(phase),.55*cos(phase));
		fade = .74+.24*sin(t*4.+a);
	} else if (motion == 6) { // layered ground fog
		v.y += .10*sin(v.x*1.6+t+a);
		v.xz = turn(a*.23)*v.xz;
		p += vec2(.4*t,.3*cos(phase*.7));
		fade = .66+.33*sin(phase*.6);
	} else if (motion == 7) { // ravens
		h += 3.2+seed.w*2.+sin(phase*.72)*.44;
		p += vec2(t*3.,1.4*sin(phase*.72));
		v.y += abs(v.x)*sin(phase*8.)*.7;
		v.xz = turn(1.57+.34*cos(phase*.72))*v.xz;
	} else if (motion == 8) { // rose-window light
		v.xz = turn(a)*v.xz;
		fade = .79+.19*sin(phase*.55);
	} else if (motion == 9) { // embers rise in a spiral
		h += k*5.6;
		p += vec2(k*1.4+.36*sin(phase*2.),.53*cos(phase));
		v.xy = turn(.43*sin(phase*2.))*v.xy;
		fade = pulse(k);
	} else if (motion == 10) { // vents
		v.xz = turn(a)*v.xz;
		fade = .62+.21*sin(phase*2.)+.15*sin(t*4.+a);
	} else if (motion >= 11 && motion <= 13) {
		// All three passes share seeds and a landing point.
		float r = fract(seed.z+seconds*1.23);
		p += floor(seed.z+seconds*1.23)*vec2(3.21,1.77);
		if (motion == 11) {
			h += max(0.,.58-r)*18.;
			p += vec2(.21,-.14)*h;
			fade = 1.-smoothstep(.55,.58,r);
		} else {
			float s = clamp((r-.58)/.42,0.,1.);
			v *= .12+.88*sqrt(s);
			fade = pulse(s);
			if (motion == 12) fade *= 1.-smoothstep(.24,.57,s);
		}
	}
	p = mod(p-focus+30.,60.)-30.;
	float border = max(abs(p.x),abs(p.y));
	p += focus;
	if (motion == 14 || motion == 15) {
		float z = mod(MODEL_MATRIX[3].z-t*.58-focus.y+30.,60.)-30.;
		border=abs(z);
		z+=focus.y;
		p=vec2(river(z)+.81*sin(a+t*.39),z);
		if (motion == 14) {
			v.x += .093*pow(smoothstep(-.04,.46,v.z),2.)*sin(t*8.+v.z*9.);
			v.xz = turn(atan(.728*cos(.28*z)+.684*cos(.57*z)+.53*cos(a+t*.39)))*v.xz;
		} else {
			v *= .14+.86*k;
			fade = pulse(k);
		}
	}
	weight = fade*(1.-smoothstep(24.,30.,border));
	weight *= 1.-smoothstep(arena,arena+2.,max(abs(p.x),abs(p.y)));
	weight *= mix(.26,1.,smoothstep(.65,2.4,length(p-focus)));
	// Fade nearby foreground objects as the camera zooms in.
	weight *= smoothstep(1.8,5.2,distance(CAMERA_POSITION_WORLD,vec3(p.x,h,p.y)));
	VERTEX = v+vec3(p.x,h,p.y)-MODEL_MATRIX[3].xyz;
}
void fragment() {
	ALBEDO = mix(shadow_tint.rgb,light_tint.rgb,UV.x) * gain;
	vec2 screen = (SCREEN_UV-.5)*vec2(VIEWPORT_SIZE.x/VIEWPORT_SIZE.y,1.);
	float clearance = smoothstep(.055,.24,length(screen));
	float alpha = clamp(UV.y*weight*coverage,0.,1.);
	if (motion == 2 || motion == 6) alpha *= .22+.78*clearance;
	else alpha *= .44+.56*clearance;
	ALPHA = alpha;
}
