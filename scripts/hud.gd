extends Control
class_name Hud

## 双人跳波 HUD：左上关卡与波场参数，左下两名跳波者状态条，
## 右侧五钟岩层清单，中央状态覆盖层。全部手绘，避免大量 Control 节点。

var game: Node = null
var font: Font = null
var _t := 0.0
## 波场「可见厚度」滑块的轨道矩形：每帧在 _draw_footer 里刷新一次，
## 鼠标命中判定（是否让路给滑块、而不触发传送）与拖动取值都复用这一份几何
var _slice_track := Rect2()

const PAD := 18.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if font == null:
		font = ThemeDB.fallback_font

func _process(dt: float) -> void:
	_t += dt
	queue_redraw()

func _panel(rect: Rect2, alpha: float = 0.62) -> void:
	draw_rect(rect, Color(0.03, 0.05, 0.08, alpha), true)
	draw_rect(rect, Color(0.30, 0.52, 0.68, 0.35), false, 1.0)

func _text(pos: Vector2, s: String, size: int, col: Color) -> void:
	if font == null:
		return
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _text_r(right_x: float, y: float, s: String, size: int, col: Color) -> void:
	if font == null:
		return
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, Vector2(right_x - w, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw() -> void:
	if game == null:
		return
	var st: Dictionary = game.hud_state()
	var vp := get_viewport_rect().size
	_draw_header(st, vp)
	_draw_team(st, vp)
	_draw_players(st, vp)
	_draw_clocks(st, vp)
	_draw_footer(st, vp)
	_draw_overlay(st, vp)

func _draw_header(st: Dictionary, vp: Vector2) -> void:
	var rect := Rect2(Vector2(PAD, PAD), Vector2(560, 96))
	_panel(rect)
	_text(Vector2(PAD + 14, PAD + 30), str(st["level_name"]), 22, Color(0.86, 0.95, 1.0))
	_text(Vector2(PAD + 14, PAD + 56), str(st["subtitle"]), 13, Color(0.62, 0.78, 0.90))
	var wl := "周期 %.0fs · 波长 %.0fm · 波速 %.0fm/s" % [float(st["period"]), float(st["wavelength"]), LevelData.V_WAVE]
	_text(Vector2(PAD + 14, PAD + 80), wl, 13, Color(0.52, 0.88, 0.72))

	var rr := Rect2(Vector2(vp.x - PAD - 300, PAD), Vector2(300, 96))
	_panel(rr)
	var grade := str(st["grade"])
	var gc := Color(0.55, 1.0, 0.7)
	if grade == "A":
		gc = Color(0.95, 0.88, 0.45)
	elif grade == "B":
		gc = Color(0.95, 0.72, 0.42)
	elif grade == "C":
		gc = Color(0.95, 0.50, 0.42)
	_text_r(vp.x - PAD - 14, PAD + 44, grade, 34, gc)
	_text_r(vp.x - PAD - 74, PAD + 44, "评级", 13, Color(0.62, 0.78, 0.90))
	_text_r(vp.x - PAD - 14, PAD + 72, "%d 跳 · %.1fs" % [int(st["jumps"]), float(st["seconds"])], 15, Color(0.80, 0.92, 1.0))
	var flags := []
	if bool(st["slowmo"]):
		flags.append("慢放 0.5x")
	if bool(st["clairvoyance"]):
		flags.append("天眼")
	if str(st["mode"]) == "solo":
		flags.append("单人")
	flags.append("主题 " + str(st.get("theme", "深空雷达")))
	flags.append("音效 " + ("开" if bool(st.get("sfx", true)) else "关"))
	var ftxt := " · ".join(flags) if flags.size() > 0 else "标准流速"
	_text_r(vp.x - PAD - 14, PAD + 90, ftxt, 12, Color(0.62, 0.82, 0.95))

	var netl := str(st.get("net", ""))
	if netl != "":
		var nrect := Rect2(Vector2(PAD, PAD + 102), Vector2(360, 30))
		_panel(nrect, 0.58)
		draw_circle(Vector2(PAD + 16, PAD + 117), 4.0, Color(0.35, 1.0, 0.66))
		_text(Vector2(PAD + 28, PAD + 122), netl, 13, Color(0.66, 0.94, 0.86))

## 共用控制点面板：填充物类型 / 是否同质 / 空洞未填数 / 补填与换带提示
func _draw_team(st: Dictionary, vp: Vector2) -> void:
	var y0 := PAD + 104.0
	if str(st.get("net", "")) != "":
		y0 = PAD + 140.0
	var rect := Rect2(Vector2(PAD, y0), Vector2(360, 118))
	_panel(rect, 0.62)
	_text(Vector2(rect.position.x + 12, rect.position.y + 24), "共用控制点 · 吞噬造洞 / 同质回填", 13, Color(0.66, 0.82, 0.94))

	var fcol: Color = st.get("fill_color", Color.WHITE)
	var same := not bool(st.get("need_switch", false))
	draw_rect(Rect2(Vector2(rect.position.x + 14, rect.position.y + 34), Vector2(12, 12)), fcol, true)
	draw_rect(Rect2(Vector2(rect.position.x + 14, rect.position.y + 34), Vector2(12, 12)), Color(1.0, 1.0, 1.0, 0.55), false, 1.0)
	_text(Vector2(rect.position.x + 34, rect.position.y + 45), "填充物 %s" % str(st.get("fill_name", "")), 13, Color(0.86, 0.95, 1.0))
	var qtxt := "同质 OK" if same else "异质 · 填不实"
	var qcol := Color(0.45, 0.96, 0.72) if same else Color(1.0, 0.40, 0.34)
	_text_r(rect.position.x + 348.0, rect.position.y + 45, qtxt, 13, qcol)

	var hollow := int(st.get("hollow", 0))
	var htxt := "空洞未填 x%d" % hollow if hollow > 0 else "空洞全部填实"
	var hcol := Color(1.0, 0.42, 0.34) if hollow > 0 else Color(0.52, 0.92, 0.72)
	_text(Vector2(rect.position.x + 14, rect.position.y + 66), htxt, 13, hcol)
	_text_r(rect.position.x + 348.0, rect.position.y + 66, "脚下岩带 %s" % str(st.get("band_name", "")), 11, Color(0.58, 0.74, 0.86))

	var pcost := int(st.get("patch_cost", 10.0))
	var plimit := int(st.get("patch_limit", 1))
	var ptxt := "F 补填（耗 %dm 体力 · 每洞限 %d 次）" % [pcost, plimit]
	var pcol := Color(0.62, 0.82, 0.96)
	if hollow > 0:
		if bool(st.get("patch_ready", false)):
			ptxt = "按 F 让小黑折返回填（耗 %dm 体力 · 每洞限 %d 次）" % [pcost, plimit]
			pcol = Color(1.0, 0.82, 0.42)
		else:
			ptxt = "空洞未填 · 等回填冷却 / 回体力后才能补"
			pcol = Color(0.95, 0.52, 0.42)
	_text(Vector2(rect.position.x + 14, rect.position.y + 88), ptxt, 12, pcol)

	if bool(st.get("need_switch", false)):
		_text(Vector2(rect.position.x + 14, rect.position.y + 107), "过线了，换蓝色带子（按 B）", 12, Color(1.0, 0.45, 0.38))
	elif bool(st.get("switch_flash", false)):
		_text(Vector2(rect.position.x + 14, rect.position.y + 107), "已换 %s（按 B 可换回）" % str(st.get("fill_name", "")), 12, Color(0.55, 0.90, 1.0))
	else:
		_text(Vector2(rect.position.x + 14, rect.position.y + 107), "安全净余量 %.0fm = 波速 %.0f x 回填 %.1fs + 腔半径 %.1fm" % [float(st.get("safe_margin", 11.0)), LevelData.V_WAVE, float(st.get("fill_tau", 1.0)), float(st.get("cavity_r", 1.0))], 11, Color(0.58, 0.74, 0.86))

## 玩家卡片高度：有体力条的角色需要多一条 24px 的行
func _players_card_h(st: Dictionary) -> float:
	for p in st["players"]:
		if bool(p.get("has_stamina", false)):
			return 140.0
	return 104.0

func _draw_players(st: Dictionary, vp: Vector2) -> void:
	var players: Array = st["players"]
	var card_w := 300.0
	var card_h := _players_card_h(st)
	var x := PAD
	var y := vp.y - PAD - card_h
	for i in range(players.size()):
		var p: Dictionary = players[i]
		var rect := Rect2(Vector2(x, y), Vector2(card_w, card_h))
		_panel(rect, 0.66)
		var col: Color = p["color"]
		draw_rect(Rect2(Vector2(x, y), Vector2(4, card_h)), col, true)

		var title := "P%d  %s" % [i + 1, str(p["name"])]
		_text(Vector2(x + 14, y + 26), title, 19, col.lerp(Color.WHITE, 0.35))
		var tag := "%s · 射程 %.0fm" % [str(p["tag"]), float(p["range"])]
		if not bool(p.get("teleport", true)):
			tag = "%s · 无位移（并入共用控制点）" % str(p["tag"])
		_text(Vector2(x + 14, y + 46), tag, 12, Color(0.64, 0.80, 0.92))

		if not bool(p["alive"]):
			_text(Vector2(x + 14, y + 72), "已暴露 · 退出本局", 14, Color(0.95, 0.45, 0.40))
			continue

		# 回填进度条
		var bar := Rect2(Vector2(x + 14, y + 56), Vector2(card_w - 28, 8))
		draw_rect(bar, Color(0.10, 0.16, 0.22, 1.0), true)
		var bf := float(p["backfill"])
		var total := maxf(float(p["backfill_total"]), 0.001)
		var k := clampf(1.0 - bf / total, 0.0, 1.0)
		var bcol := Color(1.0, 0.55, 0.22) if bf > 0.0 else Color(0.30, 0.85, 0.62)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), bcol, true)

		var gap := float(p["gap"])
		var gcol := Color(0.55, 1.0, 0.72)
		if gap < 6.0:
			gcol = Color(1.0, 0.35, 0.30)
		elif gap < 16.0:
			gcol = Color(1.0, 0.80, 0.35)
		_text(Vector2(x + 14, y + 84), "余量 %.1fm" % gap, 13, gcol)
		_text(Vector2(x + 118, y + 84), "下一击 %.1fs %s" % [float(p["next_delta"]), str(p["next_clock"])], 13, Color(0.70, 0.86, 0.98))
		var anchor := "锚点 ✓" if bool(p["anchor"]) else ""
		if bool(p["pending"]):
			anchor = "延迟 %.1fs" % float(p["pending_left"])
		_text(Vector2(x + 232, y + 84), anchor, 12, Color(1.0, 0.85, 0.45))

		_text(Vector2(x + 14, y + 100), "距冬冬 %.0fm · %d 跳" % [float(p["dist_goal"]), int(p["jumps"])], 12, Color(0.60, 0.76, 0.88))

		# 体力条：仅受体力约束的角色（小黑）绘制，无限端保持原样
		if bool(p.get("has_stamina", false)):
			_draw_stamina(p, x, y, card_w)
		x += card_w + 12.0

## 小黑体力条（距离预算制）：底色 + 当前预算 + 准星消耗刻度 + "体力 N/58 m · 本次最多 Nm"
func _draw_stamina(p: Dictionary, x: float, y: float, card_w: float) -> void:
	var smax := maxf(float(p["stamina_max"]), 0.001)
	var budget := clampf(float(p["stamina"]), 0.0, smax)
	var aim := maxf(float(p.get("aim_dist", 0.0)), 0.0)
	var k := budget / smax
	var denied := float(p["stamina_denied"]) > 0.0
	var min_jump := float(p.get("stamina_min_jump", 1.0))
	var ready := budget >= min_jump - 0.0001
	var over := aim > budget + 0.0001     # 准星这一跳的米数超出剩余预算 → 点下去会被拒

	var bar := Rect2(Vector2(x + 14.0, y + 110.0), Vector2(card_w - 28.0, 9.0))
	draw_rect(bar, Color(0.10, 0.16, 0.22, 1.0), true)
	var scol := Color(0.36, 0.95, 0.76)
	if denied or not ready:
		scol = Color(1.0, 0.40, 0.34)
	elif over:
		scol = Color(1.0, 0.78, 0.34)
	elif k < 0.25:
		scol = Color(1.0, 0.66, 0.34)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), scol, true)

	# 红色刻度 = 当前准星这一跳要扣掉的米数；刻度越过预算右端即"跳不动"
	var tx := bar.position.x + bar.size.x * clampf(aim / smax, 0.0, 1.0)
	var tcol := Color(1.0, 0.34, 0.28, 0.95) if over else Color(0.66, 0.88, 1.0, 0.85)
	draw_line(Vector2(tx, bar.position.y - 2.0), Vector2(tx, bar.position.y + bar.size.y + 2.0), tcol, 1.0)

	var label := "体力 %d/%d m · 本次最多 %dm" % [int(round(budget)), int(round(smax)), int(floor(budget))]
	var lcol := Color(0.72, 0.90, 0.98)
	if denied or not ready:
		label = "体力 %d/%d m · 回体中，不足 %dm" % [int(round(budget)), int(round(smax)), int(ceil(min_jump))]
		lcol = Color(1.0, 0.50, 0.42)
	elif over:
		lcol = Color(1.0, 0.64, 0.42)
	_text(Vector2(x + 14.0, y + 133.0), label, 12, lcol)
	_text_r(x + card_w - 14.0, y + 133.0, "%.1fs 回满" % LevelData.STAMINA_REGEN_FULL, 11, Color(0.52, 0.70, 0.86))

	if denied:
		_text_r(x + card_w - 14.0, y + 26.0, "体力不足 · 最多可跳 %dm" % int(floor(budget)), 12, Color(1.0, 0.45, 0.40))

func _draw_clocks(st: Dictionary, vp: Vector2) -> void:
	var clocks: Array = st["clock_points"]
	var w := 250.0
	var h := 32.0 * clocks.size() + 40.0
	var rect := Rect2(Vector2(vp.x - PAD - w, vp.y - PAD - h), Vector2(w, h))
	_panel(rect, 0.60)
	_text(Vector2(rect.position.x + 12, rect.position.y + 24), "五钟 · 起手相位 · 岩层", 13, Color(0.66, 0.82, 0.94))
	var y := rect.position.y + 48.0
	for c in clocks:
		var col: Color = c["color"]
		draw_circle(Vector2(rect.position.x + 18, y - 5), 5.0, col)
		_text(Vector2(rect.position.x + 32, y), "%s · %s" % [str(c["id"]), str(c["name"])], 13, col.lerp(Color.WHITE, 0.3))
		_text_r(rect.position.x + w - 10, y, str(c["stratum"]), 11, Color(0.58, 0.74, 0.86))
		y += 32.0

## ---------------------------------------------------------------- 波场可见厚度滑块

func slice_slider_rect() -> Rect2:
	return _slice_track

## 命中判定向外放宽 8px：点偏一点也能抓住滑块，且优先于"左键传送"
func slice_slider_hit(p: Vector2) -> bool:
	if _slice_track.size.x <= 0.0:
		return false
	return _slice_track.grow(8.0).has_point(p)

## 鼠标横坐标 → 滑块比例（0 = 最薄球带 / 1 = 全球面），超出轨道按端点夹住
func slice_slider_ratio(p: Vector2) -> float:
	if _slice_track.size.x <= 0.0:
		return 0.0
	return clampf((p.x - _slice_track.position.x) / _slice_track.size.x, 0.0, 1.0)

## 对数刻度：把米数换算成轨道上的位置，用于画 24m / 100m / 500m 参考刻度
func _slice_tick_x(v: float) -> float:
	var k := log(clampf(v, 6.0, 4000.0) / 6.0) / log(4000.0 / 6.0)
	return _slice_track.position.x + _slice_track.size.x * k

func _draw_footer(st: Dictionary, vp: Vector2) -> void:
	var rect := Rect2(Vector2(PAD, vp.y - PAD - _players_card_h(st) - 108.0), Vector2(vp.x - PAD * 2 - 300, 100))
	_panel(rect, 0.45)

	# ---- 第一行：可见厚度连续滑块（6m 薄带 ⇄ 4000m 全球面）
	var dragging := bool(st.get("wave_slice_dragging", false))
	var ratio := clampf(float(st.get("wave_slice_ratio", 0.0)), 0.0, 1.0)
	var half := float(st.get("wave_slice", 24.0))
	var is_global := str(st.get("wave_render", "slice")) == "global"
	var flash := bool(st.get("render_flash", false))
	var mc := Color(0.55, 0.95, 0.86) if is_global else Color(0.62, 0.80, 0.92)
	if flash:
		mc = Color(1.0, 0.86, 0.42)

	var ty := rect.position.y + 19.0
	_text(Vector2(rect.position.x + 10, ty), "波场可见厚度", 12, mc)
	_text_r(rect.position.x + 104.0, ty, "薄带", 10, Color(0.50, 0.68, 0.82))

	var track_x := rect.position.x + 112.0
	var track_w := maxf(rect.size.x - 112.0 - 190.0, 60.0)
	_slice_track = Rect2(Vector2(track_x, ty - 7.0), Vector2(track_w, 14.0))
	var bar := Rect2(Vector2(track_x, ty - 2.0), Vector2(track_w, 5.0))
	draw_rect(bar, Color(0.09, 0.15, 0.21, 0.95), true)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), Color(0.32, 0.82, 0.74, 0.85), true)
	draw_rect(bar, Color(0.30, 0.52, 0.68, 0.35), false, 1.0)
	# 参考刻度：24m（默认球带）/ 100m / 500m，方便玩家找回手感
	for v in [24.0, 100.0, 500.0]:
		var tx := _slice_tick_x(v)
		draw_line(Vector2(tx, bar.position.y - 2.0), Vector2(tx, bar.position.y + bar.size.y + 2.0), Color(0.45, 0.68, 0.82, 0.35), 1.0)
	# 旋钮
	var kx := track_x + track_w * ratio
	draw_circle(Vector2(kx, ty + 0.5), 6.0, Color(0.86, 0.97, 1.0) if dragging else Color(0.70, 0.88, 0.98))
	draw_circle(Vector2(kx, ty + 0.5), 6.0, mc, false, 1.5)
	_text(Vector2(track_x + track_w + 8.0, ty), "全球面", 10, Color(0.50, 0.68, 0.82))

	var vtxt := "全球面（不裁剪）" if is_global else str(st.get("wave_render_label", "球带"))
	_text_r(rect.position.x + rect.size.x - 10.0, ty, vtxt, 12, mc)

	var l1 := "共用控制点：WASD 移动 / 空格·Ctrl 升降 / 左键 = 小黑传送（照实际距离扣体力，射程 58m 上限）　无限无位移，随小黑挪动"
	var l2 := "B 换填充物（红带→蓝带）　F 小黑折返补填　Tab 天眼　Shift 慢放　T 主题　V 波场两端快切　G 音效　M 单双人　R 重开　N 换关　· 造洞 2m 球腔 / 1s 同质回填"
	var l3 := "可见厚度直接拖上面滑块连续调节（6m 薄带 ⇄ 4000m 全球面，拖滑块不会触发传送）：%s" % (
		"整颗球面完整可见；判定仍是三维球面距离 |d−r|"
		if is_global else "只显示玩家高度 ±%dm 的球带，越薄越像俯视同心波环" % int(round(half))
	)
	_text(Vector2(rect.position.x + 10, rect.position.y + 42), l1, 12, Color(0.56, 0.74, 0.88))
	_text(Vector2(rect.position.x + 10, rect.position.y + 60), l2, 12, Color(0.58, 0.86, 0.90))
	_text(Vector2(rect.position.x + 10, rect.position.y + 80), l3, 12, mc)

func _draw_overlay(st: Dictionary, vp: Vector2) -> void:
	var ov := str(st["overlay"])
	if ov == "":
		return
	var center_y := vp.y * 0.34
	if ov == "title":
		var box := Rect2(Vector2(vp.x * 0.5 - 340, center_y - 96), Vector2(680, 192))
		_panel(box, 0.78)
		_text(Vector2(box.position.x + 24, box.position.y + 46), "和师父一起跳！ · 共用控制点潜入地底", 26, Color(0.88, 0.96, 1.0))
		_text(Vector2(box.position.x + 24, box.position.y + 78), "两人共用一个控制点：无限先吞噬前方岩石，造出 2m 球形空腔供两人落脚；", 14, Color(0.66, 0.82, 0.94))
		_text(Vector2(box.position.x + 24, box.position.y + 100), "小黑负责唯一的空间传送。离开前丢下填充物，1 秒内必须填满旧空洞；", 14, Color(0.66, 0.82, 0.94))
		_text(Vector2(box.position.x + 24, box.position.y + 122), "前段文白岩红带，过线后按 B 换蓝色带子；忘了换就按 F 让小黑折返补填。", 14, Color(0.66, 0.82, 0.94))
		_text(Vector2(box.position.x + 24, box.position.y + 150), "T 切换主题 · V 波场厚度两端快切 · 底部滑块可连续调节可见厚度 · G 开关音效", 13, Color(0.62, 0.86, 0.94))
		_text(Vector2(box.position.x + 24, box.position.y + 176), "按 Enter 开始", 16, Color(0.45, 0.95, 0.72))
	elif ov == "win":
		var show_rec := bool(st.get("show_first_record", false))
		var rec := str(st.get("first_record", ""))
		var box2 := Rect2(Vector2(vp.x * 0.5 - 300, center_y - 70), Vector2(600, 190 if show_rec else 140))
		_panel(box2, 0.80)
		_text(Vector2(box2.position.x + 24, box2.position.y + 44), "撤离完成 · %s" % str(st["grade"]), 26, Color(0.60, 1.0, 0.74))
		_text(Vector2(box2.position.x + 24, box2.position.y + 76), str(st["win_info"]), 15, Color(0.78, 0.94, 1.0))
		if show_rec:
			draw_line(Vector2(box2.position.x + 24, box2.position.y + 94), Vector2(box2.position.x + 576, box2.position.y + 94), Color(0.30, 0.56, 0.72, 0.6), 1.0)
			_text(Vector2(box2.position.x + 24, box2.position.y + 118), "第一关记录 · " + rec, 15, Color(0.55, 0.92, 1.0))
			_text(Vector2(box2.position.x + 24, box2.position.y + 162), "Enter 重来 · N 重玩第一关", 14, Color(0.60, 0.82, 0.96))
		else:
			_text(Vector2(box2.position.x + 24, box2.position.y + 112), "Enter 重来 · N 下一关", 14, Color(0.60, 0.82, 0.96))
	elif ov == "lose":
		var box3 := Rect2(Vector2(vp.x * 0.5 - 300, center_y - 70), Vector2(600, 140))
		_panel(box3, 0.80)
		_text(Vector2(box3.position.x + 24, box3.position.y + 44), "暴露", 26, Color(1.0, 0.48, 0.42))
		_text(Vector2(box3.position.x + 24, box3.position.y + 76), str(st["lose_reason"]), 15, Color(0.95, 0.82, 0.82))
		_text(Vector2(box3.position.x + 24, box3.position.y + 112), "Enter 重来 · Tab 开天眼看全部壳和旧洞", 14, Color(0.60, 0.82, 0.96))
