shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear, repeat_disable;
uniform float amt = 0.0;
uniform float hurt = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	uv += vec2(sin(uv.y * 14.0 + TIME * 2.0), cos(uv.x * 11.0 + TIME * 1.7)) * 0.0065 * amt;
	float ca = 0.010 * amt * (0.6 + 0.4 * sin(TIME)) + 0.002 * hurt;
	vec3 col = vec3(texture(scr, uv + c * ca).r, texture(scr, uv).g, texture(scr, uv - c * ca).b);
	float a = TIME * 0.35;
	vec3 rot = mix(col, col.brg, 0.5 + 0.5 * sin(a));
	col = mix(col, rot, 0.22 * amt);
	float v = smoothstep(0.35, 0.85, length(c) * 1.25);
	col = mix(col, vec3(0.45, 0.02, 0.02), v * hurt);
	col *= 1.0 - v * 0.35 * amt;
	COLOR = vec4(col, 1.0);
}
