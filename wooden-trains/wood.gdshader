shader_type spatial;

// Wood of the toys. COLOR is the color, UV the place on the wood in cells with the grain along x.
// UV2.x is 0 for bare wood and 1 for paint, UV2.y is 1 where hands have worn the paint off.

const vec2 GRAIN_SIZE = vec2(5.0, 2.2);

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 bare : source_color;
// 1 for pieces that lie still: each gets its own part of the grain, from its place.
uniform float is_varied = 0.0;

varying float tint;

#ifdef IN_BOX
// From where to where the list of a toy box is seen. The screen goes from -1 at the bottom to 1 at the top.
uniform vec2 list;
varying float on_screen;
#endif

void vertex() {
	vec3 mixed = fract(MODEL_MATRIX[3].xzx * vec3(0.1031, 0.1030, 0.0973));
	mixed += dot(mixed, mixed.yzx + 33.33);
	vec2 chance = fract((mixed.xx + mixed.yz) * mixed.zy) * is_varied;
	UV = UV / GRAIN_SIZE + chance;
	tint = 1.0 + (chance.x - 0.5 * is_varied) * 0.14;
#ifdef IN_BOX
	on_screen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).y * abs(PROJECTION_MATRIX[1][1]);
#endif
}

void fragment() {
#ifdef IN_BOX
	if (on_screen < list.x || on_screen > list.y) {
		discard;
	}
#endif
	vec3 wood = texture(grain, UV).rgb;
	float depth = 0.55 * wood.r + 0.25 * wood.b + 0.3 * wood.g;
	float paint = UV2.x * (1.0 - smoothstep(0.82, 0.92, UV2.y * 0.6 + wood.r * 0.8));
	vec3 color = mix(UV2.x > 0.5 ? bare : COLOR.rgb, COLOR.rgb, paint);
	ALBEDO = color * tint * mix(1.12 - 0.3 * depth, 1.05 - 0.14 * depth, paint);
	ROUGHNESS = mix(0.8, 0.5, paint);
	SPECULAR = mix(0.2, 0.3, paint);
}
