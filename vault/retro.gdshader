shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform int flags;
uniform float strength;
void fragment(){
	vec2 px = floor(FRAGCOORD.xy);
	vec2 uv = SCREEN_UV;
	if ((flags & 2)!=0 && strength > 0.5) uv = (floor(px/2.0)*2.0+1.0)*SCREEN_PIXEL_SIZE;
	vec3 base = textureLod(screen, SCREEN_UV,0.0).rgb;
	vec3 col = textureLod(screen, uv,0.0).rgb;
	if ((flags & 4)!=0) col += (fract(dot(px,vec2(0.5,0.75)))-0.375)/24.0;
	if ((flags & 8)!=0) col = round(col*31.0)/31.0;
	if ((flags & 16)!=0) col *= 1.0-0.14*mod(px.y,2.0);
	COLOR = vec4(mix(base,col,strength),1.0);
}
