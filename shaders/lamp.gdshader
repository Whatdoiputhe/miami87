shader_type spatial;
global uniform float day;
uniform float gain = 2.0;
instance uniform float power = 1.0;
instance uniform float dent = 0.0;
varying flat float dead;
void vertex() {
	dead = step(.5, dent) * step(VERTEX.x, 0.0) * step(VERTEX.z, 0.0);
	VERTEX.z += dent * (.35 + .65 * smoothstep(.6, -2.0, VERTEX.z)) * .13 * smoothstep(-1.2, -2.2, VERTEX.z);
}
void fragment() { ALBEDO = COLOR.rgb * .6; ROUGHNESS = .2; EMISSION = COLOR.rgb * gain * power * (1.0 - dead) * (1.0 - smoothstep(.3, .6, day)); }
