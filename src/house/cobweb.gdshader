shader_type spatial;
// A cobweb sheet on a transparent quad. UV (0,0) is the corner the web
// hangs from; threads sag away from it and the outer edge is ragged.

uniform float thread_width : hint_range(0.0, 0.05) = 0.006;

varying vec3 world_pos;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV;
	float radius = length(uv);
	float angle = atan(uv.y, uv.x);

	// The whole sheet: dense near the corner, ragged at the free edge.
	float edge = 1.0 - smoothstep(0.6, 0.98, radius);
	float ragged = smoothstep(0.25, 0.55, noise(uv * 11.0));

	// Spokes: unevenly spaced threads, a couple snapped off partway.
	float spokes = 0.0;
	for (int i = 0; i < 8; i++) {
		float spoke_angle = float(i) * (TAU / 8.0) + hash(vec2(float(i), 1.0)) * 0.5;
		vec2 dir = vec2(cos(spoke_angle), sin(spoke_angle));
		// Sag: the spoke bends outward as it leaves the corner.
		float t = dot(uv, dir);
		vec2 closest = dir * clamp(t, 0.0, 1.0);
		float d = length(uv - closest);
		float snapped = hash(vec2(float(i), 7.0)) < 0.3 ? smoothstep(0.3, 0.5, t) : 1.0;
		float line = 1.0 - smoothstep(thread_width, thread_width * 2.5, d);
		spokes = max(spokes, line * snapped * step(0.05, t));
	}

	// Rings: sagging arcs between the spokes, thinner than the spokes.
	float ring_wobble = noise(uv * 14.0 + 5.0) * 0.5;
	float rings = 1.0 - smoothstep(0.0, 0.35, abs(fract(radius * 6.0 + ring_wobble) - 0.5));
	rings *= 0.55;

	float web = clamp(spokes + rings * (1.0 - spokes), 0.0, 1.0) * edge * ragged;
	// Thicker fuzz where threads cross.
	web = clamp(web + pow(web, 3.0) * 0.5, 0.0, 1.0);

	if (web < 0.02) {
		discard;
	}

	ALBEDO = vec3(0.52, 0.51, 0.48);
	ALPHA = web * 0.7;
	ROUGHNESS = 0.9;
	SPECULAR = 0.05;
	// Unlit-ish so the webs read as pale threads even in the dark rooms.
	EMISSION = vec3(0.10, 0.10, 0.09) * web;
}