shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D grass_tex : source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D loam_tex : source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D cliff_tex : source_color,repeat_enable,filter_linear_mipmap;
varying vec3 p;
varying float slope;
uniform float seam_lift = 0.0;           // metres this stands proud of what lies in the same plane (seams.gd)
void vertex(){
	p=VERTEX;
	slope=NORMAL.y;
	VERTEX += NORMAL * (seam_lift / max(length(mat3(MODEL_MATRIX) * NORMAL), 0.0001));
}
void fragment(){
	vec2 q=p.xz+p.y*vec2(.33,.8);
	float n=texture(grain,q*.006).r;
	float grit=texture(grain,q*.135).r;
	float fine=texture(grain,q*.47).r;
	vec3 grass=mix(vec3(.032,.088,.033),vec3(.36,.45,.105),smoothstep(.22,.84,n));
	vec3 rock=mix(vec3(.064,.062,.05),vec3(.31,.30,.25),grit);
	grass=grass*.65+mix(texture(loam_tex,q*.14).rgb*vec3(.21,.29,.14),texture(grass_tex,q*.16).rgb*vec3(.105,.273,.065),smoothstep(.16,.58,n));
	rock=texture(cliff_tex,q*.066).rgb*vec3(.23,.26,.26);
	vec3 land=mix(rock,grass,smoothstep(.65,.91,slope+n*.14));
	land=mix(vec3(.68,.54,.32),land,smoothstep(1.,6.,p.y+n*2.));
	land=mix(land,vec3(.28,.165,.077),1.-smoothstep(7.,10.,UV.x+grit*2.));
	land=mix(land,vec3(.11,.106,.09)+.055*grit,1.-smoothstep(5.4,5.8,UV.x+n*.5));
	land=mix(land,vec3(.97,.68,.24),1.-smoothstep(.06,.18,abs(UV.x-4.8)));
	ALBEDO=land*(.28+grit*.71+fine*.7+n*.25);
	ROUGHNESS=.84;
}
