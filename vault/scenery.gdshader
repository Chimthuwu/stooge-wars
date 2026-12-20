shader_type spatial;
uniform bool snap;
uniform bool affine;
uniform sampler2D tex : source_color, hint_default_white, repeat_enable;
uniform vec4 tint : source_color;
varying vec3 scaled;
void vertex(){
	vec4 p = PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.0);
	float w = max(p.w,0.001);
	if (snap && p.w>0.1) p.xy = mix(p.xy,round(p.xy/w*VIEWPORT_SIZE)*w/VIEWPORT_SIZE,0.65);
	POSITION = p;
	scaled = vec3(UV,1.0)*w;
}
void fragment(){
	vec2 delta = scaled.xy/max(scaled.z,0.001)-UV;
	ALBEDO = tint.rgb*texture(tex, UV+(affine ? clamp(delta*0.12,vec2(-0.03),vec2(0.03)) : vec2(0.0))).rgb;
}
