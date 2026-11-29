shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float shell_radius = 1.0;
uniform float pixel_size = 1.25;
uniform float strength = 0.7;
uniform float fraction = 1.0;
uniform bool near_detail = false;
uniform vec3 near_normal = vec3(0.0,0.0,1.0);
varying float intensity;
void vertex() {
	vec3 direction = normalize(VERTEX);
	// Keep the large shell, and distribute a subset over the visible spherical cap.
	if (near_detail && COLOR.r > 0.46) {
		vec3 pole = normalize(near_normal);
		vec3 ref = abs(pole.y) < 0.94 ? vec3(0.,1.,0.) : vec3(1.,0.,0.);
		vec3 right = normalize(cross(ref,pole));
		vec3 up = cross(pole,right);
		float cap = min(1.4,220.0 / shell_radius);
		float cs = 1.0 - (1.0 - cos(cap)) * (direction.y*0.5+0.5);
		float lateral = sqrt(max(0.0,1.0-cs*cs));
		vec2 az = normalize(direction.xz);
		direction = cs*pole + lateral*(right*az.x + up*az.y);
	}
	VERTEX = direction * shell_radius;
	float limb = 1.0 - abs((mat3(MODELVIEW_MATRIX) * direction).z);
	float energy = COLOR.r;
	intensity = (0.19 + 0.56 * energy * energy + 0.67 * pow(limb,3.0)) * (0.30 + 0.70 * energy);
	intensity *= step(COLOR.g,fraction);
	POINT_SIZE = pixel_size * (0.75 + 0.95 * energy * energy);
}
void fragment() {
	vec2 p = POINT_COORD * 2.0 - 1.0;
	float r = dot(p,p);
	if (r > 1.0) { discard; }
	ALBEDO = vec3(0.94,0.96,1.0);
	ALPHA = clamp(intensity * strength * exp(-1.65*r),0.,1.);
}
