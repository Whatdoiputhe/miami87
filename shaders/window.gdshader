shader_type spatial;
// Windows seen from outside. UV2.x is a per-window number: the window is lit when it falls under lit_share.
uniform sampler2D albedo_tex : filter_linear_mipmap;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
global uniform float lit_share;
global uniform float day;
global uniform vec4 sky_tint : source_color;
void fragment() {
	vec4 t = texture(albedo_tex, UV);
	float frame = smoothstep(.6, .75, t.r);
	float on = step(UV2.x, lit_share) * (1.0 - frame);
	vec3 warm = mix(vec3(1.0, .62, .28), mix(vec3(.75, .88, 1.0), vec3(1.0, .80, .52), step(.12, fract(UV2.x * 31.0))), fract(UV2.x * 7.0));
	float room = .55 + .6 * texture(noise_tex, UV * .23 + UV2.x * 5.0).r;
	float blinds = mix(1.0, .55 + t.r, step(UV.y, .53));
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(vec3(.02, .025, .03) + t.rgb * .15, COLOR.rgb * .8, frame);
	ROUGHNESS = mix(.12, .7, frame);
	EMISSION = warm * room * blinds * on * 1.15 + (1.0 - frame) * (1.0 - on) * sky_tint.rgb * (.10 + .55 * f) * day;
	SPECULAR = .6;
}
