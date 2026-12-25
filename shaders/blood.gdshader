shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// Instanced splat. COLOR.rgb tint, COLOR.a = seed, INSTANCE_CUSTOM.x = grow 0..1, .y = pool(1) or splatter(0)
varying vec4 cd;
varying vec4 tint;
float hash(float n) { return fract(sin(n) * 43758.5453); }
void vertex() { cd = INSTANCE_CUSTOM; tint = COLOR; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float s = tint.a * 57.0;
	float r = length(p);
	float edge = 0.62 + 0.10 * sin(a * 3.0 + s) + 0.07 * sin(a * 7.0 - s * 2.0) + 0.05 * sin(a * 13.0 + s * 3.0);
	edge = mix(edge + 0.12 * sin(a * 19.0 + s), edge, cd.y) * cd.x;
	float m = 1.0 - smoothstep(edge - 0.05, edge, r);
	for (int i = 0; i < 6; i++) {
		float f = float(i) + s;
		vec2 o = vec2(cos(hash(f) * 6.28), sin(hash(f) * 6.28)) * (0.55 + 0.38 * hash(f + 3.1));
		m = max(m, (1.0 - smoothstep(0.03, 0.05 + 0.07 * hash(f + 7.7), length(p - o))) * (1.0 - cd.y * 0.6) * cd.x);
	}
	if (m < 0.05) discard;
	float rim = smoothstep(edge - 0.22, edge, r);
	ALBEDO = tint.rgb * mix(1.0, 0.55, rim);
	ROUGHNESS = mix(0.5, 0.08, cd.y);
	SPECULAR = 0.65;
	ALPHA = m * 0.94;
}
