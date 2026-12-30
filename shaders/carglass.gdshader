shader_type spatial;
render_mode cull_back;
// Tinted from outside, clear from the driver's seat (back faces are culled).
global uniform vec4 sky_tint : source_color;
global uniform float day;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 up = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	ALBEDO = vec3(.02, .025, .028);
	EMISSION = sky_tint.rgb * smoothstep(-.1, .7, up.y) * (.10 + .55 * f) * (.15 + .85 * day);
	ROUGHNESS = .12; SPECULAR = .6;
	ALPHA = .62 + .3 * f;
}
