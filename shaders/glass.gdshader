shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
global uniform vec4 sky_tint : source_color;
global uniform float day;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
void fragment() {
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	float dirt = texture(noise_tex, UV * .3).r;
	ALBEDO = vec3(.04);
	EMISSION = sky_tint.rgb * day * (.10 + .6 * f);
	ROUGHNESS = .06; SPECULAR = .8;
	ALPHA = clamp(.05 + .30 * f + .10 * dirt * dirt + .12 * day, 0.0, .7);
}
