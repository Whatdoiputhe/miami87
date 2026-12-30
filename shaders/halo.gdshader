shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0, .6, .25, 1.0);
uniform float strength = .5;
uniform float cone = 0.0;
void vertex() {
	if (cone < .5) MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float d = length(UV - .5) * 2.0;
	float a = cone < .5 ? pow(max(1.0 - d, 0.0), 2.6) : pow(max(1.0 - UV.y, 0.0), 1.6) * .22 * pow(abs(dot(NORMAL, VIEW)), 1.5);
	ALBEDO = tint.rgb * a * strength;
}
