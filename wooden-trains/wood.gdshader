shader_type spatial;

// Wood of the toys. COLOR is the color, UV the place on the wood in cells with the grain along x.
// UV2.x is 0 for bare wood and 1 for paint, UV2.y is 1 where hands have worn the paint off.

const vec2 GRAIN_SIZE = vec2(5.0, 2.2);

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 bare : source_color;
// 1 for pieces that lie still: each gets its own part of the grain, from its place.
uniform float is_varied = 0.0;

varying float tint;

// The seconds of the game. Toys without it, in a hand or in a box, hold still.
uniform float clock = -1.0;
// Where and when the last pieces were put down: x, z and the clock.
uniform vec3 knocks[4];
const float KNOCK_REACH = 2.2;
const float KNOCK_TIME = 0.7;
uniform vec3 water;

// CUSTOM0.x, as in shapes.gd. CUSTOM0.yzw is the place about which the part moves.
const int SWAY = 1;
const int HEAD = 2;
const int NOD = 3;
const int TAIL = 4;
const int WAG = 5;
const int LEG = 6;
const int OTHER_LEG = 7;
const int WHEEL = 8;
const int ROCK = 9;
const int RIPPLE = 10;
const int DRIFT = 11;
const int FLAG = 12;
const int VANE = 13;
const int HAND = 14;
const int LAMP = 15;
const int ALARM = 16;
const int OTHER_ALARM = 17;
const int SEA = 18;
const int BIG_WHEEL = 19;
const int SMALL_WHEEL = 20;
const int REAR_WHEEL = 21;

vec3 turned(vec3 from, vec3 axis, float angle) {
	return from * cos(angle) + cross(axis, from) * sin(angle) + axis * dot(axis, from) * (1.0 - cos(angle));
}

void vertex() {
	bool is_sea = false;
	if (clock >= 0.0) {
		int motion = int(CUSTOM0.x + 0.5);
		if (motion > 0) {
			vec3 middle = CUSTOM0.yzw;
			vec3 from = VERTEX - middle;
			// Neighbors are not in step, and wind goes over the table in waves.
			float phase = dot(MODEL_MATRIX[3].xz, vec2(1.3, 2.1));
			// The angle of the wheels, or for an animal of its steps, or 1 for a level crossing that is closed. It comes with the color of
			// an instance, because Godot's Compatibility renderer draws some black that have custom data and no color.
			float way = COLOR.a - 1.0;
			// Below 0, the body leans down to play by this angle: the front legs stretch forward, the hind legs stay upright, the head
			// looks up, and the tail stands up and wags fast.
			float bow = max(0.0, -way);
			if (bow > 0.0) {
				float lift = motion == NOD ? 1.1 : motion == WAG ? -2.2 : middle.x < 0.0 ? 1.0 : 3.0;
				from = turned(from, vec3(0.0, 0.0, 1.0), bow * lift);
				NORMAL = turned(NORMAL, vec3(0.0, 0.0, 1.0), bow * lift);
				VERTEX = middle + from;
				way = 0.0;
			}
			vec3 axis = vec3(1.0, 0.0, 0.0);
			float angle = 0.0;
			if (motion == SWAY) {
				VERTEX.xz += vec2(0.8, 0.5) * from.y * 0.06 * (sin(clock * 1.4 + phase) + 0.4 * sin(clock * 3.1 + phase * 1.7));
			} else if (motion == HEAD) {
				axis = vec3(0.0, 1.0, 0.0);
				angle = 0.55 * smoothstep(-0.7, 0.7, sin(clock * 0.7 + phase)) - 0.275;
			} else if (motion == NOD) {
				axis = vec3(0.0, 0.5, 0.866);
				angle = 0.16 * sin(clock * 1.1 + phase) + 0.08 * sin(clock * 2.3 + phase * 1.7);
			} else if (motion == TAIL) {
				angle = 0.4 * sin(clock * 1.9 + phase);
			} else if (motion == WAG) {
				angle = 0.45 * sin(clock * 7.0 + phase) * smoothstep(-0.2, 0.5, sin(clock * 0.9 + phase));
				angle = mix(angle, 0.6 * sin(clock * 16.0), min(1.0, bow * 3.0));
			} else if (motion == LEG || motion == OTHER_LEG) {
				axis = vec3(0.0, 0.0, 1.0);
				angle = (motion == LEG ? 0.5 : -0.5) * sin(way);
			} else if (motion == WHEEL) {
				axis = vec3(0.0, 0.0, 1.0);
				angle = -way;
			} else if (motion == BIG_WHEEL) {
				axis = vec3(0.0, 0.0, 1.0);
				angle = -way * 0.75;
			} else if (motion == SMALL_WHEEL) {
				axis = vec3(0.0, 0.0, 1.0);
				angle = -way * 1.375;
			} else if (motion == REAR_WHEEL) {
				axis = vec3(0.0, 0.0, 1.0);
				angle = -way * 0.625;
			} else if (motion == ROCK) {
				angle = 0.022 * sin(way * 0.375);
			} else if (motion == RIPPLE) {
				// A ring runs out from the middle of the pond and fades. Its own radius says how far it is ahead.
				float part = fract(clock * 0.16 + middle.x * 1.667);
				VERTEX.xz *= mix(0.08, 0.8, part) / middle.x;
				COLOR.rgb = mix(water, COLOR.rgb, smoothstep(0.0, 0.2, part) * (1.0 - smoothstep(0.5, 1.0, part)));
			} else if (motion == DRIFT) {
				VERTEX.x += 0.07 * sin(clock * 0.9 + VERTEX.z * 14.0 + phase);
			} else if (motion == FLAG) {
				VERTEX.z += abs(from.x) * 0.3 * sin(clock * 5.0 - abs(from.x) * 18.0 + phase);
			} else if (motion == VANE) {
				axis = vec3(0.0, 1.0, 0.0);
				angle = 0.7 * sin(clock * 0.5 + phase) + 0.25 * sin(clock * 1.3 + phase);
			} else if (motion == HAND) {
				axis = vec3(0.0, 0.0, 1.0);
				angle = -clock * TAU / 60.0;
			} else if (motion == LAMP) {
				COLOR.rgb *= mix(0.6, 1.7, 0.5 + 0.5 * sin(clock * 2.5 + phase));
			} else if (motion == ALARM || motion == OTHER_ALARM) {
				COLOR.rgb *= 1.0 + way * 2.6 * smoothstep(-0.4, 0.4, sin(clock * 5.2) * (motion == ALARM ? 1.0 : -1.0));
			}
			if (motion == SEA) {
				// Cells of water that lie side by side are one, so the grain and the light go on from each to the next.
				vec2 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
				UV = at;
				COLOR.rgb *= 1.0 + 0.05 * sin(at.x * 0.9 + at.y * 0.6 + clock * 0.7);
				is_sea = true;
			}
			if (angle != 0.0) {
				VERTEX = middle + turned(from, axis, angle);
				NORMAL = turned(NORMAL, axis, angle);
			}
		}
		// A lake does not hop, or its cells would come apart.
		for (int i = 0; i < 4 && !is_sea; i++) {
			float age = clock - knocks[i].z;
			if (age < KNOCK_TIME) {
				float away = distance(knocks[i].xy, MODEL_MATRIX[3].xz) / KNOCK_REACH;
				float left = 1.0 - age / KNOCK_TIME;
				VERTEX.y += 0.05 * max(0.0, 1.0 - away) * left * left * abs(sin(age * 13.0)) / length(MODEL_MATRIX[1].xyz);
			}
		}
	}
	vec3 mixed = fract(MODEL_MATRIX[3].xzx * vec3(0.1031, 0.1030, 0.0973));
	mixed += dot(mixed, mixed.yzx + 33.33);
	vec2 chance = fract((mixed.xx + mixed.yz) * mixed.zy) * is_varied;
	UV = UV / GRAIN_SIZE + chance;
	tint = 1.0 + (chance.x - 0.5 * is_varied) * 0.14;
}

void fragment() {
	vec3 wood = texture(grain, UV).rgb;
	float depth = 0.55 * wood.r + 0.25 * wood.b + 0.3 * wood.g;
	float paint = UV2.x * (1.0 - smoothstep(0.82, 0.92, UV2.y * 0.6 + wood.r * 0.8));
	vec3 color = mix(UV2.x > 0.5 ? bare : COLOR.rgb, COLOR.rgb, paint);
	ALBEDO = color * tint * mix(1.12 - 0.3 * depth, 1.05 - 0.14 * depth, paint);
	ROUGHNESS = mix(0.8, 0.5, paint);
	SPECULAR = mix(0.2, 0.3, paint);
}
