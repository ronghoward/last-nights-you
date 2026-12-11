shader_type spatial;
// A flat stand-in for every ball too far away to draw, out to the horizon.
#include "res://src/house/balls.gdshaderinc"

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	vec2 best = ball_id(p);
	float best_gap = 9.0;
	for (int row = -1; row <= 1; row++) {
		float r = round(p.y / ROW) + float(row);
		float shift = mod(r, 2.0) * SPACING * 0.5;
		for (int side = 0; side <= 1; side++) {
			vec2 id = vec2(floor((p.x - shift) / SPACING) + float(side), r);
			float gap = distance(p, ball_centre(id) + (hash22(id) - 0.5) * 0.04);
			if (gap < best_gap) {
				best_gap = gap;
				best = id;
			}
		}
	}
	// Once a ball is smaller than a few pixels, fade to what the eye would average.
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float detail = smoothstep(0.16, 0.02, footprint);
	float edge = clamp(best_gap / BALL_RADIUS, 0.0, 1.0);
	vec2 out_from = (p - ball_centre(best)) / BALL_RADIUS;
	vec3 bump = normalize(vec3(out_from.x, sqrt(max(0.06, 1.0 - edge * edge)), out_from.y));
	vec3 n = normalize(mix(vec3(0.0, 1.0, 0.0), bump, detail));
	// Speckle that stays a few pixels wide however far off it is.
	float coarse = exp2(ceil(log2(max(footprint, 0.02) * 2.0)));
	vec3 speckle = ball_color(floor(p / vec2(SPACING, ROW) / max(1.0, floor(coarse / SPACING))) * max(1.0, floor(coarse / SPACING)));
	vec3 color = mix(mix(room_average(p), speckle, 0.4) * 0.66, ball_color(best) * mix(1.0, 0.16, edge * edge * edge), detail);
	ALBEDO = color * (0.75 + 0.4 * soft_noise(p * 0.9));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = mix(0.6, 0.34, detail);
	SPECULAR = mix(0.2, 0.5, detail);
}
