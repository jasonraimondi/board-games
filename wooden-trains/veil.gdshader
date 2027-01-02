shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled;

// Lies over the floor and the toys and makes them as dark as the night, apart from where lamps shine.

uniform sampler2D light : source_color, filter_linear, repeat_disable;

void fragment() {
	ALBEDO = texture(light, SCREEN_UV).rgb;
}
