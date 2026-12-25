shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 water : source_color;
uniform vec3 glimmer : source_color;
uniform vec3 beacon;
uniform float clock;
uniform float strength;
uniform float surge = 0.0;
// The sky the water gives back. horizon/horizon.gd sets these from the map's own sky four times a second;
// sky_amount stays 0 (the water exactly as before) where no horizon is attached.
uniform vec3 sky_zenith = vec3(0.2, 0.3, 0.5);
uniform vec3 sky_horizon = vec3(0.6, 0.62, 0.66);
uniform vec3 sky_sun_dir = vec3(0.3, 0.6, 0.2);
uniform vec3 sky_sun = vec3(1.0, 0.9, 0.8);
uniform float sky_amount = 0.0;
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
	vec3 col=water*(.86+.26*waves)+glimmer*(shimmer+reflection*strength*2.);
	if (sky_amount > 0.001) {
		vec3 nrm=normalize(vec3(waves*.05,1.,waves*.14));
		vec3 r=reflect(-view,nrm);
		float fres=0.04+0.96*pow(1.0-max(dot(view,nrm),0.0),5.0);
		vec3 sky=mix(sky_horizon,sky_zenith,smoothstep(0.0,0.6,r.y));
		float sun=pow(max(dot(r,normalize(sky_sun_dir)),0.0),260.0);
		col=mix(col,sky,clamp(0.12+fres*1.3,0.0,0.72)*sky_amount)+sky_sun*sun*sky_amount*1.2;
	}
	ALBEDO=col;
}
