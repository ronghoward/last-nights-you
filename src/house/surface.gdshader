shader_type spatial;
// Every solid thing except balls, nets and skin.
// COLOR is the base colour. UV2.x is the pattern (MeshBatch.Pattern), UV2.y is glow.

varying vec3 world_pos;
varying vec3 world_normal;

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

float fbm(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 7.0) * 0.28 + noise(p * 4.3 + 19.0) * 0.14 + noise(p * 9.1 + 3.0) * 0.08;
}

// Distance to the nearest seam of a grid, and which cell this is.
vec3 grid(vec2 p, vec2 size) {
	vec2 cell = floor(p / size);
	vec2 f = fract(p / size) * size;
	vec2 gap = min(f, size - f);
	return vec3(min(gap.x, gap.y), cell);
}

// Metres of relief, turned into a normal below.
float relief(int pattern, vec2 p) {
	if (pattern == 1) {
		// Stuffed vinyl pads: pillowed, stitched, with a few wrinkles near the seams.
		vec3 g = grid(p, vec2(1.0, 1.4));
		vec2 f = fract(p / vec2(1.0, 1.4));
		float pillow = pow(16.0 * f.x * (1.0 - f.x) * f.y * (1.0 - f.y), 0.3);
		return pillow * 0.045 + noise(p * vec2(14.0, 5.0)) * 0.004 * (1.0 - clamp(g.x / 0.25, 0.0, 1.0));
	}
	if (pattern == 2) {
		return smoothstep(0.0, 0.006, grid(p, vec2(0.15)).x) * 0.004;
	}
	if (pattern == 3) {
		return smoothstep(0.0, 0.012, grid(p, vec2(1.0)).x) * 0.01 + noise(p * 90.0) * 0.0012;
	}
	if (pattern == 5) {
		return noise(vec2(p.x * 60.0, p.y * 4.0)) * 0.0012;
	}
	return 0.0;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 a = abs(n);
	vec3 along = vec3(1.0, 0.0, 0.0);
	vec3 up = vec3(0.0, 1.0, 0.0);
	if (a.y > 0.6) {
		up = vec3(0.0, 0.0, 1.0);
	} else if (a.x > a.z) {
		along = vec3(0.0, 0.0, 1.0);
	}
	vec2 p = vec2(dot(world_pos, along), dot(world_pos, up));
	// Unlike p, this has no jump where a curved surface changes direction.
	vec2 q = vec2(world_pos.x + world_pos.z * 0.83, world_pos.y + world_pos.z * 0.37 - world_pos.x * 0.21);
	int pattern = int(UV2.x + 0.5);
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float rough = 0.55;
	float metal = 0.0;
	float shine = 0.5;
	float tone = 1.0;

	if (pattern == 1) {
		vec3 g = grid(p, vec2(1.0, 1.4));
		tone = mix(0.45, 1.0, smoothstep(0.0, 0.05, g.x)) * (0.9 + 0.16 * hash(g.yz));
		rough = 0.36 + 0.2 * fbm(p * 5.0);
	} else if (pattern == 2) {
		vec3 g = grid(p, vec2(0.15));
		float face = smoothstep(0.002, 0.006, g.x);
		tone = mix(0.38, 0.92 + 0.14 * hash(g.yz), face);
		rough = mix(0.9, 0.16 + 0.12 * hash(g.zy), face);
	} else if (pattern == 3) {
		vec3 g = grid(p, vec2(1.0));
		tone = mix(0.5, 0.94 + 0.08 * hash(g.yz), smoothstep(0.004, 0.014, g.x)) * (0.9 + 0.1 * noise(p * 90.0));
		rough = 0.95;
	} else if (pattern == 4) {
		metal = 0.95;
		rough = 0.26 + 0.3 * fbm(p * 22.0);
	} else if (pattern == 5) {
		tone = 0.75 + 0.35 * noise(vec2(p.x * 22.0 + noise(p * 3.0) * 3.0, p.y * 2.5));
		rough = 0.5;
	} else {
		tone = 0.92 + 0.12 * fbm(q * 6.0);
		rough = 0.36 + 0.3 * fbm(q * 8.0);
	}

	// Years of hands, feet and spilled drinks.
	float stain = smoothstep(0.52, 0.8, fbm(q * 0.9 + 31.0));
	float tide = smoothstep(1.25, 0.5, world_pos.y) * (0.35 + 0.65 * fbm(q * 3.0)) * (1.0 - smoothstep(0.2, 0.95, a.y));
	float grime = clamp(stain * 0.35 + tide * 0.55, 0.0, 0.8) * (1.0 - metal);
	vec3 color = mix(base * tone, base * vec3(0.32, 0.28, 0.2), grime);

	// Old blood, splashed in blobs with drips running down the wall. Walls only.
	if (pattern == 1 || pattern == 2 || pattern == 5) {
		float wallness = 1.0 - smoothstep(0.2, 0.95, a.y);
		if (wallness > 0.0) {
			vec2 sp = vec2(p.x * 1.7, p.y * 0.55);
			float blob = smoothstep(0.60, 0.72, fbm(sp * 2.1 + 57.0)) * (1.0 - smoothstep(3.2, 4.0, p.y));
			float drip = smoothstep(0.58, 0.68, noise(vec2(sp.x * 14.0, p.y * 0.5 + 80.0)))
					* (1.0 - smoothstep(2.6, 3.4, p.y)) * smoothstep(0.35, 0.55, fbm(vec2(sp.x * 5.0, 30.0)));
			float blood = clamp(blob * 1.5 + drip, 0.0, 1.0) * wallness;
			vec3 clotted = pow(vec3(0.38, 0.035, 0.03), vec3(2.2));
			color = mix(color, clotted, blood * 0.9);
		}
	}

	// Spilt drinks and mop water lie in shallow pools on anything flat and
	// facing up; dust greys the tops of things above head height of a child.
	float facing_up = smoothstep(0.75, 0.97, n.y);
	float puddle = facing_up * smoothstep(0.64, 0.72, fbm(q * 0.42 + 113.0)) * (1.0 - metal);
	float dusty = facing_up * smoothstep(0.9, 1.5, world_pos.y) * (0.55 + 0.45 * fbm(q * 5.0 + 7.0)) * (1.0 - puddle);
	color = mix(color, color * 0.62, puddle * 0.85);
	color = mix(color, vec3(0.44, 0.43, 0.40), dusty * 0.3);

	// Fade relief with distance, before it turns into shimmer.
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float e = max(0.004, footprint);
	float h = relief(pattern, p);
	float strength = smoothstep(0.08, 0.01, footprint);
	vec2 slope = vec2(relief(pattern, p + vec2(e, 0.0)) - h, relief(pattern, p + vec2(0.0, e)) - h) / e * strength;
	vec3 bumped = normalize(n - along * slope.x - up * slope.y);
	bumped = normalize(mix(bumped, n, puddle));

	ALBEDO = color;
	NORMAL = normalize((VIEW_MATRIX * vec4(bumped, 0.0)).xyz);
	ROUGHNESS = mix(clamp(rough + grime * 0.3 + dusty * 0.35, 0.05, 1.0), 0.03, puddle);
	METALLIC = metal;
	SPECULAR = shine;
	EMISSION = base * UV2.y;
}
