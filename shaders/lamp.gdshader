shader_type spatial;
global uniform float day;
uniform float gain = 2.0;
instance uniform float power = 1.0;
void fragment() { ALBEDO = COLOR.rgb * .6; ROUGHNESS = .2; EMISSION = COLOR.rgb * gain * power * (1.0 - smoothstep(.3, .6, day)); }
