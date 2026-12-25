shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Sculpted props: paint + AO, object-space normal delta + roughness, tint masks.
uniform sampler2D tex_a : filter_linear_mipmap;
uniform sampler2D tex_n : filter_linear_mipmap;
uniform sampler2D tex_m : filter_linear_mipmap, hint_default_transparent;
uniform bool has_m = false;
uniform bool hair = false;
uniform vec3 t0 : source_color = vec3(1.0);
uniform vec3 t1 : source_color = vec3(1.0);
uniform vec3 t2 : source_color = vec3(1.0);
uniform vec3 t3 : source_color = vec3(1.0);
varying mat3 mv;
varying vec3 vn;
varying vec3 inst;
void vertex() { mv = mat3(MODELVIEW_MATRIX); vn = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL); inst = pow(COLOR.rgb, vec3(2.2)); }
void fragment() {
	vec4 a = texture(tex_a, UV);
	a.rgb = pow(a.rgb, vec3(2.2));   // decoded here so both renderers agree
	vec4 n = texture(tex_n, UV);
	vec4 m = has_m ? texture(tex_m, UV) : vec4(0.0);
	float t = clamp(m.r + m.g + m.b + m.a, 0.0, 1.0);
	vec3 col = mix(a.rgb, (t0 * inst * m.r + t1 * m.g + t2 * m.b + t3 * m.a) * a.rgb / 0.2176, t);
	if (hair) n.rgb = mix(vec3(0.5), n.rgb, 0.45);      // calmer strands: no sparkle at a distance
	vec3 nn = normalize(normalize(vn) + normalize(mv[0]) * (n.r - 0.5) * 2.0 + normalize(mv[1]) * (n.g - 0.5) * 2.0 + normalize(mv[2]) * (n.b - 0.5) * 2.0);
	NORMAL = nn;
	ALBEDO = col * mix(0.32, 1.0, a.a);
	ROUGHNESS = hair ? 0.62 : n.a;
	// glossy paint = low roughness; bare metal is flagged by very low roughness + grey paint
	float shine = hair ? 0.0 : smoothstep(0.42, 0.2, n.a);
	METALLIC = shine * 0.55;
	SPECULAR = hair ? 0.32 : 0.5;
	float fr = pow(1.0 - clamp(dot(nn, VIEW), 0.0, 1.0), 4.0);
	EMISSION = (col * 0.12 + shine * 0.10) * fr * a.a;
}
