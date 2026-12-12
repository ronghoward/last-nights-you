shader_type spatial;
// The real balls around the player. They are pushed aside by anything wading through.
#include "res://src/house/balls.gdshaderinc"

const int WADERS = 12;
// xz position, strength, radius.
uniform vec4 waders[WADERS];
uniform float reach = 9.0;
uniform vec2 middle;
// Holes in the floor nearby (x0, z0, x1, z1): no balls float over them.
const int HOLES = 16;
uniform vec4 holes[HOLES];

varying vec3 tint;
varying float height_in_pit;
varying vec3 local;
varying float seed;
varying float wear;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec2 id = ball_id(centre.xz);
	vec2 jitter = hash22(id) - 0.5;
	vec3 shift = vec3(jitter.x * 0.05, 0.0, jitter.y * 0.05);
	float lift = hash12(id + 5.5);
	shift.y = (lift - 0.5) * 0.07 + step(0.9, lift) * 0.09 + (soft_noise(centre.xz * 0.9) - 0.5) * 0.12;
	for (int i = 0; i < WADERS; i++) {
		vec2 away = centre.xz - waders[i].xy;
		float gap = length(away) / max(waders[i].w, 0.01);
		float dip = smoothstep(1.0, 0.0, gap) * waders[i].z;
		float rim = exp(-pow((gap - 1.15) * 3.2, 2.0)) * waders[i].z;
		shift.xz += normalize(away + 0.0001) * dip * waders[i].w * 0.55;
		shift.y += rim * 0.1 - dip * 0.34;
	}
	float edge = smoothstep(reach, reach - 1.2, distance(centre.xz, middle));
	local = normalize(VERTEX);
	// No two balls the same: a little bigger or smaller, and a few of them
	// trodden flat or caved in on one side.
	float size = 0.93 + 0.13 * hash12(id + 13.1);
	float trodden = step(0.955, hash12(id + 27.3));
	vec3 squash = vec3(1.0 + trodden * 0.12, 1.0 - trodden * 0.32, 1.0 + trodden * 0.1);
	vec3 dent_dir = normalize(vec3(hash12(id + 3.0) - 0.5, 0.7, hash12(id + 8.0) - 0.5));
	float dent = step(0.93, hash12(id + 61.7)) * smoothstep(0.55, 0.95, dot(local, dent_dir)) * 0.35;
	vec3 shaped = VERTEX * size * squash * (1.0 - dent);
	float over_hole = 0.0;
	for (int i = 0; i < HOLES; i++) {
		vec4 h = holes[i];
		over_hole = max(over_hole, step(h.x, centre.x) * step(centre.x, h.z) * step(h.y, centre.z) * step(centre.z, h.w));
	}
	VERTEX = (shaped * mix(0.45, 1.0, edge) + shift) * (1.0 - over_hole);
	wear = hash12(id + 91.0);
	tint = ball_color(id);
	height_in_pit = shift.y;
	seed = hash12(id + 2.0);
}

void fragment() {
	// Light does not reach far down between the balls.
	float open_sky = smoothstep(-0.75, 0.75, local.y + height_in_pit * 2.0);
	float scuff = soft_noise(local.xy * 9.0 + seed * 50.0) * soft_noise(local.zy * 23.0 + seed * 20.0);
	float moulding = smoothstep(0.03, 0.0, abs(dot(local, normalize(vec3(seed - 0.5, 0.6, 0.4)))));
	// Dust settles on the tops of balls nobody has moved in a while.
	float dust = smoothstep(0.35, 0.9, local.y) * smoothstep(0.4, 0.9, wear) * (0.5 + 0.5 * soft_noise(local.xz * 14.0 + seed * 30.0));
	// Hairline cracks on a few old ones.
	float crack = step(0.97, wear) * (1.0 - smoothstep(0.0, 0.02, abs(soft_noise(local.xz * 6.0 + local.y * 4.0 + seed * 9.0) - 0.5)));
	vec3 plastic = mix(tint, vec3(dot(tint, vec3(0.33))) * 1.1, scuff * 0.35);
	plastic = mix(plastic, vec3(0.42, 0.4, 0.37), dust * 0.45);
	plastic *= 1.0 - crack * 0.6;
	ALBEDO = plastic * mix(0.18, 1.0, open_sky) * (1.0 - moulding * 0.18);
	ROUGHNESS = clamp(0.28 + scuff * 0.45 + dust * 0.4 + crack * 0.3, 0.05, 1.0);
	SPECULAR = 0.5 * open_sky;
	// Moulded plastic has a thin glossy skin over the colour.
	CLEARCOAT = (1.0 - dust) * 0.45 * open_sky;
	CLEARCOAT_ROUGHNESS = 0.15 + scuff * 0.3;
	AO = mix(0.15, 1.0, open_sky);
	AO_LIGHT_AFFECT = 0.5;
	BACKLIGHT = tint * 0.12;
}
