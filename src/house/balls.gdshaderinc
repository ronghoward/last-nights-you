// Shared by the balls near the player and the surface that stands in for the rest,
// so each ball keeps its place and colour when one takes over from the other.

const float SPACING = 0.15;
const float ROW = 0.12990381;
const float BALL_RADIUS = 0.082;

// Four colours per room, twelve by twelve rooms, repeated for ever.
uniform sampler2D palette : filter_nearest, repeat_disable;

float hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec2 hash22(vec2 p) {
	return vec2(hash12(p + 17.3), hash12(p.yx + 71.9));
}

float soft_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x),
			mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Whole-number name of the ball nearest a lattice position.
vec2 ball_id(vec2 centre) {
	float row = round(centre.y / ROW);
	return vec2(round((centre.x - mod(row, 2.0) * SPACING * 0.5) / SPACING), row);
}

vec2 ball_centre(vec2 id) {
	return vec2(id.x * SPACING + mod(id.y, 2.0) * SPACING * 0.5, id.y * ROW);
}

vec3 room_average(vec2 p) {
	vec2 spot = p + (vec2(soft_noise(p * 0.8), soft_noise(p.yx * 0.8 + 40.0)) - 0.5) * 3.0;
	ivec2 room = ivec2(mod(floor(spot / 8.0), 12.0));
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		sum += pow(texelFetch(palette, ivec2(room.x * 4 + i, room.y), 0).rgb, vec3(2.2));
	}
	return sum * 0.23;
}

// Colours mix across room borders, as they would after years of play.
vec3 ball_color(vec2 id) {
	vec2 spot = ball_centre(id) + (hash22(id + 3.1) - 0.5) * 3.4;
	ivec2 room = ivec2(mod(floor(spot / 8.0), 12.0));
	int pick = int(hash12(id + 9.7) * 3.999);
	vec3 c = texelFetch(palette, ivec2(room.x * 4 + pick, room.y), 0).rgb;
	return pow(c, vec3(2.2)) * (0.72 + 0.4 * hash12(id + 41.0));
}
