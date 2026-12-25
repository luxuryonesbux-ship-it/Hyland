shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
global uniform float night;
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(1.0, 0.68, 0.34) * pow(max(0.0, 1.0 - r), 1.7) * 0.42 * night;
}
