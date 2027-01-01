shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;

// A control before the table: its part of the sheet with round corners, a soft shadow around it, and a frame if it has one. Lengths are
// pixels.

const float SOFT = 14.0;
const vec2 FALLS = vec2(3.0, 6.0);

uniform sampler2D sheet : source_color, filter_linear, repeat_disable;
// Its place and its size on the sheet, as parts of that.
uniform vec4 part;
uniform vec2 size;
uniform float margin;
uniform float radius;
uniform vec4 frame : source_color = vec4(0.0);
uniform float frame_width = 5.0;

float away_from(vec2 at, vec2 half_size) {
	vec2 corner = abs(at) - half_size + radius;
	return length(max(corner, 0.0)) + min(max(corner.x, corner.y), 0.0) - radius;
}

void fragment() {
	vec2 at = (UV - 0.5) * (size + 2.0 * margin);
	float away = away_from(at, size / 2.0);
	float inside = clamp(0.5 - away, 0.0, 1.0);
	float shade = 0.42 * (1.0 - smoothstep(-SOFT * 0.5, SOFT, away_from(at - FALLS, size / 2.0)));
	vec3 color = texture(sheet, part.xy + clamp(at / size + 0.5, 0.0, 1.0) * part.zw).rgb;
	color = mix(color, frame.rgb, frame.a * clamp(away + frame_width + 0.5, 0.0, 1.0));
	ALPHA = inside + (1.0 - inside) * shade;
	ALBEDO = color * inside / max(ALPHA, 0.001);
}
