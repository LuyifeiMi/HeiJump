// 参考面网格：以世界坐标绘制 10m 主网格 + 50m 粗网格
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 base_color : source_color = vec4(0.020, 0.038, 0.048, 1.0);
uniform vec4 line_color : source_color = vec4(0.115, 0.290, 0.255, 1.0);
uniform vec4 major_color : source_color = vec4(0.230, 0.560, 0.470, 1.0);
uniform float cell = 10.0;
uniform float major_every = 5.0;
uniform float fade_start = 240.0;
uniform float fade_end = 620.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float grid_line(vec2 p, float c) {
	vec2 q = p / c;
	vec2 g = abs(fract(q - 0.5) - 0.5) / max(fwidth(q), vec2(1e-6));
	return 1.0 - min(min(g.x, g.y), 1.0);
}

void fragment() {
	float minor = grid_line(wpos.xz, cell);
	float major = grid_line(wpos.xz, cell * major_every);

	float d = length(wpos.xz);
	float fade = 1.0 - clamp((d - fade_start) / (fade_end - fade_start), 0.0, 1.0);

	vec3 col = base_color.rgb;
	col = mix(col, line_color.rgb, minor * 0.85);
	col = mix(col, major_color.rgb, major);
	// 远处整体压暗，形成纵深；不做透明以避免排序问题
	col = mix(base_color.rgb * 0.55, col, fade);

	ALBEDO = col;
}
