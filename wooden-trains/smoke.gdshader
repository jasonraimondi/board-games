shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, skip_vertex_transform;

// Puffs of smoke that rise, grow and fade by themselves. The first column of a puff's matrix is no direction: it says when the puff
// began and how large it is, since a MultiMesh keeps colors and custom data too coarsely for a time.

const float LIFE = 1.6;

uniform float clock;

varying float strength;

void vertex() {
	float age = (clock - MODEL_MATRIX[0].x) / LIFE;
	float size = MODEL_MATRIX[0].y;
	bool is_seen = age >= 0.0 && age < 1.0;
	vec3 place = MODEL_MATRIX[3].xyz + vec3(0.22 * age, 0.75 * age, 0.1 * age) * size * 5.0;
	VERTEX = (VIEW_MATRIX * vec4(place, 1.0)).xyz + (is_seen ? VERTEX * size * mix(0.45, 1.3, sqrt(age)) : vec3(0.0));
	strength = smoothstep(0.0, 0.1, age) * (1.0 - age) * 0.8;
}

void fragment() {
	float away = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.93, 0.92, 0.9);
	ALPHA = strength * smoothstep(1.0, 0.35, away);
}
