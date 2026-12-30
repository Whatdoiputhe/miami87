shader_type spatial;
render_mode unshaded;
// Tubes. COLOR.a below .5 flickers.
global uniform float day;
void fragment() {
	float f = 1.0;
	if (COLOR.a < .5) f = step(.32, fract(sin(floor(TIME * 13.0) * 12.99 + COLOR.a * 91.0) * 43758.5)) * .9 + .1;
	vec3 c = COLOR.rgb;
	float core = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(c * .16 + .05, (c * 1.5 + vec3(.55) * core) * f, 1.0 - .72 * day);
}
