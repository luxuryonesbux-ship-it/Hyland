shader_type sky;
render_mode use_half_res_pass;
uniform vec3 top : source_color = vec3(0.3, 0.45, 0.65);
uniform vec3 mid : source_color = vec3(0.7, 0.7, 0.7);
uniform vec3 hor : source_color = vec3(1.0, 0.75, 0.5);
uniform vec3 ground : source_color = vec3(0.3, 0.3, 0.3);
uniform float stars = 0.0;
uniform float cloud = 0.4;
float hash(vec2 p) { p = fract(p * vec2(0.3183, 0.3679)); p += dot(p, p + 19.19); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void sky() {
	float y = EYEDIR.y;
	vec3 c = mix(hor, mid, smoothstep(0.0, 0.22, y));
	c = mix(c, top, smoothstep(0.18, 0.75, y));
	if (y > 0.02) {
		vec2 q = EYEDIR.xz / (y + 0.18);
		float n = noise(q * 0.9 + TIME * 0.004) * 0.6 + noise(q * 2.3) * 0.28 + noise(q * 5.0) * 0.12;
		float k = smoothstep(0.62 - cloud * 0.4, 0.95, n) * smoothstep(0.02, 0.25, y);
		c = mix(c, mix(hor, vec3(dot(mid, vec3(0.33)) + 0.12), 0.5) * 1.05, k * 0.75);
		vec2 sp = floor(EYEDIR.xz / (abs(y) + 0.6) * 230.0);
		c += step(0.9978, hash(sp)) * stars * smoothstep(0.1, 0.4, y) * (1.0 - k);
	}
	c = mix(c, ground, smoothstep(0.0, -0.12, y));
	if (LIGHT0_ENABLED) {
		float s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		c += LIGHT0_COLOR * (pow(s, 8.0) * 0.12 + smoothstep(0.9993, 0.9996, s) * 1.5) * step(-0.02, y);
	}
	COLOR = c;
}
