shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// Boards that run along x. The pattern comes from the place on the floor, so that it has no edge.

const float BOARD_WIDTH = 1.45;
const float BOARD_LENGTH = 9.0;
const float SEAM = 0.016;
const vec2 GRAIN_SIZE = vec2(9.0, 4.5);

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 pale : source_color;
uniform vec3 dark : source_color;

varying vec2 place;

vec3 chance(vec2 board) {
	vec3 mixed = fract(board.xyx * vec3(0.1031, 0.1030, 0.0973));
	mixed += dot(mixed, mixed.yzx + 33.33);
	return fract((mixed.xxy + mixed.yzz) * mixed.zyx);
}

// A seam narrower than a pixel becomes fainter instead, so that it does not flicker while the floor slides.
float seam(float away, float pixel) {
	float width = max(SEAM, pixel);
	return (1.0 - smoothstep(0.4 * width, width, away)) * SEAM / width;
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float row = floor(place.y / BOARD_WIDTH);
	float along = place.x / BOARD_LENGTH + chance(vec2(row, 7.0)).x;
	vec3 board = chance(vec2(row, floor(along)));
	vec2 inside = vec2(fract(along) * BOARD_LENGTH, place.y - row * BOARD_WIDTH);
	vec3 wood = texture(grain, inside / GRAIN_SIZE + board.xy).rgb;
	float depth = 0.5 * wood.r + 0.22 * wood.b + 0.3 * wood.g;
	vec2 away = min(inside, vec2(BOARD_LENGTH, BOARD_WIDTH) - inside);
	float line = max(seam(away.x, fwidth(place.x)), seam(away.y, fwidth(place.y)));
	ALBEDO = mix(pale, dark, depth) * (0.94 + 0.12 * board.z) * (1.0 - 0.6 * line);
}
