shader_type spatial;
render_mode cull_disabled;
// Sprays of leaves on flat cards. Normals point out of the crown, so a tree is lit like one round thing.
uniform sampler2D leaves : source_color, filter_linear_mipmap;
global uniform float wetness;
uniform float wind = .3;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = sin(TIME * 1.3 + w.x * .5 + w.z * .4) + .5 * sin(TIME * 3.1 + w.z * 1.7 + w.y);
	VERTEX += vec3(s * .035, abs(s) * -.012, s * .028) * (1.0 - COLOR.a) * (.5 + wind * 2.0);
}
void fragment() {
	vec4 t = texture(leaves, UV);
	float far = clamp(-VERTEX.z / 60.0, 0.0, 1.0);
	if (t.a < mix(.5, .22, far)) discard;
	ALBEDO = COLOR.rgb * t.rgb * 1.25;
	if (!FRONT_FACING) NORMAL = NORMAL;
	ROUGHNESS = mix(.72, .3, wetness); SPECULAR = .22;
	BACKLIGHT = COLOR.rgb * t.rgb * .55;
}
