shader_type spatial;
render_mode unshaded;
uniform float clock;
uniform int station;
float hash(vec2 p){
	return fract(sin(dot(p,vec2(13.32,78.41)))*42567.815);
}
void fragment(){
	vec2 p = UV*2.-1.;
	p.x*=1.45;
	float t = clock-float(station)*1.6;
	float noise = hash(floor(UV*vec2(128.,88.))+floor(t*12.));
	float scan = .8+.2*sin(UV.y*290.);
	float band = smoothstep(.8,1.,cos(UV.y*4.+t*1.6));
	float mask = smoothstep(.1,.26,min(1.-abs(p.y),1.45-abs(p.x)));
	float awake = smoothstep(0.,1.,sin((t-18.)*.10472));
	vec3 col = vec3(.17,.49,.55)*(.28+.34*noise+.28*band);
	float lens = abs(p.y)+.43*p.x*p.x;
	float pupil = length(vec2((p.x-.33*sin(t*.82))*2.3,p.y));
	vec3 eye = mix(vec3(.01),vec3(.94,.28,.13),smoothstep(.23,.3,pupil));
	eye = mix(eye,vec3(1.,.68,.45),smoothstep(.46,.48,length(p)));
	col = mix(col,eye,awake*(1.-smoothstep(.64,.68,lens)));
	ALBEDO = col*mask*scan;
}
