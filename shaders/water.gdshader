shader_type spatial;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
global uniform float day;
global uniform vec4 sky_tint : source_color;
varying vec3 w;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (w.x < 100.0) VERTEX.y += sin(w.x * .4 + TIME * .7) * .03; else VERTEX.y += (sin(w.x * .32 + TIME * .9 + sin(w.z * .05)) * .10 + sin(w.z * .11 + TIME * .5) * .06) * smoothstep(158.0, 185.0, w.x);
}
void fragment() {
	vec2 p = w.xz;
	vec3 a = texture(noise_tex, p * .06 + vec2(-TIME * .016, TIME * .004)).rgb;
	vec3 b = texture(noise_tex, p * .17 + vec2(-TIME * .025, -TIME * .008)).rgb;
	vec2 slope = (a.rg + b.gr - 1.0) * .55;
	NORMAL = normalize((VIEW_MATRIX * vec4(slope.x, 1.0, slope.y, 0.0)).xyz);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float shore = 1.0 - smoothstep(158.0, 171.0, w.x);
	float swell = sin((w.x - 158.0) * .62 + TIME * .85 + a.r * 4.0) * .5 + .5;
	float cut = step(473.5, w.z) * step(w.z, 560.0);  // the harbour mouth: deep, no surf
	float bay = max(step(w.x, 100.0), cut * (1.0 - smoothstep(100.0, 260.0, w.x)));
	float foam = (1.0 - bay) * (1.0 - cut) * (smoothstep(.86, 1.0, swell + shore * .12) * shore * smoothstep(.25, .6, b.b) + smoothstep(159.8, 158.0, w.x + sin(TIME * .55 + w.z * .06) * 1.1) * .8);
	vec3 deep = mix(vec3(.004, .010, .016), mix(vec3(.05, .34, .36), vec3(.02, .17, .27), smoothstep(160.0, 210.0, w.x)), day);
	deep = mix(deep, mix(vec3(.006, .011, .014), vec3(.03, .13, .15), day), bay);
	ALBEDO = mix(deep, vec3(.75, .8, .8) * (.12 + .88 * day), clamp(foam, 0.0, 1.0));
	EMISSION = sky_tint.rgb * f * .55 * (.15 + .85 * day) * (1.0 - foam);
	ROUGHNESS = mix(.09, .8, foam); SPECULAR = .7;
}
