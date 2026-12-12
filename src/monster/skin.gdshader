shader_type spatial;
// The Tall One's skin: grey-white, stretched over bone, veined and filthy.
// COLOR.r marks the inside of the mouth, COLOR.b dirt (hands, feet, claws).

uniform vec3 pale : source_color = vec3(0.56, 0.55, 0.52);

varying vec3 spot;
varying vec3 spot_normal;
varying vec4 mask;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Ridged noise: veins and tendons standing just under the skin.
float ridge(vec3 x) {
	return 1.0 - abs(noise(x) * 2.0 - 1.0);
}

// Millimetres of relief: pores, fine wrinkles, raised veins and tendons.
float relief(vec3 p) {
	float bend = noise(p * 9.0) * 0.9;
	float pore = ridge(p * 60.0 + bend * 3.0);
	float fine = noise(p * vec3(140.0, 40.0, 140.0));
	float vein = 1.0 - smoothstep(0.0, 0.05, abs(noise(p * vec3(26.0, 9.0, 26.0) + bend) - 0.5));
	float tendon = pow(ridge(p * vec3(18.0, 4.0, 18.0)), 4.0);
	float crack = 1.0 - smoothstep(0.0, 0.03, abs(noise(p * 48.0) - 0.5));
	return -pore * 0.0011 + fine * 0.0006 + vein * 0.0022 + tendon * 0.003 - crack * 0.0013;
}

void vertex() {
	spot = VERTEX;
	spot_normal = NORMAL;
	mask = COLOR;
}

void fragment() {
	float mottle = noise(spot * 14.0) * 0.6 + noise(spot * 37.0) * 0.4;
	float bend = noise(spot * 9.0) * 0.9;
	// A web of dark veins, some of them swollen.
	float vein = 1.0 - smoothstep(0.0, 0.045, abs(noise(spot * vec3(26.0, 9.0, 26.0) + bend) - 0.5));
	float veins2 = 1.0 - smoothstep(0.0, 0.07, abs(noise(spot * vec3(13.0, 5.0, 13.0) - bend * 0.7) - 0.5));
	// Bruising under the skin: cold blues and sick greens in patches.
	float bruise = smoothstep(0.45, 0.75, noise(spot * 3.1 + vec3(11.7)));
	float bruise2 = smoothstep(0.55, 0.85, noise(spot * 2.3 - vec3(4.2)));
	vec3 skin = mix(pale, pale * vec3(0.7, 0.67, 0.72), mottle);
	// Blotches of grey-yellow where it has lain in the balls too long.
	float blotch = smoothstep(0.5, 0.8, noise(spot * 6.5 + vec3(3.3)));
	skin = mix(skin, pale * vec3(0.72, 0.68, 0.58), blotch * 0.35);
	skin = mix(skin, vec3(0.55, 0.52, 0.6), bruise * 0.22);
	skin = mix(skin, vec3(0.5, 0.52, 0.4), bruise2 * 0.14);
	skin = mix(skin, vec3(0.3, 0.27, 0.42), vein * 0.32);
	skin = mix(skin, vec3(0.22, 0.2, 0.34), veins2 * vein * 0.25);
	// Grey at the joints and edges, like skin left too long in the dark.
	float pallid = 1.0 - smoothstep(0.0, 1.0, ridge(spot * 5.0 + bend));
	skin = mix(skin, vec3(0.62, 0.6, 0.62), pallid * 0.12);
	// Cold sweat: a faint wet sheen that is not the mouth.
	float damp = smoothstep(0.62, 0.9, noise(spot * 21.0 + bend * 2.0));
	// Pores and fine cracked skin: a second, tighter ridge of detail.
	float pore = ridge(spot * 60.0 + bend * 3.0);
	float crack = 1.0 - smoothstep(0.0, 0.03, abs(noise(spot * 48.0) - 0.5));
	// The mouth: wet flesh fading to a black throat.
	float gum = smoothstep(0.02, 0.4, mask.r);
	vec3 wet = mix(vec3(0.24, 0.05, 0.05), vec3(0.004, 0.0, 0.001), smoothstep(0.3, 0.85, mask.r));
	skin = mix(skin, wet, gum);
	// Grime rising from the hands and feet: dark, dry, caked in the creases.
	float grime = mask.b * smoothstep(0.25, 0.75, noise(spot * 23.0) * 0.7 + mask.b * 0.6);
	skin = mix(skin, vec3(0.16, 0.13, 0.11), grime * 0.85);
	// Pale scar ridges.
	float scar = 1.0 - smoothstep(0.0, 0.012, abs(noise(spot * vec3(7.0, 2.5, 7.0) + vec3(5.1)) - 0.5));
	skin = mix(skin, vec3(0.9, 0.86, 0.84), scar * 0.35 * (1.0 - gum));
	// Pore shading and hairline cracks darken the surface where they gather.
	skin *= 1.0 - pore * 0.06 - crack * 0.1;
	ALBEDO = skin;
	// Relief into the normal, fading once a pore is smaller than a pixel.
	float footprint = length(fwidth(spot));
	float e = max(0.0015, footprint * 0.5);
	float detail = smoothstep(0.014, 0.002, footprint) * (1.0 - gum * 0.7);
	if (detail > 0.0) {
		float h0 = relief(spot);
		vec3 grad = vec3(relief(spot + vec3(e, 0.0, 0.0)) - h0, relief(spot + vec3(0.0, e, 0.0)) - h0, relief(spot + vec3(0.0, 0.0, e)) - h0) / e;
		vec3 n = normalize(spot_normal);
		grad -= n * dot(grad, n);
		vec3 bumped = normalize(n - grad * 2.4 * detail);
		NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(bumped, 0.0))).xyz);
	}
	ROUGHNESS = mix(0.42 + mottle * 0.22, 0.16, gum) - damp * 0.18 * (1.0 - gum);
	ROUGHNESS = clamp(ROUGHNESS, 0.1, 0.9);
	// Pores break up the sheen so the skin never reads as plastic up close.
	ROUGHNESS = clamp(ROUGHNESS + pore * 0.08 + crack * 0.05 + grime * 0.3, 0.1, 0.95);
	SPECULAR = 0.55;
	// Light soaks into thin, bloodless skin and comes back out warm.
	SSS_STRENGTH = mix(0.18, 0.1, gum);
	// Cold sweat and spit sit on top of the skin as a separate wet layer.
	CLEARCOAT = clamp(damp * 0.6 + gum, 0.0, 1.0);
	CLEARCOAT_ROUGHNESS = mix(0.35, 0.05, gum);
	RIM = 0.12;
	RIM_TINT = 0.4;
	BACKLIGHT = vec3(0.18, 0.06, 0.04) * (1.0 - gum);
}