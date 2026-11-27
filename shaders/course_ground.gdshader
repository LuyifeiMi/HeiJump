shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 base_color : source_color = vec4(0.020, 0.038, 0.048, 1.0);
uniform vec4 line_color : source_color = vec4(0.115, 0.290, 0.255, 1.0);
uniform vec4 major_color : source_color = vec4(0.230, 0.560, 0.470, 1.0);
uniform vec2 focus_xz = vec2(0.0);
uniform float rock_switch_z = -110.0;
varying vec3 wpos;

void vertex() {
    wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float grid_line(vec2 p, float c) {
    vec2 q = p / c;
    vec2 g = abs(fract(q - 0.5) - 0.5) / max(fwidth(q), vec2(0.000001));
    return 1.0 - min(min(g.x, g.y), 1.0);
}

void fragment() {
    float minor = grid_line(wpos.xz, 10.0);
    float major = grid_line(wpos.xz, 50.0);
    float fade = 1.0 - smoothstep(170.0, 520.0, length(wpos.xz - focus_xz));
    bool blue = wpos.z <= rock_switch_z;
    vec3 rock = blue ? vec3(0.025, 0.10, 0.27) : vec3(0.28, 0.055, 0.035);
    vec3 grid = blue ? vec3(0.10, 0.40, 0.78) : vec3(0.76, 0.23, 0.14);
    vec3 col = mix(rock, grid, minor * 0.28 + major * 0.35);
    float boundary = 1.0 - smoothstep(0.4, 1.4, abs(wpos.z - rock_switch_z));
    col = mix(col, vec3(1.0, 0.76, 0.35), boundary * 0.95);
    ALBEDO = mix(base_color.rgb * 0.55, col, fade);
}
