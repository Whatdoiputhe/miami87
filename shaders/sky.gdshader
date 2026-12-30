shader_type sky;
uniform vec3 sun_dir = vec3(0, 1, 0);
uniform vec3 moon_dir = vec3(0, 1, 0);
uniform float day = 1.0;       // 0 night, 1 full day
uniform float dusk = 0.0;      // strongest when the sun is near the horizon
uniform float cloud = .3;
uniform float flash = 0.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
void sky() {
	vec3 d = EYEDIR;
	float h = clamp(d.y, 0.0, 1.0);
	vec3 zen = mix(vec3(.016, .014, .034), vec3(.10, .27, .58), day);
	vec3 hor = mix(vec3(.092, .062, .098), vec3(.58, .72, .82), day);
	float toward = pow(clamp(dot(normalize(d.xz + 1e-4), normalize(sun_dir.xz + 1e-4)) * .5 + .5, 0.0, 1.0), 2.0);
	vec3 sunset = mix(vec3(.42, .16, .26), vec3(1.0, .42, .13), toward);
	hor = mix(hor, sunset, dusk * (.35 + .65 * toward));
	zen = mix(zen, vec3(.16, .14, .32), dusk * .7);
	vec3 c = mix(hor, zen, pow(h, mix(.60, .48, day)));
	vec2 uv = d.xz / max(d.y + .12, .05);
	float n = texture(noise_tex, uv * .045 + TIME * .0006).r * .6 + texture(noise_tex, uv * .13 - TIME * .0009).g * .4;
	float cl = smoothstep(.72 - cloud * .55, .95 - cloud * .30, n + .08) * smoothstep(.0, .22, d.y);
	vec3 lit = mix(vec3(.072, .054, .074), vec3(.88, .88, .88) * mix(1.0, .45, cloud), day);
	lit = mix(lit, mix(vec3(.45, .22, .32), vec3(1.0, .5, .28), toward), dusk * .8);
	c = mix(c, lit, cl * .85);
	float s = dot(d, sun_dir);
	c += vec3(1.0, .82, .55) * (smoothstep(.9994, .9998, s) * 4.0 + pow(max(s, 0.0), 180.0) * .35) * (1.0 - cl) * step(-.02, sun_dir.y);
	float m = dot(d, moon_dir);
	c += vec3(.85, .88, .95) * smoothstep(.99975, .9999, m) * (1.0 - cl) * (1.0 - day);
	vec2 g = d.xz / (abs(d.y) + .3) * 90.0;
	float star = step(.9965, fract(sin(dot(floor(g), vec2(12.9898, 78.233))) * 43758.5453)) * smoothstep(.45, .0, length(fract(g) - .5));
	c += star * .7 * (1.0 - day) * (1.0 - cl) * smoothstep(.05, .3, d.y) * (1.0 - dusk);
	c += vec3(.5, .55, .7) * flash * (.4 + cl);
	COLOR = c;
}
