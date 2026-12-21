shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	float n=texture(grain,vec2(p.x*.19,p.y*.023+TIME*.39)).r;
	float f=texture(grain,vec2(p.x*.52,p.y*.05+TIME*.7)).r;
	ALBEDO=mix(vec3(.035,.23,.27),vec3(.68,.92,1.),smoothstep(.44,1.46,f+n));
	ROUGHNESS=.32;
}
