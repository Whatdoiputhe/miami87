shader_type spatial;
// World surfaces. COLOR.rgb tints; COLOR.a below 1 makes the surface glow by that much.
uniform sampler2D albedo_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float scale = .5;
uniform float bump = .7;
uniform float gloss = 1.0;
uniform float outdoors = 0.0;     // 1: gets wet and dirty with the weather
uniform float indoor_ambient = 1.0;
uniform float glow_gain = 2.6;
uniform float raw = 0.0;          // 1: the texture carries its own colours
global uniform float wetness;
varying vec3 wpos;
varying vec3 wnor;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 uv = UV * scale;
	vec4 t = texture(albedo_tex, uv);
	vec3 n = texture(noise_tex, wpos.xz * .031 + wpos.y * .043).rgb;
	vec3 tint = COLOR.rgb;
	vec3 c = mix(tint * t.rgb * 1.18, t.rgb * tint, raw);
	c *= .86 + .28 * n.r;
	float rough = clamp(t.a * gloss, .12, 1.0);
	float flat_up = smoothstep(.6, .95, wnor.y);
	float puddle = smoothstep(.56, .66, texture(noise_tex, wpos.xz * .047).g + .25 * wetness - .22);
	float wet = wetness * outdoors * mix(.45, 1.0, flat_up);
	// Rain streaks and grime run down walls.
	float streak = texture(noise_tex, vec2(wpos.x + wpos.z, wpos.y * .06) * .35).b;
	c *= 1.0 - outdoors * (1.0 - flat_up) * .30 * smoothstep(.45, .8, streak);
	c *= 1.0 - .42 * wet;
	rough = mix(rough, mix(.34, .10, puddle * flat_up), wet);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = mix(.4, .75, wet);
	NORMAL_MAP = mix(texture(normal_tex, uv).rgb, vec3(.5, .5, 1.0), wet * puddle * flat_up);
	NORMAL_MAP_DEPTH = bump;
	AO = indoor_ambient;
	EMISSION = tint * mix(vec3(1.0), t.rgb, .6) * (1.0 - COLOR.a) * glow_gain + c * .035 * (1.0 - outdoors);
}
