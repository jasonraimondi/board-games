shader_type canvas_item;

uniform float corner;

void fragment() {
	vec2 beyond = abs(UV - 0.5) - (0.5 - corner);
	float distance_out = length(max(beyond, 0.0)) - corner;
	COLOR.a *= clamp(0.5 - distance_out / max(fwidth(distance_out), 0.0001), 0.0, 1.0);
}
