shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// Instanced splat. COLOR.rgb tint, COLOR.a = seed, INSTANCE_CUSTOM.x = grow 0..1, .y = pool(1) or splatter(0)
varying flat vec4 cd;
varying flat vec4 tint;
float h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); float k = i.x + i.y * 57.0;
	return mix(mix(h1(k), h1(k + 1.0), f.x), mix(h1(k + 57.0), h1(k + 58.0), f.x), f.y);
}
void vertex() { cd = INSTANCE_CUSTOM; tint = COLOR; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float s = floor(tint.a * 97.0) * 7.0;
	float r = length(p);
	vec2 d = p / max(r, 0.001);
	// round lobes, not spikes: noise sampled around a circle never leaves a seam
	float lobes = vn(d * 0.9 + s) * 0.60 + vn(d * 1.9 + s + 19.0) * 0.30 + vn(d * 4.0 + s + 41.0) * 0.10;
	float edge = mix(0.26 + 0.30 * lobes, 0.52 + 0.40 * lobes, cd.y) * cd.x;
	float body = edge - r;
	if (cd.y < 0.5) {                      // flung drops, stretched away from the centre
		for (int i = 0; i < 9; i++) {
			float f = float(i) + s * 1.7;
			float a = h1(f) * 6.2832; float q = 0.34 + 0.60 * h1(f + 3.1); float w = 0.020 + 0.060 * h1(f + 7.7) * (1.15 - q);
			vec2 ax = vec2(cos(a), sin(a)); vec2 o = p - ax * q;
			float al = dot(o, ax); float ac = dot(o, vec2(-ax.y, ax.x));
			body = max(body, w - length(vec2(al * (al < 0.0 ? 0.55 : 0.85), ac)));
		}
	}
	float m = smoothstep(0.0, 0.022, body);
	if (m < 0.04) discard;
	float thick = smoothstep(0.0, 0.20, body);
	vec3 c = pow(tint.rgb, vec3(1.35)) * mix(0.42, 1.0, vn(p * 5.0 + s));
	ALBEDO = mix(c * 1.05, c * 0.42, thick * mix(0.55, 1.0, cd.y));
	// wet, slightly raised rim
	vec3 bump = vec3(d.x, 0.0, -d.y) * (1.0 - thick) * 0.35;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump, 0.0)).xyz);
	ROUGHNESS = mix(0.60, 0.24, thick * (0.4 + 0.6 * cd.y));
	SPECULAR = 0.22;
	ALPHA = m * 0.97;
}
