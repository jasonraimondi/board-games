shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;

// Windows and lamps, drawn over the night.

uniform float night = 0.0;

void vertex() {
	// A wagon rocks below its windows, which do not.
	VERTEX += NORMAL * 0.015;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = night;
}
