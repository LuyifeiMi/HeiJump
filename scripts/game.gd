extends Node3D

## 《和师父一起跳！》双人跳波 —— 主控
##
## 五座核钟每周期发一族同心球壳，撞壳即暴露；两人共用一个控制点（team_pos）：
## 无限负责吞噬造洞（2m 球形空腔）+ 1s 同质回填，小黑负责唯一的传送位移（射程 58m）。
## 填充物与脚下岩带不同质时空洞填不实，必须按 F 让小黑折返补填；补不上的空洞永久暴露。
## 岩层：前段文白岩红带（红填充物）→ 过 E 钟红/蓝岩界后为蓝带金刚岩（按 B 换蓝色带子）。

const WF := preload("res://scripts/wave_field.gd")
const AC := preload("res://scripts/actor.gd")
const CR := preload("res://scripts/camera_rig.gd")
const HD := preload("res://scripts/hud.gd")
const NL := preload("res://scripts/net.gd")
const SFX := preload("res://scripts/sfx.gd")

var levels: Array = []
var level_index := 0
var level: Dictionary = {}

var wave: WF
var rig: CR
var hud: HD

var actors: Array = []          # Array[Actor]
var defs: Dictionary = {}       # actor id -> def

var mode := "duo"               # duo / solo
var solo_id := "xiaohei"
var state := "title"            # title / play / rescue / win / lose
var rescue_grace := 0.0         # 救出瞬间的撤离窗口（秒），窗口内球波失谐不判败露
var elapsed := 0.0
var lose_reason := ""
var win_info := ""
var records: Dictionary = {}    # 关卡 idx -> {jumps, seconds, grade}，跨关与重开都保留
var world_time := 0.0

var sfx = null                  # 程序化合成音效（跳 / 暴露 / 通关），不加载任何音频文件
var sfx_on := true
var theme_index := 0            # 0 深空雷达 / 1 工程蓝图
var _theme: Dictionary = {}
var _env: Environment = null
var _sun: DirectionalLight3D = null
var _ground_mat: ShaderMaterial = null

var net: NL = null              # 联机层（LAB V2）
var net_on := false
var net_code := ""
var net_host := ""
var net_peer_target: Dictionary = {}   # pid -> Vector3
var net_peer_alive: Dictionary = {}
var net_role := ""
var net_pose_acc := 0.0

var clairvoyance := false       # 天眼：显示旧洞倒计时与全部钟的下一击倒计时
var slowmo := false

## 波场可见厚度（纯视觉，连续可调）：slice_half 6m 薄球带 ~ 4000m 全球面
## 来源优先级：--slice= 启动参数 > user:// 配置存档 > 默认 24m；改动即时写盘，换关/重开保持
## 判定链（gap_at / window_gap / next_impact）与厚度完全无关，只影响画面
const SETTINGS_PATH := "user://wave_slice.cfg"
const SLICE_TOGGLE_SPLIT := 120.0   # V 键快切分界（米）：低于它直接跳到全球面，高于它跳回最薄带
var wave_slice := 24.0
var render_hint_t := 0.0        # 「可见厚度已改」提示驻留时间
var _slice_drag := false        # 鼠标正在拖 HUD 滑块：拖动期间左键不触发传送

var fill_mat := LevelData.FILL_RED   # 当前填充物：red 文白岩红带 / blue 蓝带金刚岩
var switch_hint_t := 0.0             # 「已换蓝色带子」提示驻留时间
var patch_hint_t := 0.0              # 「按 F 补填」提示驻留时间
var expose_count := 0                # 空洞暴露次数（未回填被扫中 / 补填失败）
var _forget_armed := false           # 自检用：--forget 让 bot 故意忘换一次填充物
var _forget_used := false
var _forget_jump := -1                 # 漏换时刻的跳数：必须再跳一次才允许补换，才能造出异质空洞

var _overlay_im: ImmediateMesh
var _overlay_mi: MeshInstance3D
var _overlay_mat: StandardMaterial3D
var _aims: Array = []           # 每个 actor 的落点预览
var _autoshot := false
var _bot := false
var _bot_chain := false
var _goal_node: Node3D
var _exit_node: Node3D
var _focus: Node3D

func _ready() -> void:
	get_window().title = "和师父一起跳！· 跳波双人原型"
	levels = LevelData.levels()
	defs = LevelData.actor_defs()
	_build_environment()
	_build_actors()
	_build_sfx()
	_build_ui()
	_apply_theme(theme_index, false)
	_load_settings()          # 先读玩家上次的滑块位置，再进关（否则 load_level 会用默认值压一遍）
	load_level(0)
	_setup_net()
	_maybe_autoshot()

# ---------------------------------------------------------------- 主题 / 音效

## 两套主题：深空雷达（冷绿雷达）与工程蓝图（青蓝线稿）。只改视觉基调，不影响任何判定。
static func theme_defs() -> Array:
	return [
		{
			"id": "deepspace",
			"label": "深空雷达",
			"bg": Color(0.010, 0.016, 0.026),
			"ambient": Color(0.32, 0.44, 0.56),
			"fog": Color(0.045, 0.080, 0.110),
			"sun": Color(0.70, 0.85, 1.00),
			"ground_base": Color(0.020, 0.038, 0.048, 1.0),
			"ground_line": Color(0.115, 0.290, 0.255, 1.0),
			"ground_major": Color(0.230, 0.560, 0.470, 1.0),
			"ring_tint": Color(0.45, 0.95, 0.85),
			"ring_mix": 0.0,
			"warn": Color(1.00, 0.42, 0.12),
		},
		{
			"id": "blueprint",
			"label": "工程蓝图",
			"bg": Color(0.028, 0.080, 0.135),
			"ambient": Color(0.52, 0.70, 0.88),
			"fog": Color(0.070, 0.165, 0.245),
			"sun": Color(0.86, 0.95, 1.00),
			"ground_base": Color(0.042, 0.125, 0.195, 1.0),
			"ground_line": Color(0.430, 0.720, 0.950, 1.0),
			"ground_major": Color(0.760, 0.930, 1.000, 1.0),
			"ring_tint": Color(0.72, 0.92, 1.00),
			"ring_mix": 0.58,
			"warn": Color(1.00, 0.36, 0.16),
		},
	]

func theme_label() -> String:
	return str(_theme.get("label", "深空雷达"))

func _apply_theme(idx: int, announce: bool = true) -> void:
	var defs_t: Array = theme_defs()
	theme_index = posmod(idx, defs_t.size())
	_theme = defs_t[theme_index]
	if _env != null:
		_env.background_color = _theme["bg"]
		_env.ambient_light_color = _theme["ambient"]
		_env.fog_light_color = _theme["fog"]
	if _sun != null:
		_sun.light_color = _theme["sun"]
	if _ground_mat != null:
		_ground_mat.set_shader_parameter("base_color", _theme["ground_base"])
		_ground_mat.set_shader_parameter("line_color", _theme["ground_line"])
		_ground_mat.set_shader_parameter("major_color", _theme["ground_major"])
	if wave != null:
		wave.set_palette({
			"id": str(_theme["id"]),
			"ring_tint": _theme["ring_tint"],
			"ring_mix": float(_theme["ring_mix"]),
			"warn": _theme["warn"],
		})
	if announce:
		print("DBG theme=", _theme["label"])

func toggle_theme() -> void:
	_apply_theme(theme_index + 1, true)
	_play_sfx("jump")

## 把当前可见厚度压到波场上（换关/重开后调用，因为 wave.setup() 会重建壳池）
func _apply_wave_render() -> void:
	if wave != null:
		wave_slice = wave.set_slice_half(wave_slice)

## 设置可见厚度（米，连续值）。save=true 时立刻写盘（拖滑块时只在松手时写一次）
func set_wave_slice(v: float, save := false) -> float:
	wave_slice = clampf(v, WF.SLICE_HALF_MIN, WF.SLICE_HALF_MAX)
	if wave != null:
		wave_slice = wave.set_slice_half(wave_slice)
	if save:
		_save_settings()
	return wave_slice

## 按滑块比例设置（0 = 最薄 6m 球带，1 = 4000m 全球面）
func set_wave_slice_ratio(r: float, save := false) -> float:
	return set_wave_slice(WF.slice_ratio_to_half(r), save)

func wave_slice_ratio() -> float:
	return WF.slice_half_to_ratio(wave_slice)

func wave_slice_is_global() -> bool:
	return wave_slice_ratio() >= WF.SLICE_GLOBAL_AT

## V 键两端快切：薄带 ⇄ 全球面（只改画面，判定与数值一行不动）
func toggle_wave_render() -> float:
	if wave_slice_is_global() or wave_slice >= SLICE_TOGGLE_SPLIT:
		set_wave_slice(WF.SLICE_HALF_MIN, true)
	else:
		set_wave_slice(WF.SLICE_HALF_MAX, true)
	render_hint_t = 2.5
	print("DBG wave_slice=%.0f" % wave_slice)
	_play_sfx("jump")
	return wave_slice

func wave_render_label() -> String:
	if wave != null:
		return wave.slice_label()
	return "全球面" if wave_slice_is_global() else "球带 ±%.0fm" % wave_slice

## 可见厚度持久化：user:// 下的小配置文件，跨关 / 重开 / 重启动都保持玩家手感
func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("wave", "slice_half", wave_slice)
	var err := cfg.save(SETTINGS_PATH)
	if err != OK:
		print("DBG settings_save_err=", err)

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	var v := float(cfg.get_value("wave", "slice_half", wave_slice))
	wave_slice = clampf(v, WF.SLICE_HALF_MIN, WF.SLICE_HALF_MAX)

func _build_sfx() -> void:
	sfx = SFX.new()
	add_child(sfx)
	sfx.set_enabled(sfx_on)

func toggle_sfx() -> void:
	sfx_on = not sfx_on
	if sfx != null:
		sfx.set_enabled(sfx_on)
	print("DBG sfx=", sfx_on)
	if sfx_on:
		_play_sfx("jump")

func _play_sfx(kind: String) -> void:
	if sfx == null or not sfx_on:
		return
	sfx.play_sfx(kind)


# ---------------------------------------------------------------- 联机（LAB V2）

func _setup_net() -> void:
	if net_code == "":
		return
	net = NL.new()
	add_child(net)
	net.view_changed.connect(_on_net_view)
	net.peer_moved.connect(_on_peer_moved)
	net.game_event.connect(_on_net_event)
	net.link_ready.connect(_on_net_ready)
	net.link_error.connect(func(c: String) -> void: print("NETDBG error=", c))
	net.link_down.connect(func(r: String) -> void:
		print("NETDBG down=", r)
		net_on = false)
	net_on = true
	net.login_and_connect(net_code, net_host)

func _on_net_ready() -> void:
	net.create_room()

## 房间状态机：无人则建房；有房未入座则入座；两人齐则各自准备，房主开局
func _on_net_view(room: Dictionary) -> void:
	if net == null:
		return
	if room.is_empty():
		net.create_room()
		return
	if net.my_pid == "":
		net.my_pid = str(room.get("you", ""))
	var seats: Array = room.get("seats", [])
	var seated := false
	for st in seats:
		if str(st.get("pid", "")) == net.my_pid:
			seated = true
			net.my_role = str(st.get("role", ""))
	if not seated:
		net.join_room()
		return
	var phase := str(room.get("phase", "lobby"))
	if phase == "running":
		if state != "play" and state != "rescue" and state != "win" and state != "lose":
			load_level(int(room.get("level", 0)))
			state = "play"
		elapsed = maxf(0.0, net.now() - net.t0())
		return
	if phase == "over":
		return
	# lobby
	var my_seat: Dictionary = {}
	var all_ready := seats.size() >= 2
	for st in seats:
		if str(st.get("pid", "")) == net.my_pid:
			my_seat = st
		if not bool(st.get("ready", false)):
			all_ready = false
	if not bool(my_seat.get("ready", false)):
		net.set_ready(true)
		return
	if all_ready and str(room.get("host", "")) == net.my_pid:
		net.start(level_index)

func _on_peer_moved(pid: String, pos: Vector3, alive: bool) -> void:
	net_peer_target[pid] = pos
	net_peer_alive[pid] = alive

func _on_net_event(kind: String, pid: String, pos: Vector3) -> void:
	if pid == net.my_pid:
		return
	var a := _actor_of_pid(pid)
	match kind:
		"extract":
			if a != null:
				a.extracted = true
		"rescued":
			if state == "play":
				_begin_rescue(a if a != null else _actor_at(0))
		"down":
			if a != null:
				a.alive = false
			_lose("同伴 %s 被球波扫中" % (a.def.get("name", "?") if a != null else "队友"))

func _actor_of_pid(pid: String) -> AC:
	if net == null or net.room.is_empty():
		return null
	for st in net.room.get("seats", []):
		if str(st.get("pid", "")) == pid:
			return _actor_at(0 if str(st.get("role", "")) == "xiaohei" else 1)
	return null

func _my_actor() -> AC:
	if not net_on or net == null:
		return _actor_at(0)
	return _actor_at(0 if net.my_role == "xiaohei" else 1)

func _peer_actor() -> AC:
	if not net_on or net == null:
		return null
	return _actor_at(1 if net.my_role == "xiaohei" else 0)

func _peer_pid() -> String:
	if net == null or net.room.is_empty():
		return ""
	for st in net.room.get("seats", []):
		if str(st.get("pid", "")) != net.my_pid:
			return str(st.get("pid", ""))
	return ""

func net_label() -> String:
	if not net_on or net == null:
		return ""
	if not net.connected:
		return "联机：连接中…"
	if net.room.is_empty():
		return "联机：等待房间"
	var seats: Array = net.room.get("seats", [])
	return "联机 %s · %s · %d/2" % [str(net.room.get("phase", "?")),
		("小黑" if net.my_role == "xiaohei" else "无限"), seats.size()]

func _maybe_autoshot() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		return
	_autoshot = true
	var out := ""
	var frames := 240
	var lvl := 0
	var want_play := false
	var want_theme := -1
	var want_sfx := -1
	var want_render := ""
	var want_slice := -1.0
	for a in args:
		if a.begins_with("--shot="):
			out = a.substr(7)
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
		elif a.begins_with("--level="):
			lvl = int(a.substr(8))
		elif a.begins_with("--theme="):
			want_theme = int(a.substr(8))
		elif a.begins_with("--sfx="):
			want_sfx = int(a.substr(6))
		elif a.begins_with("--render="):
			want_render = a.substr(9)
		elif a.begins_with("--slice="):
			# --slice=24 直接给米数；也接受 global / max / full（= 全球面）与 slice / min（= 最薄带）
			var sv := a.substr(8).strip_edges().to_lower()
			if sv == "global" or sv == "max" or sv == "full":
				want_slice = WF.SLICE_HALF_MAX
			elif sv == "slice" or sv == "min" or sv == "thin":
				want_slice = WF.SLICE_HALF_MIN
			elif sv.is_valid_float():
				want_slice = float(sv)
		elif a == "--bot":
			_bot = true
		elif a == "--chain":
			_bot = true
			_bot_chain = true
		elif a == "--play":
			want_play = true
		elif a == "--forget":
			_forget_armed = true
		elif a == "--solo":
			mode = "solo"
		elif a.begins_with("--lab="):
			net_code = a.substr(6)
		elif a.begins_with("--host="):
			net_host = a.substr(7)
	if lvl != level_index:
		load_level(lvl)
	if want_theme >= 0:
		_apply_theme(want_theme, true)
	if want_slice > 0.0:
		set_wave_slice(want_slice)        # --slice= 只覆盖本次运行，不改玩家存档
	elif want_render != "":
		# 兼容上一版 --render=<slice/global>：slice 回到默认球带，global 拉到全球面
		set_wave_slice(WF.SLICE_HALF_MAX if want_render == "global" else WF.SLICE_HALF_DEFAULT)
	if want_sfx >= 0 and (want_sfx == 0) == sfx_on:
		toggle_sfx()
	if want_play:
		start_play()
	for i in range(frames):
		await get_tree().process_frame
	_debug_dump()
	if out != "":
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(out)
		print("AUTOSHOT ", out, " ", img.get_width(), "x", img.get_height())
	get_tree().quit()

func _debug_dump() -> void:
	print("DBG level=", level_index, " name=", level.get("name", ""), " state=", state)
	print("DBG reason=", lose_reason, " elapsed=%.1f" % elapsed, " win=", win_info)
	print("DBG clocks=", wave.clocks.size(), " period=", wave.period, " t=%.2f" % wave.t,
		" wave_slice=%.0fm" % wave_slice, "(", wave_render_label(), ")")
	for c in wave.clocks:
		print("DBG clock ", c["id"], " pos=", c["pos"], " strata=", c["stratum"])
	for a in actors:
		var s := wave.sample(a.position)
		print("DBG actor ", a.def.get("name", "?"), " pos=", a.position, " jumps=", a.jumps,
			" backfill=%.2f" % a.backfill, " gap=%.2f" % float(s["gap"]),
			" near=", wave.clock_label(int(s["clock"])), " alive=", a.alive,
			" anchor=", a.anchor_on,
			(" stamina=%.1f/%.1fm" % [a.stamina, a.stamina_max]) if a.has_stamina() else " stamina=off",
			" teleport=", a.is_teleporter(), " hollow=", a.unfilled_count())
	print("DBG team fill=", fill_mat, " band_here=", _band_at_here(),
		" hollow_total=", _team_unfilled(), " expose_count=", expose_count,
		" team_pos=", team_pos(), " patch_ready=", _patch_ready())

# ---------------------------------------------------------------- 装配

func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.010, 0.016, 0.026)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.44, 0.56)
	env.ambient_light_energy = 1.10
	env.fog_enabled = true
	env.fog_light_color = Color(0.045, 0.080, 0.110)
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.0
	we.environment = env
	add_child(we)
	_env = env

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_color = Color(0.70, 0.85, 1.0)
	sun.light_energy = 0.50
	sun.shadow_enabled = false
	add_child(sun)
	_sun = sun

	var ground := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(2400, 2400)
	ground.mesh = pl
	var gm := ShaderMaterial.new()
	gm.shader = preload("res://shaders/grid_ground.gdshader")
	ground.material_override = gm
	ground.position = Vector3(0, -0.35, 0)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	_ground_mat = gm

	_overlay_im = ImmediateMesh.new()
	_overlay_mi = MeshInstance3D.new()
	_overlay_mi.mesh = _overlay_im
	_overlay_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_overlay_mat = StandardMaterial3D.new()
	_overlay_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay_mat.vertex_color_use_as_albedo = true
	_overlay_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_overlay_mat.no_depth_test = true
	add_child(_overlay_mi)

func _build_actors() -> void:
	wave = WF.new()
	wave.name = "WaveField"
	add_child(wave)

	_goal_node = _build_goal()
	add_child(_goal_node)
	_exit_node = _build_exit()
	add_child(_exit_node)

	_focus = Node3D.new()
	_focus.name = "Focus"
	add_child(_focus)

	rig = CR.new()
	rig.name = "CameraRig"
	add_child(rig)

	_rebuild_roster()

func _update_focus() -> void:
	if _focus == null or actors.is_empty():
		return
	var acc := Vector3.ZERO
	for a in actors:
		acc += a.position
	_focus.position = acc / float(actors.size())

func _rebuild_roster() -> void:
	for a in actors:
		a.queue_free()
	actors.clear()
	_aims.clear()

	var roster: Array = []
	if mode == "duo":
		roster = ["xiaohei", "wuxian"]
	else:
		solo_id = solo_id if defs.has(solo_id) else "xiaohei"
		roster = [solo_id]

	for id in roster:
		var a := AC.new()
		a.setup(defs[id])
		add_child(a)
		actors.append(a)
		_aims.append(_make_aim_marker(defs[id]["color"]))

	if not actors.is_empty():
		_update_focus()
		rig.set_target(_focus)

func _make_aim_marker(col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 2.4
	tor.outer_radius = 3.4
	tor.rings = 40
	tor.ring_segments = 8
	mi.mesh = tor
	mi.rotation_degrees = Vector3(90, 0, 0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 1.8
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi

func _build_goal() -> Node3D:
	var root := Node3D.new()
	root.name = "Goal"
	var tex: Texture2D = load("res://assets/sprites/goal_spirit.png")
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.pixel_size = 0.014
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.offset = Vector2(0, float(tex.get_height()) * 0.5)
	sp.modulate = Color(0.75, 1.0, 0.85)
	root.add_child(sp)

	var ring := _ring_mesh(LevelData.RESCUE_RADIUS, Color(0.40, 1.0, 0.60))
	root.add_child(ring)

	var lab := Label3D.new()
	lab.text = "冬冬"
	lab.position = Vector3(0, 9.0, 0)
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.modulate = Color(0.60, 1.0, 0.75)
	lab.font_size = 96
	lab.pixel_size = 0.07
	lab.no_depth_test = true
	lab.outline_size = 18
	lab.outline_modulate = Color(0, 0, 0, 0.85)
	lab.render_priority = 10
	root.add_child(lab)
	return root

func _build_exit() -> Node3D:
	var root := Node3D.new()
	root.name = "Exit"
	root.add_child(_ring_mesh(LevelData.RESCUE_RADIUS, Color(0.55, 0.85, 1.0)))
	var lab := Label3D.new()
	lab.text = "接应点"
	lab.position = Vector3(0, 9.0, 0)
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.modulate = Color(0.60, 0.88, 1.0)
	lab.font_size = 88
	lab.pixel_size = 0.07
	lab.no_depth_test = true
	lab.outline_size = 18
	lab.outline_modulate = Color(0, 0, 0, 0.85)
	lab.render_priority = 10
	root.add_child(lab)
	root.visible = false
	return root

func _ring_mesh(radius: float, col: Color) -> MeshInstance3D:
	var tor := TorusMesh.new()
	tor.inner_radius = radius - 0.8
	tor.outer_radius = radius
	tor.rings = 96
	tor.ring_segments = 6
	var mi := MeshInstance3D.new()
	mi.mesh = tor
	mi.rotation_degrees = Vector3(90, 0, 0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 2.0
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = HD.new()
	hud.game = self
	var f: Font = load("res://assets/fonts/cn.woff2")
	if f:
		hud.font = f
		var th := Theme.new()
		th.default_font = f
		th.default_font_size = 16
		hud.theme = th
	layer.add_child(hud)

# ---------------------------------------------------------------- 关卡

func load_level(idx: int) -> void:
	level_index = clampi(idx, 0, levels.size() - 1)
	level = levels[level_index]
	wave.setup(level)
	wave.focus = level["spawn"]
	for a in actors:
		a.reset_to(level["spawn"])
	fill_mat = LevelData.stratum_at(level["spawn"])
	switch_hint_t = 0.0
	patch_hint_t = 0.0
	render_hint_t = 0.0
	expose_count = 0
	_forget_used = false
	_sync_team()
	_goal_node.position = level["goal"]
	_exit_node.position = level["exit"]
	_exit_node.visible = false
	_update_focus()
	rig.snap()
	elapsed = 0.0
	lose_reason = ""
	win_info = ""
	state = "title"
	world_time = 0.0
	# 换关/重开后把当前主题重新压到新的波场上（wave.setup() 会重置内部配色）
	_apply_theme(theme_index, false)
	# 渲染模式同理：壳池被重建，需要重新压一次（保持玩家当前选择）
	_apply_wave_render()

func start_play() -> void:
	if state == "title":
		state = "play"
		elapsed = 0.0

# ---------------------------------------------------------------- 共用控制点

## 谁在执行位移：双人时固定为唯一的传送者（小黑 / 1P），单人就是那名角色
func leader() -> AC:
	for a in actors:
		if a.is_teleporter():
			return a
	return actors[0] if actors.size() > 0 else null

## 随行的那名（无限）：没有位移能力，只跟着控制点走
func follower() -> AC:
	var l := leader()
	for a in actors:
		if a != l:
			return a
	return null

## 团队控制点位置（HUD / 判定都以它为准）
func team_pos() -> Vector3:
	var l := leader()
	return l.position if l != null else Vector3(level.get("spawn", Vector3.ZERO))

## 把两人钉在同一个控制点上：传送者即控制点，随行者只做 ≤0.8m 的站位微错开
## 随行者的位移状态（跳数 / 回填 / 存活 / 脱出）全部由传送者镜像，不能各自跳波
func _sync_team() -> void:
	var l := leader()
	if l == null:
		return
	l.position = _clamp_world(l.position)
	var f := follower()
	if f == null:
		return
	var off := f.position - l.position
	off.y = 0.0
	if off.length() > LevelData.TEAM_OFFSET_MAX:
		off = off.normalized() * LevelData.TEAM_OFFSET_MAX
	if off.length() < 0.15:
		off = Vector3(-0.52, 0.0, 0.22)   # 完全重合时给一个固定侧后位，避免两个精灵叠在一起
	f.position = l.position + off
	f.jumps = l.jumps
	f.backfill = l.backfill
	f.alive = l.alive
	f.extracted = l.extracted
	f.rescued = l.rescued
	f.facing = l.facing

# ---------------------------------------------------------------- 填充物 / 补填

## 脚下岩带要求的填充物（蓝带金刚岩 / 文白岩红带）
func _band_at_here() -> String:
	var l := leader()
	return LevelData.stratum_at(l.position) if l != null else LevelData.FILL_RED

## 团队未回填（异质 / 补填失败）的空洞总数
func _team_unfilled() -> int:
	var l := leader()
	return l.unfilled_count() if l != null else 0

## 现在能不能按 F 补填：有未填空洞、已过 1s 回填冷却、体力够 FILL_PATCH_COST
func _patch_ready() -> bool:
	var l := leader()
	if l == null or not l.is_teleporter() or not l.alive or l.extracted:
		return false
	if l.backfill > 0.0 or l.unfilled_count() <= 0:
		return false
	return (not l.has_stamina()) or l.stamina >= LevelData.FILL_PATCH_COST - 0.0001

## B：换填充物（前段文白岩红带 → 过线后必须换成蓝带金刚岩）
func _swap_fill() -> void:
	if state != "play" and state != "rescue":
		return
	fill_mat = LevelData.FILL_BLUE if fill_mat == LevelData.FILL_RED else LevelData.FILL_RED
	switch_hint_t = 3.0
	_play_sfx("jump")
	print("DBG fill=", fill_mat, " band_here=", _band_at_here(), " t=%.2f" % wave.t)

## F：小黑折返补填最近一个未填实的空洞（耗一次传送 + FILL_PATCH_COST 体力，同一个洞只补一次）
func _patch_first() -> void:
	var l := leader()
	if l == null or not l.is_teleporter():
		return
	if not _patch_ready():
		return
	var cav: Dictionary = l.first_unfilled()
	if cav.is_empty():
		return
	if not l.patch_cavity(cav):
		return
	patch_hint_t = 2.0
	_play_sfx("jump")
	print("DBG patch cav=", cav.get("pos", Vector3.ZERO), " t=%.2f" % wave.t,
		" hollow_left=", l.unfilled_count(), " stamina=%.1f" % l.stamina)

## 每帧维护提示计时：换带提示 / 补填提示
func _update_fill_hint(dt: float) -> void:
	if switch_hint_t > 0.0:
		switch_hint_t = maxf(0.0, switch_hint_t - dt)
	if patch_hint_t > 0.0:
		patch_hint_t = maxf(0.0, patch_hint_t - dt)
	if render_hint_t > 0.0:
		render_hint_t = maxf(0.0, render_hint_t - dt)

# ---------------------------------------------------------------- 输入

func _unhandled_input(event: InputEvent) -> void:
	if _autoshot:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				load_level(level_index)
			KEY_N:
				load_level((level_index + 1) % levels.size())
			KEY_1:
				load_level(0)
			KEY_2:
				load_level(1)
			KEY_TAB:
				clairvoyance = not clairvoyance
			KEY_T:
				toggle_theme()
			KEY_V:
				toggle_wave_render()
			KEY_G:
				toggle_sfx()
			KEY_B:
				_swap_fill()
			KEY_F:
				_patch_first()
			KEY_SHIFT:
				slowmo = not slowmo
			KEY_M:
				mode = "solo" if mode == "duo" else "duo"
				_rebuild_roster()
				load_level(level_index)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if state == "title":
					start_play()
				elif state == "win" or state == "lose":
					load_level(level_index)

	# 鼠标：左键优先让给 HUD 的「可见厚度」滑块——按下即接管拖动，松手才落值并写盘，
	# 拖动过程中绝不触发小黑传送；只有点在没有滑块的画面上才是传送。
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if hud != null and hud.slice_slider_hit(event.position):
				_slice_drag = true
				set_wave_slice_ratio(hud.slice_slider_ratio(event.position))
				return
			if state == "play" or state == "rescue":
				_teleport_to_mouse()
		elif _slice_drag:
			_slice_drag = false
			if hud != null:
				set_wave_slice_ratio(hud.slice_slider_ratio(event.position), true)
		return

	if event is InputEventMouseMotion and _slice_drag:
		if hud != null:
			set_wave_slice_ratio(hud.slice_slider_ratio(event.position))
		return

func _actor_at(i: int) -> AC:
	return actors[i] if i < actors.size() else null

## 1P 用鼠标在世界平面取点；2P 用面向方向满射程。
func _aim_point(i: int) -> Vector3:
	var a = _actor_at(i)
	if a == null:
		return Vector3.ZERO
	var cam := rig.cam()
	if cam == null:
		return a.position
	if i > 0:
		var dir: Vector3 = a.facing
		if dir.length() < 0.01:
			dir = Vector3.FORWARD
		var half := Input.is_key_pressed(KEY_U)
		return a.position + dir.normalized() * (a.jump_range() * (0.45 if half else 1.0))

	var mp := get_viewport().get_mouse_position()
	var origin: Vector3 = cam.project_ray_origin(mp)
	var dir2: Vector3 = cam.project_ray_normal(mp)
	if absf(dir2.y) < 0.0001:
		return a.position
	var tt: float = (a.position.y - origin.y) / dir2.y
	if tt <= 0.0:
		return a.position
	var hit: Vector3 = origin + dir2 * tt
	hit.y = a.position.y
	var off: Vector3 = hit - a.position
	if off.length() > a.jump_range():
		off = off.normalized() * a.jump_range()
	return a.position + off

## 左键 = 小黑施展空间传送：无限先在脚下吞出 2m 球形空腔，两人整体挪过去
func _teleport_to_mouse() -> void:
	var a: AC = _my_actor()
	if a == null:
		return
	if not a.is_teleporter():
		return
	var p := _aim_point(actors.find(a))
	if a.try_teleport(p, fill_mat):
		_play_sfx("jump")
		if net_on and net != null and net.connected and net.is_running():
			net.event("jump", p)

# ---------------------------------------------------------------- 主循环

func _process(dt: float) -> void:
	dt = minf(dt, 1.0 / 20.0)
	if _bot:
		dt = 1.0 / 30.0
	wave.set_speed_scale(0.5 if slowmo else 1.0)

	if state == "play" or state == "rescue":
		elapsed += dt * (0.5 if slowmo else 1.0)


	if net_on and net != null and net.connected:
		# 联机：只驱动自己那名角色，同伴位置以网络为准
		var mine := _my_actor()
		var peer := _peer_actor()
		if mine != null:
			_drive(mine, KEY_W, KEY_S, KEY_A, KEY_D, KEY_SPACE, KEY_CTRL, dt, true)
		if peer != null:
			var tgt = net_peer_target.get(_peer_pid(), null)
			if typeof(tgt) == TYPE_VECTOR3:
				peer.position = peer.position.lerp(tgt, minf(1.0, dt * 12.0))
			peer.alive = bool(net_peer_alive.get(_peer_pid(), peer.alive))
		# 共用控制点：绝对信标不再参与判定，联机时各自本地只操控自己的角色
		for a in actors:
			a.tick(dt)
		if mine != null:
			wave.focus = mine.position
		else:
			wave.focus = level["spawn"]
		if state == "play" or state == "rescue":
			wave.t = maxf(0.0, net.now() - net.t0())
			elapsed = wave.t
			net_pose_acc += dt
			if net_pose_acc >= 0.08 and mine != null:
				net_pose_acc = 0.0
				net.pose(mine.position)
		wave.advance(0.0)
		world_time += dt
	else:
		# 共用控制点：只驱动执行位移的小黑，无限随行（不能各自跳波，也不能各自飞）
		var l1 := leader()
		if l1 != null:
			_drive(l1, KEY_W, KEY_S, KEY_A, KEY_D, KEY_SPACE, KEY_CTRL, dt, true)
		_sync_team()
		for a in actors:
			a.tick(dt)
		wave.focus = l1.position if l1 != null else level["spawn"]
		wave.advance(dt if state != "title" else dt * 0.6)
		world_time += dt

	_update_fill_hint(dt)

	if _bot and (state == "play" or state == "rescue"):
		_bot_tick()

	# 自检：--chain 让 bot 通关第一关后立刻进第二关，用于验证"记录跨关保留"
	if _bot_chain and state == "win" and level_index == 0:
		print("DBG chain level0 done, records=", records)
		load_level(1)
		start_play()
		print("DBG chain enter level1, records_kept=", records, " first_record=", _record_text(0))

	if state == "play" or state == "rescue":
		_check_rules()

	_update_markers()
	_draw_overlay()
	_update_focus()
	rig.update_follow(dt)

func _drive(a, up: int, dn: int, lf: int, rt: int, rise: int, sink: int, dt: float, use_mouse: bool) -> void:
	var iv := Vector2.ZERO
	var vert := 0.0
	if state == "play" or state == "rescue":
		if Input.is_key_pressed(lf):
			iv.x -= 1.0
		if Input.is_key_pressed(rt):
			iv.x += 1.0
		if Input.is_key_pressed(up):
			iv.y -= 1.0
		if Input.is_key_pressed(dn):
			iv.y += 1.0
		if Input.is_key_pressed(rise):
			vert += 1.0
		if Input.is_key_pressed(sink):
			vert -= 1.0
	a.update_motion(dt, rig.basis_flat(), iv, vert)

# ---------------------------------------------------------------- 判定

func _check_rules() -> void:
	var tp := team_pos()   # 团队共用控制点：所有位置判定都以它为准
	# 撤离优先级最高：踩到接应点即锁定脱出，脱离波场、不再参与触壳判定
	if state == "rescue":
		var all_out := true
		for a in actors:
			if not a.alive:
				all_out = false
				continue
			if a.extracted:
				continue
			var eh0 := Vector3(tp.x - level["exit"].x, 0.0, tp.z - level["exit"].z)
			if eh0.length() <= LevelData.RESCUE_RADIUS \
					and absf(tp.y - level["exit"].y) <= LevelData.RESCUE_DY:
				a.extracted = true
				print("DBG extract ", a.def.get("name", "?"), " @t=%.2f" % wave.t)
				if net_on and net != null and net.connected and net.is_running():
					net.event("extract", a.position)
			else:
				all_out = false
		if all_out:
			_win(actors[0])
			return
	if rescue_grace > 0.0:
		rescue_grace = maxf(0.0, rescue_grace - get_process_delta_time())
		return
	for a in actors:
		if not a.alive or a.extracted:
			continue
		# 1) 控制点触壳（两人共用控制点，站位微错开不参与判定）
		var s := wave.sample(tp)
		if float(s["gap"]) <= LevelData.TOL_SAFE:
			print("POSCATCH actor=", a.def.get("name", "?"), " pos=", a.position, " s=", s, " t=%.2f" % wave.t)
			_drop(a, "被 %s 的球波扫过" % wave.clock_label(int(s["clock"])))
			continue
		# 2) 旧洞 1s 回填期内被扫中
		var caught_site := -1
		var caught_clock := -1
		for i in range(a.sites.size()):
			var site: Dictionary = a.sites[i]
			var g := wave.gap_at(site["pos"], wave.t)
			if float(g["gap"]) <= LevelData.TOL_SAFE:
				caught_site = i
				caught_clock = int(g["clock"])
				break
		if caught_site >= 0:
			var cav: Dictionary = a.sites[caught_site]
			var sd: Dictionary = wave.gap_at(cav["pos"], wave.t)
			var hollow := bool(cav.get("wrong", false))
			print("SITECATCH actor=", a.def.get("name", "?"), " site=", cav["pos"],
				" gap=", sd, " t=%.2f" % wave.t, " left=%.2f" % float(cav["left"]),
				" fill=", cav.get("fill", "?"), " band=", cav.get("band", "?"),
				" hollow=", hollow, " patched=", cav.get("patched", false))
			if hollow:
				expose_count += 1
				_drop(a, "空洞未回填（填充物 %s ≠ 岩带 %s）被 %s 扫中" % [
					LevelData.fill_name(str(cav.get("fill", LevelData.FILL_RED))),
					LevelData.fill_name(str(cav.get("band", LevelData.FILL_BLUE))),
					wave.clock_label(caught_clock)])
			else:
				_drop(a, "旧洞回填被 %s 扫中" % wave.clock_label(caught_clock))
			continue
		# 3) 救出（水平接触 + 高度窗口）
		if state == "play":
			var gh := Vector3(tp.x - level["goal"].x, 0.0, tp.z - level["goal"].z)
			if gh.length() <= LevelData.RESCUE_RADIUS \
					and absf(tp.y - level["goal"].y) <= LevelData.RESCUE_DY:
				_begin_rescue(a)

	if state == "rescue":
		for a in actors:
			if not a.alive:
				_lose(lose_reason if lose_reason != "" else "同伴未能撤离")
				return

	var anyone := false
	for a in actors:
		if a.alive:
			anyone = true
	if not anyone and (state == "play" or state == "rescue"):
		_lose(lose_reason if lose_reason != "" else "全员暴露在球波中")

## 两人共用一个控制点：任何一处触壳 / 空洞暴露都是团队暴露，全员退出本局
func _drop(a, reason: String) -> void:
	for b in actors:
		b.alive = false
	_play_sfx("caught")
	var msg := "%s %s @t=%.2f pos=%s" % [a.def.get("name", "?"), reason, wave.t, str(a.position)]
	print("DBG drop ", msg)
	if net_on and net != null and net.connected and net.is_running():
		net.event("down", a.position)
	if lose_reason == "":
		lose_reason = msg
	_lose(lose_reason)

func _begin_rescue(a) -> void:
	if state != "play":
		return
	state = "rescue"
	rescue_grace = 1.2
	for b in actors:
		b.open_rescue_window()
	a.rescued = true
	_exit_node.visible = true
	if net_on and net != null and net.connected and net.is_running():
		net.event("rescued", a.position)
	win_info = "%s 已抵达冬冬身边" % a.def.get("name", "?")
	# 双人时另一人仍要跟着撤出
	if actors.size() >= 2:
		for b in actors:
			if b != a:
				b.rescued = true

func _lose(reason: String) -> void:
	if state == "lose" or state == "win":
		return
	state = "lose"
	lose_reason = reason

func _win(a) -> void:
	if state == "win":
		return
	state = "win"
	_play_sfx("win")
	var lw := leader()
	var jumps: int = lw.jumps if lw != null else 0
	var g := LevelData.grade_of(level, jumps, elapsed)
	win_info = "救出冬冬 · 撤离完成 · 跳数 %d · 用时 %.1fs" % [jumps, elapsed]
	# 记录只写内存、跨关与重开都保留：取更优评级，同评级取更少跳数
	var rec := {"jumps": jumps, "seconds": elapsed, "grade": g}
	if not records.has(level_index):
		records[level_index] = rec
	else:
		var old: Dictionary = records[level_index]
		if _better(g, str(old.get("grade", "C"))) \
				or (g == str(old.get("grade", "C")) and jumps < int(old.get("jumps", 99999))):
			records[level_index] = rec
	print("DBG records=", records)

func _better(a: String, b: String) -> bool:
	var order := {"S": 0, "A": 1, "B": 2, "C": 3}
	return order.get(a, 9) < order.get(b, 9)

## 关卡记录文本（跳数 / 用时 / 评级）；未通关返回"暂无记录"
func _record_text(idx: int) -> String:
	if not records.has(idx):
		return "暂无记录"
	var r: Dictionary = records[idx]
	return "跳数 %d · 用时 %.1fs · 评级 %s" % [int(r.get("jumps", 0)), float(r.get("seconds", 0.0)), str(r.get("grade", "-"))]

# ---------------------------------------------------------------- 自检 bot

func _bot_tick() -> void:
	# bot 也走共用控制点：先按岩带同步填充物，再处理忘填导致的空洞补填，最后才考虑下一跳
	var a := leader()
	if a == null or not a.alive or a.extracted:
		return
	if fill_mat != _band_at_here():
		# --forget 自检开关：漏换一次后仍用旧填充物再跳一次，造出异质空洞，验证「小黑折返补填」
		if _forget_armed and not _forget_used:
			_forget_used = true
			_forget_jump = a.jumps
			print("DBG bot forget fill @t=%.2f band=" % wave.t, _band_at_here())
		elif _forget_armed and _forget_used and a.jumps <= _forget_jump:
			pass   # 这一跳故意还用旧填充物，落地后这个空腔就是异质空洞
		else:
			_swap_fill()
	if _patch_ready() and a.stamina > LevelData.FILL_PATCH_COST + 2.0:
		_patch_first()
	# 体力不足时 can_jump() 为 false：原地等回体，别空转也别硬跳
	if not a.can_jump():
		return
	_bot_actor(a)

func _bot_actor(a: AC) -> void:
	var target: Vector3 = level["goal"] if state == "play" else level["exit"]
	var flat := Vector3(target.x - a.position.x, 0.0, target.z - a.position.z)
	var hd := flat.length()
	var dyw := target.y - a.position.y
	if hd <= 8.0 and absf(dyw) <= 8.0:
		return
	if hd <= 8.0:
		var cy: float = a.position.y + signf(dyw) * minf(absf(dyw), a.jump_range() * 0.3)
		_bot_try(a, Vector3(a.position.x, cy, a.position.z), target)
		return
	var dir := flat / hd
	var step: float = minf(a.jump_range() - 2.0, hd)
	# 距离预算制：体力是"还能瞬移多少米"，所以步长必须压在剩余预算内，
	# 同时取一个可持续的步长（落地后停 1s 回填期间回体，基本补回这一跳开销），
	# 避免一跳吃干预算后被迫原地干等 3s。
	var budget: float = a.stamina_budget() if a.has_stamina() else 1.0e9
	var hold_span := 1.2
	if a.has_stamina():
		# 距离预算制下"这一跳能跳多远"取决于"等到起跳时预算够不够"：
		# 设目标步长 H，落地后剩 budget-H，回体到 H 需要 wait=(H-(budget-H))/regen，
		# 起跳时刻 dep = max(回填 1s, wait)。落点必须撑满 dep + 回填 1s（离开后旧洞
		# 还要走完自己的冷却），因此安全窗口随步长动态伸缩。
		var hop: float = minf(step, LevelData.STAMINA_BOT_HOP)
		if budget < hop - 0.5:
			# 预算不够目标步长时，先攒回体再走大步（碎步会让跳数暴涨、评级掉到 C，
			# 而且每一步都要多背一次旧洞回填风险）；只有脚下已经撑不住攒体时间才立刻撤。
			var wait_need: float = (hop - budget) / maxf(a.stamina_regen, 0.001)
			var stand_gap: float = wave.window_gap(
				a.position, wait_need + LevelData.BACKFILL + 0.3)
			if stand_gap >= LevelData.TOL_SAFE + 0.4:
				return
			hop = maxf(budget - 0.5, LevelData.STAMINA_MIN_JUMP)
		var wait_h: float = maxf(0.0, (hop - (budget - hop)) / maxf(a.stamina_regen, 0.001))
		var dep: float = maxf(LevelData.BACKFILL, wait_h)
		if dep > LevelData.BACKFILL + 1.6:
			# 要等太久，落点撑不住：退到"落地即可再跳"的步长，窗口回到 2s 级
			hop = minf(hop, (budget + a.stamina_regen * LevelData.BACKFILL) * 0.5)
			dep = LevelData.BACKFILL
		step = minf(hop, budget - 0.5)
		if step < LevelData.STAMINA_MIN_JUMP:
			return
		hold_span = maxf(hold_span, dep + LevelData.BACKFILL + 0.3)
	var base: Vector3 = a.position + dir * step
	var side := Vector3(-dir.z, 0.0, dir.x)
	var cands: Array = [base]
	# 五钟同高（第一关）时抬高没有意义：切面壳半径会随高度变，短步长（半预算跳）
	# 更容易被挤进"落地即贴壳"的死角，故同高关只保留平面候选。
	var vert_ok: bool = not _level_coplanar()
	if vert_ok:
		for dy in [14.0, -14.0, 30.0, -30.0, 46.0, -46.0]:
			cands.append(base + Vector3(0.0, dy, 0.0))
	for off in [22.0, -22.0]:
		if vert_ok:
			cands.append(base + side * off + Vector3(0.0, 12.0, 0.0))
			cands.append(base + side * off - Vector3(0.0, 12.0, 0.0))
		else:
			cands.append(base + side * off)
	# 逼近终点时在接应圈内做环形采样，挑圈内最安全的落点而不是硬踩圆心
	if hd <= a.jump_range() + 12.0:
		for ring_r in [0.0, 5.0, 10.0, 14.0]:
			var rr: float = ring_r
			for k in range(8):
				var ang: float = TAU * float(k) / 8.0
				var ox: float = cos(ang) * rr
				var oz: float = sin(ang) * rr
				for oy in [0.0, 12.0, -12.0]:
					cands.append(target + Vector3(ox, float(oy), oz))

	var best := Vector3.ZERO
	var best_score := -1.0e9 if a.has_stamina() else -1.0
	var fb := Vector3.ZERO
	var fb_gap := -1.0
	var risk := _site_risk(a.position)
	var hole_span := LevelData.BACKFILL + a.delay() + 0.15
	var hole := wave.window_gap(a.position, hole_span)
	# 共用控制点里，这一跳的出发位置就是回填期内的暴露点：撑不过回填窗口就先别跳，
	# 等这一波浪过去，否则等于把刚造的空洞连同两人一起丢进壳里。
	if hole < LevelData.TOL_SAFE + 0.2:
		return
	for c in cands:
		var cc := _clamp_world(c)
		if a.position.distance_to(cc) > a.jump_range() - 1.0:
			continue
		# 这一跳的实际瞬移距离就是消耗：超出剩余预算的候选不能选
		if a.has_stamina() and a.position.distance_to(cc) > budget - 0.5:
			continue
		# 评估窗口必须从"实际落地时刻"起算：长延迟角色的落点在 delay 之后才存在
		var g := _future_min_gap(cc, a.delay() + hold_span)
		if g > fb_gap:
			fb_gap = g
			fb = cc
		if g < LevelData.TOL_SAFE + 0.4:
			continue
		var ni := wave.next_impact(cc)
		var score := g + minf(float(ni["delta"]), 5.0) * LevelData.V_WAVE - risk * 1.5
		# 同等安全度下优先走大步：预算制里"每跳花多少米由距离决定"，步长大才省跳数
		score += a.position.distance_to(cc) * 0.35
		if hole < LevelData.TOL_SAFE + 1.0:
			score -= (LevelData.TOL_SAFE + 1.0 - hole) * 40.0
		if score > best_score:
			best_score = score
			best = cc
	if best_score < 0.0:
		# 直线候选全部不理想时，做一圈"逃逸搜索"：以当前点为心按角度 × 半径撒点。
		# 距离预算制下步长被压短、落点更密，只沿目标方向找点容易撞进"落地即贴壳"的死角，
		# 必须留出不朝目标方向的逃生选项；但逃生点本身仍必须先满足"站得住"，
		# 否则等于把旧洞丢进壳里自杀（安全优先、朝向其次）。
		var esc_safe := Vector3.ZERO
		var esc_safe_gap := -1.0e9
		var esc_safe_score := -1.0e9
		var esc_best := Vector3.ZERO
		var esc_gap := -1.0e9
		for k in range(16):
			var ang: float = TAU * float(k) / 16.0
			var dirv := Vector3(cos(ang), 0.0, sin(ang))
			for rr in [step, step * 0.8, step * 0.6, step * 0.4]:
				var r: float = rr
				if r < LevelData.STAMINA_MIN_JUMP:
					continue
				# 只允许"不后退"的逃生方向：球壳由五钟向外扩张，往场外退永远最安全，
				# 但那样会一路背向目标，必须在"站得住"和"别倒退"之间取交集。
				if dirv.dot(dir) < -0.2:
					continue
				var cc2 := _clamp_world(a.position + dirv * r)
				if a.position.distance_to(cc2) > a.jump_range() - 1.0:
					continue
				if a.has_stamina() and a.position.distance_to(cc2) > budget - 0.5:
					continue
				var g2 := _future_min_gap(cc2, a.delay() + hold_span)
				if g2 > esc_gap:
					esc_gap = g2
					esc_best = cc2
				if g2 < LevelData.TOL_SAFE + 0.4:
					continue
				var sc2 := g2 * 0.1 + 10.0 * dirv.dot(dir)
				if sc2 > esc_safe_score:
					esc_safe_score = sc2
					esc_safe_gap = g2
					esc_safe = cc2
		if esc_safe_gap > -1.0e8:
			fb_gap = esc_safe_gap
			fb = esc_safe
		elif esc_gap > fb_gap:
			fb_gap = esc_gap
			fb = esc_best
		# 逃生点同样必须真的能站住（撑到下一跳）：差一点就不跳，原地等这一波浪过去。
		# 半安全落点在 1s 回填期内就是送命点，冒险挪步的收益远小于被壳扫中的代价。
		if fb_gap < LevelData.TOL_SAFE + 0.4:
			return
		best = fb
	_bot_try(a, best, target)
	if a.has_stamina():
		print("  PLAN from=", a.position, " hole=%.2f hold=%.2f gapheld=%.2f bestgap=%.2f budget=%.1f" % [
			hole, hold_span, _future_min_gap(best, hold_span), _future_min_gap(best, 1.15), budget])

## 本关五钟是否同高（第一关五钟全在 y=0 平面）
func _level_coplanar() -> bool:
	for c in level.get("clocks", []):
		if absf(float(c["pos"].y)) > 1.0:
			return false
	return true

func _future_min_gap(p: Vector3, span: float) -> float:
	var best := 1.0e9
	# 采样密度必须够：波壳 10m/s，2s 窗口内走 20m，步数太少会漏掉"擦壳"的瞬间，
	# 从而把贴壳落点误判成安全（距离预算制下步长更短、落点更密，这个问题被放大）。
	var steps := 48
	for k in range(steps + 1):
		var tt := wave.t + span * float(k) / float(steps)
		var g := float(wave.gap_at(p, tt)["gap"])
		if g < best:
			best = g
	return best

func _site_risk(p: Vector3) -> float:
	var worst := 0.0
	for k in range(6):
		var g := float(wave.gap_at(p, wave.t + float(k) * 0.2)["gap"])
		if g < 4.0:
			worst += 4.0 - g
	return worst

func _bot_try(a: AC, p: Vector3, target: Vector3) -> void:
	if not a.try_teleport(p, fill_mat):
		return
	var s := wave.gap_at(p, wave.t)
	print("BOT ", a.def.get("name", "?"), " jump ", a.jumps, " t=%.2f" % wave.t, " pos=", p,
		" gap=%.1f" % float(s["gap"]), " near=", wave.clock_label(int(s["clock"])),
		" budget=%.1f" % a.stamina_budget(), " fill=", fill_mat,
		" band=", LevelData.stratum_at(a.position), " hollow=", a.unfilled_count(),
		" left=%.1f" % p.distance_to(target))

func _clamp_world(p: Vector3) -> Vector3:
	var q := p
	q.x = clampf(q.x, -LevelData.AIRCLAMP_XZ, LevelData.AIRCLAMP_XZ)
	q.z = clampf(q.z, -LevelData.AIRCLAMP_XZ, LevelData.AIRCLAMP_XZ)
	q.y = clampf(q.y, LevelData.AIRCLAMP_Y.x, LevelData.AIRCLAMP_Y.y)
	return q

# ---------------------------------------------------------------- 视觉

func _update_markers() -> void:
	for i in range(actors.size()):
		var a = actors[i]
		var mi: MeshInstance3D = _aims[i]
		# 共用控制点：落点环只属于执行传送的小黑；无限没有位移能力，也就不该有落点
		if not a.is_teleporter():
			mi.visible = false
			var sf := wave.sample(a.position)
			a.set_danger(clampf(1.0 - float(sf["gap"]) / 12.0, 0.0, 1.0))
			continue
		# 只因体力预算不够这一跳而跳不动时，也保留落点环，但染成告警红
		var stamina_blocked := false
		if a.has_stamina() and a.alive and not a.pending and a.backfill <= 0.0:
			var aim0 := _aim_point(i)
			stamina_blocked = a.position.distance_to(aim0) > a.stamina_budget() - 0.0001
		if (state == "play" or state == "rescue") and (a.can_jump() or stamina_blocked):
			var p := _aim_point(i)
			mi.position = p
			mi.visible = true
			var d: float = a.position.distance_to(p)
			var m := mi.material_override as StandardMaterial3D
			var k := clampf(d / maxf(a.jump_range(), 1.0), 0.0, 1.0)
			var base: Color = a.def.get("color", Color(0.45, 0.95, 1.0))
			if stamina_blocked:
				m.albedo_color = Color(1.0, 0.32, 0.28, 0.85)
				m.emission = Color(1.0, 0.30, 0.25)
			else:
				m.albedo_color = base.lerp(Color(1.0, 0.62, 0.28), k * 0.8)
				m.emission = base.lerp(Color(1.0, 0.55, 0.22), k * 0.8)
			mi.scale = Vector3(1.0 + 0.1 * sin(world_time * 6.0), 1.0, 1.0 + 0.1 * sin(world_time * 6.0))
		else:
			mi.visible = false
		var s := wave.sample(a.position)
		a.set_danger(clampf(1.0 - float(s["gap"]) / 12.0, 0.0, 1.0))

func _draw_overlay() -> void:
	_overlay_im.clear_surfaces()
	# 同伴信标圈
	for a in actors:
		if a.anchor_on:
			_ring(a.anchor_pos, LevelData.ANCHOR_RADIUS, Color(1.0, 0.85, 0.4, 0.35), 96)
	# 吞噬出的空洞：回填期内按当前填充物颜色收缩；异质（填错 / 补不上）空洞常亮橙红
	for a in actors:
		if not a.is_teleporter():
			continue
		for s in a.sites:
			var pos: Vector3 = s["pos"]
			var fcol: Color = LevelData.fill_color(str(s.get("fill", LevelData.FILL_RED)))
			if bool(s.get("wrong", false)):
				_ring(pos, LevelData.CAVITY_R, Color(1.0, 0.32, 0.20, 0.85), 40)
				_ring(pos, LevelData.CAVITY_R + 3.0, Color(1.0, 0.32, 0.20, 0.45), 40)
				continue
			var k := clampf(float(s["left"]) / LevelData.FILL_TAU, 0.0, 1.0)
			_ring(pos, LevelData.CAVITY_R * (0.45 + 0.55 * k),
				Color(fcol.r, fcol.g, fcol.b, 0.55 + 0.35 * k), 40)
	if clairvoyance:
		for i in range(wave.clocks.size()):
			var cp: Vector3 = wave.clocks[i]["pos"]
			_ring(Vector3(cp.x, wave.focus.y, cp.z), 9.0, Color(0.6, 0.9, 1.0, 0.25), 48)

func _ring(center: Vector3, radius: float, col: Color, seg: int) -> void:
	if radius <= 0.2:
		return
	var w := clampf(radius * 0.03, 0.25, 1.2)
	_overlay_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _overlay_mat)
	for k in range(seg + 1):
		var ang := TAU * float(k) / float(seg)
		var dirv := Vector3(cos(ang), 0.0, sin(ang))
		_overlay_im.surface_set_color(Color(col.r, col.g, col.b, col.a * 0.4))
		_overlay_im.surface_add_vertex(center + dirv * (radius - w))
		_overlay_im.surface_set_color(col)
		_overlay_im.surface_add_vertex(center + dirv * (radius + w))
	_overlay_im.surface_end()

# ---------------------------------------------------------------- HUD 数据

func hud_state() -> Dictionary:
	var players: Array = []
	for a in actors:
		var s := wave.sample(a.position)
		var ni := wave.next_impact(a.position)
		players.append({
			"id": a.def.get("id", ""),
			"name": a.def.get("name", ""),
			"tag": a.def.get("tag", ""),
			"range": a.jump_range(),
			"delay": a.delay(),
			"blind": float(a.def.get("blind", 0.0)),
			"color": a.def.get("color", Color.WHITE),
			"jumps": a.jumps,
			"backfill": a.backfill,
			"backfill_total": LevelData.BACKFILL,
			"has_stamina": a.has_stamina(),
			"stamina": a.stamina,
			"stamina_max": a.stamina_max,
			"stamina_budget": a.stamina_budget(),
			"stamina_min_jump": LevelData.STAMINA_MIN_JUMP,
			"stamina_regen": a.stamina_regen,
			"stamina_ratio": a.stamina_ratio(),
			"stamina_ready": a.stamina_ready(),
			"stamina_denied": a.stamina_denied_t,
			"stamina_regen_full": LevelData.STAMINA_REGEN_FULL,
			"teleport": a.is_teleporter(),
			"control": a.holds_control(),
			"hollow": a.unfilled_count(),
			"fill_name": LevelData.fill_name(fill_mat),
			"pending": a.pending,
			"pending_left": a.pending_left,
			"alive": a.alive,
			"anchor": a.anchor_on,
			"gap": float(s["gap"]),
			"next_delta": float(ni["delta"]),
			"next_clock": wave.clock_label(int(ni["clock"])),
			"dist_goal": a.position.distance_to(level["goal"]),
			"pos": a.position,
		})

	var rings: Array = []
	var clock_points: Array = []
	for i in range(wave.clocks.size()):
		var cp: Vector3 = wave.clocks[i]["pos"]
		var col: Color = wave.clocks[i]["color"]
		clock_points.append({
			"id": wave.clocks[i]["id"],
			"name": wave.clocks[i]["name"],
			"stratum": wave.clocks[i]["stratum"],
			"pos": cp,
			"color": col,
		})
		var rs: PackedFloat32Array = wave.radii(i)
		for k in range(rs.size()):
			var r: float = rs[k]
			var dy := wave.focus.y - cp.y
			if r > absf(dy) + 0.1 and r < 900.0:
				rings.append({"pos": cp, "radius": sqrt(r * r - dy * dy), "color": col})

	var overlay := ""
	if state == "title":
		overlay = "title"
	elif state == "win":
		overlay = "win"
	elif state == "lose":
		overlay = "lose"

	var jumps := 0
	var lh := leader()
	if lh != null:
		jumps = lh.jumps
	var grade := "-"
	if state == "play" or state == "rescue" or state == "win":
		grade = LevelData.grade_of(level, jumps, elapsed)

	return {
		"level_name": level.get("name", ""),
		"subtitle": level.get("subtitle", ""),
		"period": wave.period,
		"wavelength": wave.period * LevelData.V_WAVE,
		"mode": mode,
		"slowmo": slowmo,
		"clairvoyance": clairvoyance,
		"theme": theme_label(),
		"wave_render": "global" if wave_slice_is_global() else "slice",
		"wave_render_label": wave_render_label(),
		"wave_slice": wave_slice,
		"wave_slice_ratio": wave_slice_ratio(),
		"wave_slice_dragging": _slice_drag,
		"render_flash": render_hint_t > 0.0,
		"sfx": sfx_on,
		"first_record": _record_text(0),
		"show_first_record": (state == "win" and level_index > 0 and records.has(0)),
		"jumps": jumps,
		"seconds": elapsed,
		"grade": grade,
		"players": players,
		"fill": fill_mat,
		"fill_name": LevelData.fill_name(fill_mat),
		"fill_color": LevelData.fill_color(fill_mat),
		"band_here": _band_at_here(),
		"band_name": LevelData.fill_name(_band_at_here()),
		"need_switch": fill_mat != _band_at_here(),
		"switch_flash": switch_hint_t > 0.0,
		"hollow": _team_unfilled(),
		"expose_count": expose_count,
		"patch_cost": LevelData.FILL_PATCH_COST,
		"patch_limit": LevelData.FILL_PATCH_LIMIT,
		"patch_ready": _patch_ready(),
		"patch_flash": patch_hint_t > 0.0,
		"cavity_r": LevelData.CAVITY_R,
		"fill_tau": LevelData.FILL_TAU,
		"safe_margin": LevelData.SAFE_MARGIN,
		"team_pos": team_pos(),
		"goal_pos": level.get("goal", Vector3.ZERO),
		"exit_pos": level.get("exit", Vector3.ZERO),
		"phase": state,
		"rings": rings,
		"clock_points": clock_points,
		"overlay": overlay,
		"lose_reason": lose_reason,
		"win_info": win_info,
		"net": (net_label() if net_on else ""),
		"net_room": (net.room if (net_on and net != null) else {}),
	}
