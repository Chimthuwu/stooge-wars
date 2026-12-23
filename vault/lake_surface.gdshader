shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 water : source_color;
uniform vec3 glimmer : source_color;
uniform vec3 beacon;
uniform float clock;
uniform float strength;
uniform float surge = 0.0;
varying vec3 p;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	VERTEX.y+=sin(p.x*.6+clock)*.04+cos(p.z*.89+clock)*.05;
	VERTEX.y+=surge*(sin(p.x*.17+p.z*.06+clock*1.7)*.3+cos(p.z*.21+clock*1.3)*.24);
}
void fragment(){
	float waves=sin(p.z*6.2+clock*2.+sin(p.x*.92+p.z*1.7))*0.55+sin(p.x*.32+p.z*12.-clock*1.7)*.32+cos(p.z*2.+p.x*.9+clock)*.27;
	vec3 view=normalize(CAMERA_POSITION_WORLD-p);
	vec3 light=normalize(beacon-p);
	float reflection=pow(max(dot(normalize(view+light),normalize(vec3(waves*.08,1.,waves*.36))),0.),95.);
	float shimmer=smoothstep(.67,1.,waves)*(.14+.12*cos(p.x+p.z));
	ALBEDO=water*(.86+.26*waves)+glimmer*(shimmer+reflection*strength*2.);
}
