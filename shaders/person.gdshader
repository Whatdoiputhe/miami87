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
uniform float gone = 0.0;        // days, not hours
uniform float mouth = 0.0;
uniform float seed = 0.0;
uniform float lids = 0.0;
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
		if (gone > 0.0) {
			vec3 worn = c * mix(vec3(.72, .78, .58), vec3(.34, .30, .26), smoothstep(.35, .75, texture(noise_tex, p.xy * 3.1 + p.z * 1.7).g));
			c = mix(c, worn, gone);
		}
		rough = .62;
		if (mouth > .02 && p.z < -.085) c = mix(c, vec3(.05, .012, .012), 1.0 - smoothstep(.75, 1.0, length(vec2(p.x / .019, (p.y - 1.604) / (.0085 * mouth)))));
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
		// Eyelids: a blink every few seconds, sometimes two.
		float t = TIME * .9 + seed; float beat = fract(sin(floor(t / 3.1) * 91.7 + seed) * 4375.5) * 2.4;
		float shut = max(lids, 1.0 - smoothstep(.05, .10, abs(mod(t, 3.1) - beat - .2)));
		if (p.y > mix(1.690, 1.650, shut)) c = mix(skin * .80, vec3(dot(skin, vec3(.3, .5, .2))), pallor * .7);
	}
	if (blood > 0.0) {
		// Front of the chest and the forearms first; the back stays mostly clean.
		float front = smoothstep(.06, -.08, p.z); float chest = smoothstep(.80, 1.05, p.y) * (1.0 - smoothstep(1.40, 1.62, p.y));
		float reach = max(front * chest, smoothstep(.34, .50, abs(p.x)) * (.42 + .34 * smoothstep(.60, .74, abs(p.x))));
		float spots = texture(noise_tex, p.xy * 1.7 + vec2(p.z, 0.0)).r * .55 + texture(noise_tex, p.xy * 7.0).g * .45;
		float m = smoothstep(.0, .07, spots * .55 + reach * .42 * blood + blood * .08 - .52) * step(.02, blood);
		vec3 wetred = mix(vec3(.17, .012, .009), vec3(.055, .010, .008), texture(noise_tex, p.xy * 12.0 + p.z * 6.0).b);
		c = mix(c, wetred, m * mix(.78, .95, spots));
		rough = mix(rough, .35, m);
	}
	c *= 1.0 - .35 * wet;
	ALBEDO = c;
	ROUGHNESS = mix(rough, .3, wet * .7);
	SPECULAR = .35;
	RIM = .0;
}
