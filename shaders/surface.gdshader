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
uniform float mirror = 0.0;       // how much sky a polished surface shows
uniform float moves = 0.0;        // 1: rides on something, so no world-anchored dirt
instance uniform float power = 1.0;  // room lighting: tubes and lamps go dark with it
instance uniform float dent = 0.0;     // bent bodywork, worst at the nose
global uniform float wetness;
global uniform float day;
global uniform vec4 sky_tint : source_color;
varying vec3 wpos;
varying vec3 wnor;
void vertex() {
	if (dent > 0.0 && moves > .5) { vec3 c = floor(VERTEX * vec3(2.3, 3.1, 2.1) + .5); vec3 r = fract(sin(vec3(dot(c, vec3(12.9, 78.2, 37.7)), dot(c, vec3(39.3, 11.1, 83.2)), dot(c, vec3(73.1, 52.2, 9.7)))) * 43758.5) - .5; float w = dent * (.35 + .65 * smoothstep(.6, -2.0, VERTEX.z)) * step(.25, VERTEX.y); VERTEX += r * vec3(.10, .08, .16) * w; VERTEX.z += w * .10 * smoothstep(-1.2, -2.2, VERTEX.z); NORMAL = normalize(NORMAL + r * w * .7); }
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 uv = UV * scale;
	vec4 t = texture(albedo_tex, uv);
	vec3 n = texture(noise_tex, wpos.xz * .031 + wpos.y * .043).rgb;
	vec3 tint = COLOR.rgb;
	vec3 c = mix(tint * t.rgb * 1.18, t.rgb * tint, raw);
	c *= mix(.86 + .28 * n.r, 1.0, moves);
	float rough = clamp(t.a * gloss, .12, 1.0);
	float flat_up = smoothstep(.6, .95, wnor.y);
	float puddle = smoothstep(.42, .72, texture(noise_tex, wpos.xz * .047).g * .8 + texture(noise_tex, wpos.xz * .19).r * .2 + .25 * wetness - .20) * (1.0 - moves);
	float wet = wetness * outdoors * mix(.45, 1.0, flat_up);
	// Weather on walls: broad stains, runs below ledges, dirt splashed up from the pavement.
	float wall = outdoors * (1.0 - flat_up) * (1.0 - moves);
	float stain = texture(noise_tex, vec2(wpos.x + wpos.z, wpos.y * .8) * .021).g;
	float run = texture(noise_tex, vec2((wpos.x + wpos.z) * .11, wpos.y * .010)).b;
	c *= 1.0 - wall * (.17 * smoothstep(.36, .80, stain) + .13 * smoothstep(.55, .78, run) + .22 * (1.0 - smoothstep(.1, .9, wpos.y + stain * .5 - .2)));
	c *= 1.0 - .42 * wet;
	rough = mix(rough, mix(.40, .13, puddle * flat_up), wet);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = mix(.4, .75, wet);
	NORMAL_MAP = mix(texture(normal_tex, uv).rgb, vec3(.5, .5, 1.0), wet * puddle * flat_up);
	NORMAL_MAP_DEPTH = bump;
	AO = indoor_ambient * mix(1.0, .56, day * (1.0 - outdoors) * (1.0 - moves));  // the sky does not come in through the wall
	float glow = 1.0 - COLOR.a;
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 4.0);
	vec3 up = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, normalize(NORMAL)), 0.0)).xyz;
	float sheen = max(mirror * (.10 + .75 * fres) * smoothstep(-.10, .25, up.y), wet * puddle * flat_up * (.05 + .75 * fres));
	EMISSION = sheen * sky_tint.rgb * 1.3 + tint * mix(vec3(1.0), t.rgb, .6) * glow * glow_gain * (glow > .5 ? power : 1.0) + c * .035 * (1.0 - outdoors);
}
