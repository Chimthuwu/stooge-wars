shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled;
uniform vec3 light_tint : source_color;
uniform float height = 6.0;
uniform sampler2D grit : repeat_enable, filter_linear_mipmap;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment(){
	vec2 p = world.xz;
	vec2 noise = texture(grit,p*vec2(0.06,0.29)).rg;
	float mask = smoothstep(0.33,0.74,texture(grit,p*0.105).r);
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 source = vec3(MODEL_MATRIX[3].xyz) + vec3(0.,height,0.);
	vec3 ray = normalize(source-world);
	vec3 h = normalize(ray+normalize(cam-world));
	float pool = pow(max(0.0,1.-length(UV-0.5)*2.),2.);
	float shine = pow(max(0.,h.y-abs(noise.r-0.46)*0.03),48.);
	float spread = pow(max(0.,h.y),7.);
	ALBEDO = light_tint * (0.17+mask*0.48+noise.r*0.35);
	ALPHA = min(0.85, pool*(0.28+spread*0.62+shine*2.6)) * smoothstep(0.08, 0.55, cam.y-world.y);
}
