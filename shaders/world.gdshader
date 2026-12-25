shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// One material for the whole town. UV.x = pattern id, UV.y = random parameter.
global uniform float night;
global uniform float wet;
varying vec3 wp;
varying vec3 wn;

float hash(vec2 p) { p = fract(p * vec2(0.3183, 0.3679)); p += dot(p, p + 19.19); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 col = pow(COLOR.rgb, vec3(2.2));
	float rough = 0.85;
	float spec = 0.3;
	vec3 em = vec3(0.0);
	int p = int(UV.x + 0.5);
	float u = abs(wn.x) > 0.6 ? wp.z : wp.x;
	float dist = length(VERTEX);
	float fade = 1.0 - smoothstep(25.0, 70.0, dist);
	if (p == 1) {                                  // brick
		vec2 b = vec2(u / 0.62, wp.y / 0.24);
		b.x += step(1.0, mod(b.y, 2.0)) * 0.5;
		vec2 f = fract(b);
		float m = min(smoothstep(0.0, 0.07, min(f.x, 1.0 - f.x)), smoothstep(0.0, 0.14, min(f.y, 1.0 - f.y)));
		col *= mix(1.0, 0.82 + 0.3 * hash(floor(b)), fade);
		col = mix(col, mix(col * 1.45 + 0.02, col, m), fade);
	} else if (p == 2) {                           // siding
		float f = fract(wp.y / 0.3);
		col *= mix(1.0, 0.8 + 0.25 * smoothstep(0.0, 0.25, f), fade);
	} else if (p == 3) {                           // asphalt
		col *= 0.86 + 0.16 * noise(wp.xz * 0.35) + 0.12 * (noise(wp.xz * 9.0) - 0.5) * fade;
		rough = mix(0.9, 0.25 + 0.3 * noise(wp.xz * 0.5), wet);
		spec = mix(0.25, 0.7, wet);
	} else if (p == 4) {                           // window: lit at night if its number comes up
		float on = step(UV.y, 0.42) * night;
		col = mix(col, vec3(0.05, 0.08, 0.11), 0.6);
		rough = 0.18; spec = 0.7;
		em = vec3(1.0, 0.66, 0.3) * on * (0.75 + 0.5 * UV.y);
	} else if (p == 5) {                           // grass
		float g = noise(wp.xz * 0.22) * 0.6 + noise(wp.xz * 1.9) * 0.4;
		col *= 0.72 + 0.5 * g + 0.2 * (noise(wp.xz * 14.0) - 0.5) * fade;
	} else if (p == 6) {                           // shingles
		vec2 b = vec2(u / 0.5, (wp.y + abs(wp.x) * 0.0001) / 0.22);
		b.x += step(1.0, mod(b.y, 2.0)) * 0.5;
		col *= mix(1.0, 0.82 + 0.26 * hash(floor(b)), fade);
	} else if (p == 7) {                           // concrete slabs
		vec2 f = fract(wp.xz / 3.0);
		float l = smoothstep(0.0, 0.02, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
		float up = step(0.5, abs(wn.y));
		col *= 0.92 + 0.14 * noise(wp.xz * 0.9 + wp.y);
		col *= mix(1.0, mix(0.8, 1.0, l), up * fade);
		rough = mix(0.88, 0.4, wet * up);
	} else if (p == 8) {                           // always-on sign glow
		em = col * (0.35 + 1.1 * night);
	} else if (p == 9) {                           // wood planks
		float f = fract((abs(wn.y) > 0.5 ? wp.x : wp.y) / 0.34);
		col *= mix(1.0, 0.78 + 0.28 * smoothstep(0.0, 0.12, min(f, 1.0 - f)), fade);
		col *= 0.92 + 0.16 * noise(vec2(u * 0.8, wp.y * 7.0));
	} else if (p == 10) {                          // corrugated metal
		col *= mix(1.0, 0.86 + 0.2 * sin(u * 14.0), fade);
		rough = 0.5; spec = 0.5;
	} else if (p == 11) {                          // stucco
		col *= 0.94 + 0.1 * noise(vec2(u, wp.y) * 2.5) + 0.08 * (noise(vec2(u, wp.y) * 18.0) - 0.5) * fade;
	}
	// soft fake AO where walls meet the ground
	if (abs(wn.y) < 0.5) col *= mix(0.72, 1.0, smoothstep(0.0, 1.6, wp.y));
	// walls and undersides catch less sky than the ground does
	col *= mix(0.80, 1.0, clamp(wn.y * 0.5 + 0.5, 0.0, 1.0) * 1.15);
	ALBEDO = col * 0.80;
	ROUGHNESS = rough;
	SPECULAR = spec;
	EMISSION = em;
}
