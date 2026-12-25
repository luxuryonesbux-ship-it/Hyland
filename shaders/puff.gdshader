shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;
// Camera-facing puffs. Colours brighter than 1 are fire: they get a white-hot core and a ragged edge.
varying flat vec4 tint;
varying flat float seed;
float h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); float k = i.x + i.y * 57.0;
	return mix(mix(h1(k), h1(k + 1.0), f.x), mix(h1(k + 57.0), h1(k + 58.0), f.x), f.y);
}
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	tint = COLOR; seed = float(INSTANCE_ID) * 3.7;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float n = vn(p * 2.2 + seed) * 0.6 + vn(p * 5.0 + seed) * 0.4;
	float hot = step(1.01, max(tint.r, tint.g));
	float a = smoothstep(1.0, 0.15, r + (n - 0.5) * mix(0.75, 0.5, hot));
	float core = smoothstep(0.55, 0.0, r) * hot;
	ALBEDO = mix(tint.rgb * mix(0.80 + 0.3 * n, 1.0, hot), vec3(1.0, 0.95, 0.75), core);
	ALPHA = tint.a * a * mix(0.85, 1.0, hot);
}
