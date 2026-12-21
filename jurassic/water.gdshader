shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec2 q=p.xz*vec2(.02,.06);
	float n=texture(grain,q+TIME*.014).r;
	float r=texture(grain,q.yx*2.-TIME*.021).r;
	float crest=smoothstep(1.34,1.63,r+n);
	vec3 c=mix(vec3(.009,.125,.19),vec3(.04,.44,.36),texture(grain,p.xz*.004).r);
	ALBEDO=mix(c,vec3(.8,.98,1.),crest);
	NORMAL=normalize(NORMAL+vec3(n-.5,r-.5,0.)*.37);
	ROUGHNESS=.21;
	METALLIC=.27;
}
