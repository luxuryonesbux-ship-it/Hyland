shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_schlick_ggx;
// People. Skinning happens right here from a plain uniform array: no Skeleton3D, no transform
// feedback, which keeps the Pixel 10's PowerVR driver out of trouble.
uniform vec4 bones[99];                 // 33 bones, three rows each
uniform sampler2D tex_a : filter_linear_mipmap;      // paint + AO
uniform sampler2D tex_n : filter_linear_mipmap;                    // object-space normal delta + roughness
uniform sampler2D tex_m : filter_linear_mipmap;                    // tint masks: skin, top, bottom, accent
uniform vec3 skin : source_color = vec3(0.85, 0.62, 0.47);
uniform vec3 top : source_color = vec3(0.3, 0.45, 0.7);
uniform vec3 bottom : source_color = vec3(0.2, 0.25, 0.4);
uniform vec3 accent : source_color = vec3(0.2, 0.13, 0.08);
uniform vec4 glow : source_color = vec4(0.0);
uniform int hide_a = 0;                 // bones 0-29 to cut away, bitmask
uniform int hide_b = 0;                 // bones 30+
uniform float gore = 0.0;
uniform vec4 wounds[8];
uniform int nw = 0;
varying mat3 sk;
varying float cut;
varying vec3 rest;

float hid(int i) { return i < 30 ? float((hide_a >> i) & 1) : float((hide_b >> (i - 30)) & 1); }
void vertex() {
	int p = int(CUSTOM0.x + 0.5);
	int i0 = p % 64; int i1 = p / 64; int i2 = int(CUSTOM0.y + 0.5);
	float w1 = CUSTOM0.z; float w2 = CUSTOM0.w; float w0 = 1.0 - w1 - w2;
	cut = 0.0;
	if ((hide_a | hide_b) != 0) {
		float h0 = hid(i0); float h1 = hid(i1); float h2 = hid(i2);
		cut = h0 * w0 + h1 * w1 + h2 * w2;
		if (cut < 0.98) {          // keep only what is still attached, so nothing stretches
			float k = 1.0 / (1.0 - cut);
			w0 *= (1.0 - h0) * k; w1 *= (1.0 - h1) * k; w2 *= (1.0 - h2) * k;
		}
	}
	vec4 r0 = bones[i0 * 3] * w0 + bones[i1 * 3] * w1 + bones[i2 * 3] * w2;
	vec4 r1 = bones[i0 * 3 + 1] * w0 + bones[i1 * 3 + 1] * w1 + bones[i2 * 3 + 1] * w2;
	vec4 r2 = bones[i0 * 3 + 2] * w0 + bones[i1 * 3 + 2] * w1 + bones[i2 * 3 + 2] * w2;
	rest = VERTEX;
	vec4 v = vec4(VERTEX, 1.0);
	VERTEX = vec3(dot(r0, v), dot(r1, v), dot(r2, v));
	mat3 rot = mat3(vec3(r0.x, r1.x, r2.x), vec3(r0.y, r1.y, r2.y), vec3(r0.z, r1.z, r2.z));
	NORMAL = normalize(rot * NORMAL);
	sk = mat3(MODELVIEW_MATRIX) * rot;
}
void fragment() {
	if (cut > 0.5) discard;
	vec4 a = texture(tex_a, UV);
	a.rgb = pow(a.rgb, vec3(2.2));   // decoded here so both renderers agree
	vec4 n = texture(tex_n, UV);
	vec4 m = texture(tex_m, UV);
	vec3 tint = skin * m.r + top * m.g + bottom * m.b + accent * m.a;
	float t = clamp(m.r + m.g + m.b + m.a, 0.0, 1.0);
	// paint is authored around 0.5 = "exactly the tint colour" (0.21760 once linearised)
	vec3 col = mix(a.rgb, tint * a.rgb / 0.2176, t);
	vec3 nn = normalize(NORMAL + sk * ((n.rgb - 0.5) * 2.0));
	float ao = a.a;
	col *= mix(vec3(ao * ao), vec3(1.0), mix(vec3(ao), vec3(0.72, 0.42, 0.34) * ao + (1.0 - vec3(0.72, 0.42, 0.34)) * ao * ao, m.r) );
	for (int i = 0; i < nw; i++) {
		float d = distance(rest, wounds[i].xyz) / wounds[i].w;
		float e = d + 0.22 * sin(rest.y * 170.0 + float(i) * 3.0) * sin(rest.x * 190.0 + rest.z * 160.0);
		col = mix(col, vec3(0.20, 0.004, 0.008), smoothstep(1.7, 0.9, e) * 0.9);
		col = mix(col, vec3(0.025, 0.0, 0.002), smoothstep(0.55, 0.3, d));
		float drip = smoothstep(0.35, 0.1, abs(rest.x - wounds[i].x) / wounds[i].w + abs(rest.z - wounds[i].z) / wounds[i].w * 0.3) * smoothstep(-9.0, 0.0, (rest.y - wounds[i].y) / wounds[i].w) * step(rest.y, wounds[i].y);
		col = mix(col, vec3(0.24, 0.005, 0.01), drip * 0.8);
	}
	if (gore > 0.0 && cut > 0.12) col = mix(col, vec3(0.25, 0.005, 0.01), smoothstep(0.12, 0.4, cut));
	NORMAL = nn;
	ALBEDO = col;
	ROUGHNESS = n.a;
	SPECULAR = 0.42;
	// a little warm light bleeding through skin at grazing angles
	float fr = pow(1.0 - clamp(dot(nn, VIEW), 0.0, 1.0), 3.0);
	EMISSION = col * fr * mix(0.10, 0.16, m.r) + glow.rgb * glow.a * (0.35 + fr);
}
