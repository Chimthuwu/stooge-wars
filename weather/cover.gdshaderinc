// The height of whatever is highest over each spot of the map. Anything well below it is indoors or
// under a roof, so no rain falls there and nothing there gets wet.
uniform sampler2D cover_map : filter_nearest, repeat_disable;
uniform vec2 cover_origin;
uniform vec2 cover_span;
float cover_at(vec2 xz) {
	return texture(cover_map, (xz - cover_origin) / cover_span).r;
}
