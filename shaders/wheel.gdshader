shader_type spatial;
// All four wheels in one mesh. UV2 = hub (z, y), UV.x = hub x. They roll, and the front pair steers.
instance uniform float roll = 0.0;
instance uniform float steer = 0.0;
void vertex() {
	vec3 hub = vec3(UV.x, UV2.y, UV2.x);
	vec3 p = VERTEX - hub; float c = cos(roll); float s = sin(roll);
	mat3 r = mat3(vec3(1, 0, 0), vec3(0, c, s), vec3(0, -s, c));
	p = r * p; NORMAL = r * NORMAL;
	if (hub.z < 0.0) { float a = cos(steer); float b = sin(steer); mat3 t = mat3(vec3(a, 0, -b), vec3(0, 1, 0), vec3(b, 0, a)); p = t * p; NORMAL = t * NORMAL; }
	VERTEX = p + hub;
}
void fragment() { ALBEDO = COLOR.rgb; ROUGHNESS = .55; SPECULAR = .4; }
