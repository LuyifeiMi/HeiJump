extends Node3D
class_name WaveField

## 球波场：五座核钟每周期发出一族同心球壳（壳半径 = 10·(t−φ mod T) + k·λ）。
## 与任意球壳的三维距离 ≤ 1m 即暴露；旧洞在 1s 回填期内被任一球壳扫中同样暴露。
## 渲染三层：球壳本体（按层高切片）/ 潜行层截面的同心环 / 钟体与方位信标。
## 球壳可见厚度是一个**连续可调**的量（HUD 滑块 / 鼠标拖动 / --slice= / V 键两端快切），
## 判定逻辑完全不受影响：
##   薄端 slice_half = 6m    —— 只留玩家高度附近一条薄球带，俯视即一圈圈同心波环，不遮视野
##   厚端 slice_half = 4000m —— 大于 SHELL_VISIBLE_R(760m)，等于完全不裁剪，整颗球面（含穹顶）可见
## 中间任意值都是「球带 + 一定高度」的连续过渡，没有档位跳变。
## 任何厚度下 gap_at / window_gap / next_impact 的数学都是三维球面距离 |d-r|，与画面无关。

signal shell_emitted(clock_index: int)

const MAX_SHELLS := 9     # 每钟最多保留的可见壳数

## 球壳可见厚度（只影响画面，不参与任何判定）
const SLICE_HALF_MIN := 6.0        # 最薄球带半厚（米）：只留脚边一圈
const SLICE_HALF_MAX := 4000.0     # 最厚 = 不裁剪（远大于 SHELL_VISIBLE_R），整颗球面
const SLICE_HALF_DEFAULT := 24.0   # 默认：玩家高度 ±24m 的球带
const SLICE_GLOBAL_AT := 0.96      # 滑块比例 ≥ 此值即视为「全球面」（画面已基本无裁剪）
const SLICE_GAIN_FROM := 0.55      # 比例超过此值开始压低亮度（球面叠加层变多）
const GLOBAL_INTENSITY := 0.42     # 全球面时的过曝抑制系数

var slice_half := SLICE_HALF_DEFAULT   # 当前可见半厚（米），连续值

var clocks: Array = []
var t := 0.0
var period := 20.0
var focus := Vector3.ZERO

var _radius: Array = []        # i -> PackedFloat32Array（当前所有壳半径）
var _shell_pool: Array = []    # i -> Array[MeshInstance3D]
var _ring_im: ImmediateMesh
var _rings: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _shell_mesh: SphereMesh
var _last_r0: Array = []
var _speed_scale := 1.0

## 主题配色（深空雷达 / 工程蓝图）：只改视觉基调，不参与任何判定
var palette: Dictionary = {
	"id": "deepspace",
	"ring_tint": Color(0.45, 0.95, 0.85),
	"ring_mix": 0.0,
	"warn": Color(1.0, 0.42, 0.12),
}

func _ready() -> void:
	_shell_mesh = SphereMesh.new()
	_shell_mesh.radius = 1.0
	_shell_mesh.height = 2.0
	_shell_mesh.radial_segments = 56
	_shell_mesh.rings = 28

	_ring_im = ImmediateMesh.new()
	_rings = MeshInstance3D.new()
	_rings.mesh = _ring_im
	_rings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rings)

	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.vertex_color_use_as_albedo = true
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring_mat.no_depth_test = true

func setup(level: Dictionary) -> void:
	for c in clocks:
		for m in c.get("shells", []):
			if is_instance_valid(m):
				m.queue_free()
		for key in ["body", "beacon", "beacon_label"]:
			if c.has(key) and is_instance_valid(c[key]):
				c[key].queue_free()
	clocks.clear()
	_radius.clear()
	_shell_pool.clear()
	_last_r0.clear()

	period = float(level.get("period", 20.0))
	t = 0.0

	for entry in level.get("clocks", []):
		var cl: Dictionary = {
			"id": entry["id"],
			"name": entry.get("name", entry["id"]),
			"stratum": entry.get("stratum", ""),
			"pos": entry["pos"],
			"phase": float(entry["phase"]),
			"color": entry["color"],
			"shells": [],
		}
		cl["body"] = _build_clock_body(cl)
		var bc := _build_beacon(cl)
		cl["beacon"] = bc[0]
		cl["beacon_label"] = bc[1]

		var pool: Array = []
		for k in range(MAX_SHELLS):
			var mi := _build_shell(cl)
			mi.visible = false
			pool.append(mi)
		cl["shells"] = pool
		clocks.append(cl)
		_shell_pool.append(pool)
		_radius.append(PackedFloat32Array())
		_last_r0.append(-1.0)

	_recompute()
	_refresh_shells()
	_refresh_rings()

func _build_clock_body(cl: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = cl["pos"]
	add_child(root)
	var col: Color = cl["color"]

	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.0
	cyl.bottom_radius = 3.0
	cyl.height = 52.0
	cyl.radial_segments = 18
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r * 0.10, col.g * 0.12, col.b * 0.14, 1.0)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.30
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

	var disc := TorusMesh.new()
	disc.inner_radius = 4.4
	disc.outer_radius = 6.0
	disc.rings = 32
	disc.ring_segments = 8
	var dm := MeshInstance3D.new()
	dm.mesh = disc
	dm.rotation_degrees = Vector3(90, 0, 0)
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = col
	dmat.emission_enabled = true
	dmat.emission = col
	dmat.emission_energy_multiplier = 2.2
	dm.material_override = dmat
	dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(dm)

	var lab := Label3D.new()
	lab.text = "%s · %s" % [cl["id"], cl["name"]]
	lab.position = Vector3(0, 7.5, 0)
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.modulate = col
	lab.font_size = 88
	lab.pixel_size = 0.055
	lab.no_depth_test = true
	lab.outline_size = 16
	lab.outline_modulate = Color(0, 0, 0, 0.85)
	lab.render_priority = 10
	root.add_child(lab)
	return root

## 每钟在玩家当前水平面上的方位标记，带"该升还是该降"的高度差。
func _build_beacon(cl: Dictionary) -> Array:
	var col: Color = cl["color"]
	var root := Node3D.new()
	add_child(root)

	var tor := TorusMesh.new()
	tor.inner_radius = 6.2
	tor.outer_radius = 7.4
	tor.rings = 36
	tor.ring_segments = 6
	var mi := MeshInstance3D.new()
	mi.mesh = tor
	mi.rotation_degrees = Vector3(90, 0, 0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(col.r, col.g, col.b, 0.5)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.8
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

	var lab := Label3D.new()
	lab.text = str(cl["id"])
	lab.position = Vector3(0, 4.6, 0)
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.modulate = Color(col.r, col.g, col.b, 0.9)
	lab.font_size = 60
	lab.pixel_size = 0.07
	lab.no_depth_test = true
	lab.outline_size = 12
	lab.outline_modulate = Color(0, 0, 0, 0.8)
	root.add_child(lab)
	return [root, lab]

func _build_shell(cl: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _shell_mesh
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/wave_shell.gdshader")
	sm.set_shader_parameter("wave_color", cl["color"])
	mi.material_override = sm
	mi.position = cl["pos"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

# ---------------- 壳族数学 ----------------

## 该钟在当前时刻已发射出的相位偏移（参考站语义：o=0 时视为整周期，避免开局继承整段相位）
func _phase_offset(i: int) -> float:
	var o := fposmod(t - float(clocks[i]["phase"]), period)
	if o < 1e-4:
		o = period
	return o

## 该钟在当前时刻的全部壳半径
##
## 壳族模型：同一钟的壳半径构成 base + k·λ 的等差数列（λ = 周期 × 波速，即相邻两壳间距）。
## 其中 base 是本周期刚喷出那一壳，k ≥ 1 的项代表更早周期喷出的壳。
## 关键修正：壳半径不能超过 t·V——半径 r 的壳诞生于 t - r/V，若该时刻 < 0 则这壳
## 根本还没被喷出。此前 `t < phase 直接返回空` 会让整个壳族在 phase 时刻"凭空出现"，
## 一个半径上百米的壳会在瞬间凭空生成并扫过玩家（距离预算制下 bot 无法预测，实测导致
## 稳定被"看不见的壳"命中）。改为按诞生时刻过滤，既保留错峰起手，也消除这个跳变。
func _radii_of(i: int, tt: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var ph: float = float(clocks[i]["phase"])
	if tt - ph < 0.0:
		return out                       # 还没到点，本钟尚未喷出任何壳
	var max_r := tt * LevelData.V_WAVE   # 诞生时刻 >= 0 的壳，半径必 <= t·V
	var o := fposmod(tt - ph, period)
	if o < 1e-4:
		o = period
	var base := o * LevelData.V_WAVE
	var lam := period * LevelData.V_WAVE
	var r := base
	while r <= LevelData.SHELL_MAX_R:
		if r > max_r + 1e-3:
			break
		out.append(r)
		r += lam
		if out.size() >= MAX_SHELLS:
			break
	return out

func _recompute() -> void:
	for i in range(clocks.size()):
		_radius[i] = _radii_of(i, t)

func radii(i: int) -> PackedFloat32Array:
	return _radius[i] if i < _radius.size() else PackedFloat32Array()

## 任一时刻 tt 上，pos 与所有壳的最近三维间隙
func gap_at(pos: Vector3, tt: float) -> Dictionary:
	var best := 1.0e9
	var best_i := -1
	var best_r := 0.0
	for i in range(clocks.size()):
		var cp: Vector3 = clocks[i]["pos"]
		var d := pos.distance_to(cp)
		var rs := _radii_of(i, tt)
		for r in rs:
			var g := absf(d - r)
			if g < best:
				best = g
				best_i = i
				best_r = r
	return {"gap": best, "clock": best_i, "radius": best_r}

## 当前时刻的最近间隙
func sample(pos: Vector3) -> Dictionary:
	return gap_at(pos, t)

## 下一枚将要扫过 pos 的壳：返回剩余秒数与来源钟
func next_impact(pos: Vector3) -> Dictionary:
	var best_delta := 1.0e9
	var best_i := -1
	for i in range(clocks.size()):
		var cp: Vector3 = clocks[i]["pos"]
		var d := pos.distance_to(cp)
		var ph: float = float(clocks[i]["phase"])
		if t < ph:
			# 尚未起手
			var delta0 := (ph - t) + d / LevelData.V_WAVE
			if delta0 < best_delta:
				best_delta = delta0
				best_i = i
			continue
		var o := fposmod(t - ph, period)
		if o < 1e-4:
			o = period
		var r0 := o * LevelData.V_WAVE
		var lam := period * LevelData.V_WAVE
		var delta := 0.0
		if r0 <= d:
			# 当前壳还没到，等它到；它到了之后下一枚在 λ 之外
			delta = (d - r0) / LevelData.V_WAVE
			if delta <= 0.0:
				delta = lam / LevelData.V_WAVE
		else:
			var k := ceilf((r0 - d) / lam)
			delta = (r0 - d) / LevelData.V_WAVE + (k - 1.0) * (lam / LevelData.V_WAVE)
		if delta < best_delta:
			best_delta = delta
			best_i = i
	return {"delta": best_delta, "clock": best_i}

## 窗口 [t0, t1] 内的最小间隙（选点判据用）
func window_gap(pos: Vector3, span: float) -> float:
	var best := 1.0e9
	var steps := 10
	for k in range(steps + 1):
		var tt := t + span * float(k) / float(steps)
		var g := float(gap_at(pos, tt)["gap"])
		if g < best:
			best = g
	return best

# ---------------- 每帧 ----------------

func advance(dt: float) -> void:
	t += dt * _speed_scale
	for i in range(clocks.size()):
		var r0 := 0.0
		var rs := _radii_of(i, t)
		if rs.size() > 0:
			r0 = rs[0]
		if _last_r0[i] > r0 + 4.0:
			shell_emitted.emit(i)
		_last_r0[i] = r0
	_recompute()
	_refresh_shells()
	_refresh_rings()

func set_speed_scale(s: float) -> void:
	_speed_scale = s

## 切换主题配色：球壳与波环基调随之改变（预警橙红始终保留，属安全提示不随主题变化）
func set_palette(p: Dictionary) -> void:
	palette = p
	if clocks.is_empty():
		return
	_recompute()
	_refresh_shells()
	_refresh_rings()

## 滑块比例（0..1，对数刻度）↔ 可见半厚（米）：薄端变化细腻、厚端跨度大，拖起来才线性顺手
static func slice_ratio_to_half(r: float) -> float:
	return SLICE_HALF_MIN * pow(SLICE_HALF_MAX / SLICE_HALF_MIN, clampf(r, 0.0, 1.0))

static func slice_half_to_ratio(h: float) -> float:
	var v := clampf(h, SLICE_HALF_MIN, SLICE_HALF_MAX)
	return log(v / SLICE_HALF_MIN) / log(SLICE_HALF_MAX / SLICE_HALF_MIN)

func slice_ratio() -> float:
	return slice_half_to_ratio(slice_half)

func slice_is_global() -> bool:
	return slice_ratio() >= SLICE_GLOBAL_AT

## 设置可见半厚（米）：夹到 [6, 4000] 后立刻重推壳池与同心环参数，返回生效值
## 纯视觉量：只改 shader 的 slice_half 与亮度增益，绝不触碰 _radii_of / gap_at 的任何数学
func set_slice_half(v: float) -> float:
	slice_half = clampf(v, SLICE_HALF_MIN, SLICE_HALF_MAX)
	if not clocks.is_empty():
		_refresh_shells()
		_refresh_rings()
	return slice_half

## 按滑块比例设置（0 = 最薄球带，1 = 全球面）
func set_slice_ratio(r: float) -> float:
	return set_slice_half(slice_ratio_to_half(r))

## 越接近全球面，球面叠加层数越多，压一档亮度，免得几十层加色叠成一片白
func _slice_gain() -> float:
	var k := clampf((slice_ratio() - SLICE_GAIN_FROM) / (1.0 - SLICE_GAIN_FROM), 0.0, 1.0)
	return lerpf(1.0, GLOBAL_INTENSITY, smoothstep(0.0, 1.0, k))

## HUD 文案：全球面 / 球带 ±24m
func slice_label() -> String:
	if slice_is_global():
		return "全球面"
	if slice_half < 10.0:
		return "薄带 ±%.0fm" % slice_half
	return "球带 ±%.0fm" % slice_half

## 波环基色：按主题把钟色向主题色调靠一点（深空雷达 mix=0 完全保留钟色）
func _ring_color(col: Color) -> Color:
	var mix := clampf(float(palette.get("ring_mix", 0.0)), 0.0, 1.0)
	if mix <= 0.0:
		return col
	var tint: Color = palette.get("ring_tint", col)
	return col.lerp(tint, mix)

func _warn_color() -> Color:
	return palette.get("warn", Color(1.0, 0.42, 0.12))

func _refresh_shells() -> void:
	var lam := period * LevelData.V_WAVE
	var half := slice_half
	var mode_gain := _slice_gain()
	for i in range(clocks.size()):
		var pool: Array = _shell_pool[i]
		var rs: PackedFloat32Array = _radius[i]
		var col: Color = clocks[i]["color"]
		for k in range(pool.size()):
			var mi: MeshInstance3D = pool[k]
			if k >= rs.size():
				mi.visible = false
				continue
			var r: float = rs[k]
			if r < 0.6 or r > LevelData.SHELL_VISIBLE_R:
				mi.visible = false
				continue
			mi.visible = true
			mi.scale = Vector3(r, r, r)
			var sm: ShaderMaterial = mi.material_override
			var fade_in := clampf(r / (LevelData.SHELL_FADE_R), 0.0, 1.0)
			var fade_out := 1.0 - clampf((r - LevelData.SHELL_VISIBLE_R * 0.62) / (LevelData.SHELL_VISIBLE_R * 0.38), 0.0, 1.0)
			var age := 1.0 - clampf(float(k) / float(MAX_SHELLS), 0.0, 1.0)
			sm.set_shader_parameter("slice_y", to_global(focus).y + 1.0)
			sm.set_shader_parameter("slice_half", half)
			sm.set_shader_parameter("wave_color", _ring_color(col))
			sm.set_shader_parameter("intensity", fade_in * fade_out * (0.30 + 0.35 * age) * mode_gain)

func _refresh_rings() -> void:
	_ring_im.clear_surfaces()
	var warn_r := LevelData.NEAR_WARN_R
	# 预警环呼吸：让"刚触地的小圈"在满屏同心环里一眼可辨
	var pulse := 0.72 + 0.28 * sin(t * 7.0)
	for i in range(clocks.size()):
		var cp: Vector3 = clocks[i]["pos"]
		var col: Color = _ring_color(clocks[i]["color"])
		var rs: PackedFloat32Array = _radius[i]
		# 1) 玩家所在高度的切面环
		var dy := focus.y - cp.y
		for k in range(rs.size()):
			var r: float = rs[k]
			if r < 1.0 or r > LevelData.SHELL_VISIBLE_R:
				continue
			if r <= absf(dy) + 0.05:
				continue
			var rr := sqrt(r * r - dy * dy)
			if slice_is_global() and rr > warn_r:
				# 全球面：整颗球面已可见，同高度的远场同心环只是重复叠线，这里只保留近场预警圈
				continue
			var dist := focus.distance_to(cp)
			var gap := absf(dist - r)
			var heat := clampf(1.0 - gap / 10.0, 0.0, 1.0)
			var hc := col.lerp(Color(1.0, 0.30, 0.22), heat * 0.85)
			var age := 1.0 - clampf(float(k) / 5.0, 0.0, 1.0)
			hc.a = (0.30 + 0.22 * age) + 0.48 * heat
			if rr <= warn_r:
				# 近场小球壳预警：水平表观波速 = V·R/r，r 越小越离谱（r→0 时趋于无穷），
				# 这种"小圈"会在一瞬间扫过脚下，必须染成橙红并加重呼吸。
				hc = _warn_color().lerp(Color(1.0, 0.86, 0.55), heat * 0.45)
				hc.a = clampf(0.50 + 0.34 * pulse + 0.30 * heat, 0.0, 1.0)
			_draw_ring(Vector3(cp.x, focus.y, cp.z), rr, hc, heat)
		# 2) 潜行层地面上的"刚触地"预警圈：无论玩家飞多高都提示该处壳已贴地扫过
		var dyg := LevelData.PLANE_Y - cp.y
		for k in range(rs.size()):
			var r2: float = rs[k]
			if r2 < 0.6 or r2 > LevelData.SHELL_VISIBLE_R:
				continue
			if r2 <= absf(dyg) + 0.05:
				continue
			var rrg := sqrt(r2 * r2 - dyg * dyg)
			if rrg > warn_r:
				continue
			var wc := _warn_color()
			wc.a = 0.26 + 0.40 * pulse
			_draw_ring(Vector3(cp.x, LevelData.PLANE_Y + 0.1, cp.z), rrg, wc, 0.9)
	_update_beacons()

func _update_beacons() -> void:
	for i in range(clocks.size()):
		var b: Node3D = clocks[i].get("beacon")
		if b == null or not is_instance_valid(b):
			continue
		var cp: Vector3 = clocks[i]["pos"]
		var col: Color = clocks[i]["color"]
		var dh := cp.y - focus.y
		b.position = Vector3(cp.x, focus.y + 0.25, cp.z)
		var lab: Label3D = clocks[i].get("beacon_label")
		if lab == null or not is_instance_valid(lab):
			continue
		if absf(dh) < 4.0:
			lab.text = str(clocks[i]["id"])
			lab.modulate = Color(col.r, col.g, col.b, 0.8)
		else:
			var arrow := "↑" if dh > 0.0 else "↓"
			lab.text = "%s %s%d" % [clocks[i]["id"], arrow, int(round(absf(dh)))]
			lab.modulate = Color(col.r, col.g, col.b, 1.0)

func _draw_ring(center: Vector3, radius: float, col: Color, heat: float) -> void:
	if radius <= 0.3:
		return
	var seg := 120
	var w := clampf(radius * 0.005, 0.22, 1.3) * (1.0 + heat * 1.8)
	_ring_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _ring_mat)
	for k in range(seg + 1):
		var a := TAU * float(k) / float(seg)
		var dirv := Vector3(cos(a), 0.0, sin(a))
		_ring_im.surface_set_color(Color(col.r, col.g, col.b, col.a * 0.45))
		_ring_im.surface_add_vertex(center + dirv * (radius - w))
		_ring_im.surface_set_color(col)
		_ring_im.surface_add_vertex(center + dirv * (radius + w))
	_ring_im.surface_end()

func clock_label(i: int) -> String:
	if i < 0 or i >= clocks.size():
		return "?"
	return "%s钟" % str(clocks[i]["id"])

func clock_color(i: int) -> Color:
	if i < 0 or i >= clocks.size():
		return Color.WHITE
	return clocks[i]["color"]

func clock_stratum(i: int) -> String:
	if i < 0 or i >= clocks.size():
		return ""
	return str(clocks[i]["stratum"])
