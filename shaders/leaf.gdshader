shader_type spatial;
render_mode cull_disabled;
// Palm fronds: COLOR.a is how freely the vertex moves.
global uniform float wetness;
uniform float wind = .3;
varying float side;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = sin(TIME * 1.1 + w.x * .3 + w.z * .21) + .5 * sin(TIME * 2.7 + w.z * .9);
	VERTEX += vec3(s * .16, abs(s) * -.05, s * .11) * (1.0 - COLOR.a) * (.35 + wind * 1.8);
}
void fragment() {
	float cut = abs(fract(UV.y * 13.0) - .5) * 2.0;
	if (UV.x > 0.0 && cut < UV.x * .78 - .1) discard;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = mix(.6, .25, wetness); SPECULAR = .3;
	BACKLIGHT = COLOR.rgb * .5;
}
