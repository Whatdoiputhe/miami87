shader_type spatial;
render_mode depth_draw_never;
// One instance per mark. INSTANCE_CUSTOM: x kind (0 drops, 1 splash, 2 pool, 3 left shoe, 4 right shoe, 5 smear), y seed, z age 0..1, w strength.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying flat vec4 inst;
void vertex() { inst = INSTANCE_CUSTOM; }
void fragment() {
	vec2 p = UV - .5; float d = length(p) * 2.0;
	float n = texture(noise_tex, UV * .35 + inst.y * 7.3).r; float n2 = texture(noise_tex, UV * 1.3 + inst.y * 3.1).g;
	float a = 0.0; int kind = int(inst.x + .5);
	if (kind == 0) { vec2 g = UV * 5.0 + n * .4; vec2 f = fract(g) - .5; float r = fract(sin(dot(floor(g) + inst.y * 91.0, vec2(12.9, 78.2))) * 43758.5); a = step(length(f + (r - .5) * .4), .06 + .26 * r * r) * step(d, .95) * step(.45, r); }
	else if (kind == 1) a = smoothstep(.02, .10, .62 + (n - .5) * 1.2 + (n2 - .5) * .5 - d);
	else if (kind == 2) a = smoothstep(.0, .035, .80 + (n - .5) * .55 - d);
	else if (kind == 5) a = smoothstep(.05, .3, n2 + .25 - abs(p.x) * 2.2) * smoothstep(.5, .38, abs(p.y)) * smoothstep(.35, .6, texture(noise_tex, vec2(UV.x * 2.5, UV.y * .2 + inst.y)).b + .1);
	else if (kind == 6) {
		vec2 g = UV * 7.0 + n * .5; vec2 c = floor(g); float r = fract(sin(dot(c + inst.y * 57.0, vec2(12.9, 78.2))) * 43758.5); float keep = step(d * .75 + .28, r);
		a = keep * step(length(fract(g) - .5), .08 + .34 * r * r * (1.0 - d * .5));
		float col = floor(UV.x * 9.0); float rr = fract(sin(col * 91.7 + inst.y * 311.0) * 9731.3); float cx = (col + .5) / 9.0; float top = .42 + .1 * rr;
		a = max(a, step(.62, rr) * step(abs(UV.x - cx), .007) * step(top, UV.y) * step(UV.y, top + .5 * rr * rr));
	}
	else if (kind == 7) a = smoothstep(1.0, .8, d + (n2 - .5) * .5);
	else { vec2 q = p; q.x += (kind == 3 ? .04 : -.04) * sign(q.y); float sole = length(vec2(q.x * 2.6, (q.y + .14) * 1.5)); float heel = length(vec2(q.x * 3.0, (q.y - .30) * 3.2)); a = max(step(sole, .42), step(heel, .40)) * step(.25, fract(q.y * 14.0)) * smoothstep(.25, .5, n2 + .15); }
	float age = inst.z;
	ALBEDO = mix(vec3(.115, .004, .003), vec3(.055, .020, .010), age);
	if (kind == 7) { ALBEDO = mix(vec3(.02), vec3(.30, .28, .25), smoothstep(.25, .5, d)); age = 1.0; }
	ROUGHNESS = mix(.08, .85, smoothstep(.0, .35, age)); SPECULAR = .6;
	ALPHA = a * inst.w * mix(.96, .82, age);
}
