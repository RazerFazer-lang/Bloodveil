shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,fog_disabled;
uniform vec3 tint : source_color;
uniform bool column;
uniform float strength = 1.;
uniform float rank = 1.;
void vertex(){
	if(column){
		// Upright light sheet with its width always facing the camera.
		vec3 side=normalize(INV_VIEW_MATRIX[0].xyz);
		vec3 pos=MODEL_MATRIX[3].xyz+side*VERTEX.x*length(MODEL_MATRIX[0].xyz);
		pos.y+=VERTEX.y*length(MODEL_MATRIX[1].xyz);
		POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(pos,1.);
	}else{
		POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
	}
}
void fragment(){
	float a=0.;
	float white=0.;
	if(column){
		float x=abs(2.*UV.x-1.);
		float h=1.-UV.y;
		float beam=exp(-x*8.)+.22*exp(-x*3.);
		float strand=abs(x-.24-.09*sin(h*10.+TIME*2.7));
		float dust=0.;
		for(int j=0;j<12;j++){
			float k=float(j);
			float t=fract(TIME*(.31+.019*k)+k*.618);
			vec2 d=vec2(UV.x-.5-.32*sin(k*7.7+t*2.9), (h-t)*3.);
			dust+=exp(-length(d)*84.)*sin(t*3.14159);
		}
		a=(beam+exp(-strand*92.)*.39)*(1.-smoothstep(.05,1.,h))+dust*2.5;
		white=exp(-x*34.)*.65+dust*.4;
	}else{
		vec2 p=UV*2.-1.;
		float r=length(p);
		float angle=atan(p.y,p.x+.00001)+TIME*.65;
		float arc=smoothstep(-.7,-.45,cos(angle*3.));
		a=.41*exp(-r*r*5.)+.72*exp(-abs(r-.67)*96.)*arc;
		if(rank>=3.) a+=exp(-abs(r-.79)*120.)*step(.5,sin(angle*24.))*.63;
		a*=1.-smoothstep(.89,1.,r);
	}
	ALBEDO=mix(tint,vec3(1.),clamp(white,0.,.85))*2.2;
	ALPHA=clamp(a*strength,0.,1.);
}
