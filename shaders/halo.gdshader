shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
global uniform float night;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float a = pow(max(0.0, 1.0 - r), 3.0);
	ALBEDO = vec3(1.0, 0.72, 0.4) * (a * 0.8 + smoothstep(0.16, 0.05, r)) * night;
}
