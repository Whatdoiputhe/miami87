shader_type spatial;
// One draw per character. UV.x = region, UV.y/UV2 = rest-pose position, COLOR = painted shading.
uniform vec3 skin : source_color = vec3(.72, .50, .38);
uniform vec3 top : source_color = vec3(.8, .8, .75);
uniform vec3 top2 : source_color = vec3(.3, .4, .5);
uniform vec3 bottom : source_color = vec3(.2, .2, .28);
uniform vec3 hair : source_color = vec3(.10, .06, .04);
uniform vec3 shoe : source_color = vec3(.12, .10, .09);
uniform int pattern = 0;
uniform float blood = 0.0;
uniform float wet = 0.0;
uniform float pallor = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D cloth : filter_linear_mipmap, repeat_enable;

void fragment() {
	int region = int(UV.x + .5);
	vec3 p = vec3(UV2.x, UV.y, UV2.y);
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	vec3 n = texture(noise_tex, p.xy * 2.3 + p.z).rgb;
	vec3 c = paint;
	float rough = .9;
	if (region == 0) {
		c = skin * paint * (.90 + .2 * n.r);
		float grey = dot(c, vec3(.3, .5, .2));
		c = mix(c, vec3(grey) * vec3(1.02, 1.05, .98) + .03, pallor);
		rough = .62;
	} else if (region == 1 || region == 2) {
		vec3 base = region == 1 ? top : bottom;
		if (region == 1) {
			if (pattern == 1) base = mix(base, top2, step(.5, fract(p.y * 14.0)));
			if (pattern == 2) base = mix(base, top2, .5 * (step(.7, fract(p.y * 11.0)) + step(.7, fract(p.x * 11.0))));
			if (pattern == 3) {
				vec2 g = vec2(p.x + p.z, p.y) * 13.0;
				g.x += step(1.0, mod(g.y, 2.0)) * .5;
				vec2 f = fract(g) - .5;
				float petal = .27 + .09 * cos(atan(f.y, f.x) * 5.0 + floor(g.y) * 2.0);
				base = mix(base, mix(base, top2, .75), step(length(f), petal));
			}
			if (pattern == 4) base = mix(base, top2, step(.035, abs(abs(p.x) - .07)) < .5 ? .6 : 0.0);
		}
		vec3 weave = texture(cloth, p.xy * 5.0 + p.z * 3.0).rgb;
		c = base * paint * (.62 + .55 * weave.r) * (.88 + .24 * n.r);
	} else if (region == 3) {
		c = hair * paint * (.75 + .5 * n.g);
		rough = .55;
	} else if (region == 4) {
		c = shoe * paint;
		rough = .5;
	} else {
		rough = .35;
	}
	if (blood > 0.0) {
		float reach = smoothstep(.75, 1.35, p.y) * (p.z < .03 ? 1.0 : .45);
		float spots = texture(noise_tex, p.xy * 3.1 + vec2(p.z * 2.0, 0.0)).r * .6 + texture(noise_tex, p.xy * 9.0).g * .4;
		float m = smoothstep(1.0 - blood * .62, 1.0 - blood * .62 + .06, spots + reach * .30 - .10) * step(.02, blood);
		c = mix(c, vec3(.10, .006, .005), m * .92);
		rough = mix(rough, .35, m);
	}
	c *= 1.0 - .35 * wet;
	ALBEDO = c;
	ROUGHNESS = mix(rough, .3, wet * .7);
	SPECULAR = .35;
	RIM = .0;
}
