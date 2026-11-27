// 球波外壳：半透明加色球面 + 边缘辉光 + 经纬扫描网格
// 关键：按水平切片只保留靠近玩家高度的球带，俯视时呈现为一圈圈同心波环，
// 既不遮挡视野，也避免整球叠加造成的过曝。
// 切片厚度由 slice_half 连续控制（wave_field 滑块给出，6m ~ 4000m）：
// 小值只留玩家高度附近一条薄球带，俯视即同心波环；值大到超过可见半径后
// dy > slice_half 永不成立，整颗球面（含穹顶）完整可见。
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 wave_color : source_color = vec4(0.32, 0.92, 0.74, 1.0);
uniform float intensity : hint_range(0.0, 4.0) = 1.0;
uniform float rim_power : hint_range(0.5, 6.0) = 2.6;
uniform float grid_lon = 48.0;
uniform float grid_lat = 24.0;
uniform float slice_y = 0.0;      // 切片中心高度（世界 Y）
uniform float slice_half = 30.0;  // 切片半厚度

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float dy = abs(wpos.y - slice_y);
	if (dy > slice_half) {
		discard;
	}
	// 切片边缘渐隐，避免生硬的裁切断口
	float band = 1.0 - smoothstep(slice_half * 0.30, slice_half, dy);

	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(1.0 - ndv, rim_power);

	// 经线与纬线：纬线在俯视切片里正好成为一圈圈同心环
	float lon = step(1.0 - 0.050, fract(UV.x * grid_lon));
	float lat = step(1.0 - 0.075, fract(UV.y * grid_lat));
	float g = max(lon, lat);

	float a = (rim * 0.30 + g * 0.60) * band;
	ALBEDO = wave_color.rgb * (0.70 + 1.15 * g);
	ALPHA = clamp(a * intensity, 0.0, 1.0);
}
