// Complete analytic sphere. No height slice, ground ring or angular clipping.
// Ray/sphere intersections avoid kilometre-scale tessellation error.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform vec3 wave_center = vec3(0.0);
uniform float wave_radius = 1.0;
uniform vec4 wave_color : source_color = vec4(0.3, 0.8, 1.0, 1.0);
uniform float strength = 1.0;
uniform vec3 viewer_position = vec3(0.0);
varying vec2 clip_xy;

void vertex() {
    clip_xy = VERTEX.xy;
    POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float shell_surface(vec3 normal, vec3 ray) {
    vec2 globe_uv = vec2(atan(normal.z, normal.x) / 6.2831853 + 0.5,
                        asin(clamp(normal.y, -1.0, 1.0)) / 3.1415927 + 0.5);
    vec2 grid = globe_uv * vec2(24.0, 12.0) * clamp(wave_radius / 250.0, 1.0, 40.0);
    vec2 nearest_line = abs(fract(grid + 0.5) - 0.5);
    vec2 width = clamp(fwidth(grid) * 1.15, vec2(0.003), vec2(0.08));
    vec2 lines = 1.0 - smoothstep(width * 0.35, width * 1.15, nearest_line);
    float wire = max(lines.x, lines.y);
    float rim = pow(1.0 - abs(dot(normal, ray)), 2.2);
    return 0.006 + wire * 0.24 + rim * 0.14;
}

float surface_visibility(float distance_to_surface) {
    float local_gain = 1.0 / (1.0 + distance_to_surface / 160.0);
    return mix(1.0, local_gain, smoothstep(250.0, 1500.0, wave_radius));
}

float nearby_surface_guide(vec3 hit_point) {
    float nearby = 1.0 - smoothstep(60.0, 220.0, distance(hit_point, viewer_position));
    float height_cell = abs(fract((hit_point.y - viewer_position.y) / 10.0 + 0.5) - 0.5) * 10.0;
    float guide = 1.0 - smoothstep(0.15, 0.65, height_cell);
    return nearby * (0.025 + guide * 0.90 * smoothstep(250.0, 1500.0, wave_radius));
}

void fragment() {
    vec4 view_point = INV_PROJECTION_MATRIX * vec4(clip_xy, 0.5, 1.0);
    vec3 view_ray = normalize(view_point.xyz / view_point.w);
    vec3 ray = normalize((INV_VIEW_MATRIX * vec4(view_ray, 0.0)).xyz);
    vec3 origin = INV_VIEW_MATRIX[3].xyz;
    vec3 offset = origin - wave_center;
    float b = dot(offset, ray);
    float discriminant = b * b - dot(offset, offset) + wave_radius * wave_radius;
    if (discriminant < 0.0) {
        discard;
    }
    float root = sqrt(max(discriminant, 0.0));
    float enter = -b - root;
    float leave = -b + root;
    if (leave <= 0.0) {
        discard;
    }
    vec3 back_normal = normalize(origin + ray * leave - wave_center);
    float alpha = shell_surface(back_normal, ray) * (0.28 + step(enter, 0.0) * 0.42) * surface_visibility(leave);
    if (enter > 0.0) {
        vec3 front_normal = normalize(origin + ray * enter - wave_center);
        alpha += shell_surface(front_normal, ray) * surface_visibility(enter);
        alpha += nearby_surface_guide(origin + ray * enter);
    } else {
        alpha += nearby_surface_guide(origin + ray * leave);
    }
    ALBEDO = wave_color.rgb;
    ALPHA = clamp(alpha * strength, 0.0, 0.42);
}
