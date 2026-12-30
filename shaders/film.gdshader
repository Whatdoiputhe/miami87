shader_type canvas_item;
// Worn-tape look: soft edges, grain, colour bleed, vignette. Strain and blackout come from the body, not a meter.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float grain = .06;
uniform float strain = 0.0;     // stress and fatigue: edges close in, colours drain
uniform float pain = 0.0;
uniform float black = 0.0;
uniform float bright = 1.0;
void fragment() {
	vec2 uv = SCREEN_UV; vec2 p = uv - .5;
	float r2 = dot(p, p);
	uv += p * r2 * (.03 + .05 * strain * sin(TIME * 1.3));
	vec2 off = p * (.0012 + .004 * r2 + .006 * strain * r2 + .006 * pain);
	vec3 c = vec3(texture(screen, uv + off).r, texture(screen, uv).g, texture(screen, uv - off).b);
	vec2 px = SCREEN_PIXEL_SIZE * 1.6;
	vec3 blur = (texture(screen, uv + px).rgb + texture(screen, uv - px).rgb + texture(screen, uv + vec2(px.x, -px.y)).rgb + texture(screen, uv + vec2(-px.x, px.y)).rgb) * .25;
	c = mix(c, blur, .30);
	c *= bright;
	float l = dot(c, vec3(.3, .59, .11));
	c = mix(vec3(l), c, .90 - .45 * strain - .2 * pain);
	c = mix(c, c * vec3(1.04, 1.0, .92) + vec3(.010, .008, .016), .8);
	c = c * 1.05 - .012;
	vec2 g = floor(FRAGCOORD.xy / 1.5);
	float n = fract(sin(dot(g + fract(TIME * 7.31) * 173.0, vec2(12.9898, 78.233))) * 43758.5453) - .5;
	c += n * grain * (1.25 - l);
	c *= 1.0 - smoothstep(.10, .62 - .22 * strain, r2) * (.75 + .2 * strain);
	c = mix(c, c * vec3(1.0, .55, .5), pain * smoothstep(.05, .4, r2));
	COLOR = vec4(c * (1.0 - black), 1.0);
}
