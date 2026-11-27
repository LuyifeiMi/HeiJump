extends "res://scripts/game.gd"

## The new local courses share Actor's teleport, distance budget, cavity timer and
## WaveField's spherical collision rules. The legacy scene remains available.
signal presentation_changed(snapshot: Dictionary)

const COURSE_WAVE := preload("res://scripts/route_wave_field.gd")
const COURSE_HUD := preload("res://scripts/course_hud.gd")
const MAX_HOP := 50.0
const TARGET_RADIUS := 4.0
const TRAINING_HITS := 8
const MISSION_DISTANCE := 16000.0
const FIVE_WAVE_AT := 9500.0
const QUIET_SECONDS := 6.0
const PRACTICE_DISTANCE := 1000.0

@export var initial_mode := "menu"
var course_mode := "training"
var aim_direction := Vector3.FORWARD
var preview := Vector3.ZERO
var aim_distance := 0.0
var aim_height := 0.0
var aim_valid := false
var training_target := Vector3.ZERO
var target_hits := 0
var next_target_pending := false
var route_distance := MISSION_DISTANCE
var phase_name := ""
var quiet_left := 0.0
var phase_index := 0
var message := ""
var message_left := 0.0
var _last_snapshot: Dictionary = {}
var _ground: MeshInstance3D
var _target_label: Label3D
var _paused := false
var _check_run := false
var _resume_state := "play"
var _review_active := false
var tutorial_stage := 0
var material_practiced := false
var incoming_wave: Dictionary = {}

func _ready() -> void:
	get_window().title = "和师父一起跳！ · 瞬移训练"
	defs = LevelData.actor_defs()
	defs["xiaohei"]["range"] = MAX_HOP
	defs["xiaohei"]["stamina_max"] = MAX_HOP
	defs["xiaohei"]["stamina_regen"] = MAX_HOP / LevelData.STAMINA_REFILL_SECONDS
	_build_environment()
	_build_actors()
	_build_sfx()
	_build_ui()
	_apply_theme(0, false)
	rig.distance = 155.0
	rig.pitch = 0.70
	for a in actors:
		a.jumped.connect(_on_course_jump)
		a._halo.rotation = Vector3.ZERO
		a._sprite.pixel_size = 0.019
	start_course("training")
	if initial_mode == "menu":
		show_menu()
	else:
		start_course(initial_mode)
	_emit_presentation()
	_run_cli()

func _build_environment() -> void:
	super._build_environment()
	for child in get_children():
		if child is MeshInstance3D and child.material_override == _ground_mat:
			_ground = child
			_ground_mat.shader = preload("res://shaders/course_ground.gdshader")
			break

func _build_actors() -> void:
	super._build_actors()
	remove_child(wave)
	wave.queue_free()
	wave = COURSE_WAVE.new()
	wave.name = "CourseWaveField"
	add_child(wave)
	_exit_node.visible = false

func _build_goal() -> Node3D:
	var target := Node3D.new()
	var ring := _ring_mesh(TARGET_RADIUS, Color(1.0, 0.82, 0.35))
	(ring.material_override as StandardMaterial3D).no_depth_test = true
	ring.rotation = Vector3.ZERO
	ring.position.y = 0.15
	target.add_child(ring)
	_target_label = Label3D.new()
	_target_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_target_label.font = load("res://assets/fonts/cn.woff2")
	_target_label.font_size = 64
	_target_label.pixel_size = 0.06
	_target_label.position.y = 10.0
	_target_label.no_depth_test = true
	_target_label.modulate = Color(1.0, 0.86, 0.48)
	_target_label.render_priority = 20
	_target_label.outline_render_priority = 19
	_target_label.outline_size = 6
	target.add_child(_target_label)
	return target

func _make_aim_marker(col: Color) -> MeshInstance3D:
	var marker := super._make_aim_marker(col)
	marker.rotation = Vector3.ZERO
	(marker.material_override as StandardMaterial3D).no_depth_test = true
	return marker

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = COURSE_HUD.new()
	hud.game = self
	var th := Theme.new()
	th.default_font = load("res://assets/fonts/cn.woff2")
	th.default_font_size = 18
	hud.theme = th
	layer.add_child(hud)
	presentation_changed.connect(hud.present)

func start_course(which: String) -> void:
	_clear_preview()
	course_mode = which if which in ["training", "single", "five", "mission"] else "training"
	state = "play"
	_paused = false
	phase_index = 0
	quiet_left = 0.0
	rescue_grace = 0.0
	world_time = 0.0
	elapsed = 0.0
	lose_reason = ""
	win_info = ""
	target_hits = 0
	tutorial_stage = 0
	material_practiced = false
	incoming_wave = {}
	next_target_pending = false
	aim_direction = Vector3.FORWARD
	message = "鼠标选择落点，左键点击直接瞬移"
	message_left = 5.0
	route_distance = MISSION_DISTANCE if course_mode == "mission" else PRACTICE_DISTANCE
	var spawn := Vector3(0, 0, 65) if course_mode == "training" else Vector3.ZERO
	level = {"spawn": spawn, "goal": Vector3(0, 0, -route_distance), "exit": Vector3.ZERO}
	for a in actors:
		a.reset_to(spawn)
	fill_mat = LevelData.stratum_at(spawn)
	aim_height = spawn.y
	_sync_team()
	if course_mode == "training":
		_set_waves(0)
		_enter_tutorial_stage(0)
	else:
		_set_waves(5 if course_mode == "five" else 1)
		_goal_node.position = level["goal"]
	_update_focus()
	rig.snap()
	_last_snapshot.clear()
	_emit_presentation()

func show_menu() -> void:
	_clear_preview()
	if state != "menu":
		_resume_state = state
	state = "menu"
	_paused = false
	_emit_presentation()

func resume_course() -> void:
	state = _resume_state
	_emit_presentation()

func _set_waves(count: int) -> void:
	var entries: Array = []
	var base := LevelData.bell_base()
	var practice_sources := [Vector3(65, 0, -45), Vector3(-90, -25, -175), Vector3(150, 30, -260), Vector3(-130, 45, -380), Vector3(80, -20, -520)]
	for i in range(count):
		var bell: Dictionary = base[i].duplicate(true)
		var offset: Vector3 = bell["pos"]
		bell["pos"] = Vector3(offset.x, offset.y, -route_distance + offset.z) if course_mode == "mission" else practice_sources[i]
		bell["phase"] = 0.0
		entries.append(bell)
	# The long route begins in an established field. Its clock depends only on
	# level data and elapsed time, never on the player's current location.
	var fixed_epoch := maxf(0.0, (MISSION_DISTANCE - 65.0) / LevelData.V_WAVE + elapsed) if course_mode == "mission" else 0.0
	(wave as COURSE_WAVE).configure(entries, team_pos(), 20.0, fixed_epoch)
	phase_name = "无波训练" if count == 0 else ("单波区" if count == 1 else "五波区")
	_apply_theme(theme_index, false)

func _new_training_target() -> void:
	var lengths := [28.0, 36.0, 32.0, 38.0, 34.0, 40.0, 35.0, 33.0]
	var turns := [-0.35, 0.28, -0.15, 0.38, -0.30, 0.10, 0.35, -0.20]
	var elevations := [0.0, 0.0, 10.0, -10.0, 14.0, -14.0, 0.0, 0.0]
	var direction := Vector3.FORWARD.rotated(Vector3.UP, turns[target_hits])
	var dy: float = elevations[target_hits]
	var flat_length := sqrt(pow(lengths[target_hits], 2) - dy * dy)
	training_target = team_pos() + direction * flat_length + Vector3.UP * dy
	if target_hits == 6:
		training_target = team_pos() + Vector3.FORWARD * 35.0
	_goal_node.position = training_target
	next_target_pending = false

func _height_unlocked() -> bool:
	return course_mode != "training" or tutorial_stage >= 1

func _material_unlocked() -> bool:
	return course_mode != "training" or tutorial_stage >= 2

func _enter_tutorial_stage(stage: int) -> void:
	_clear_preview()
	tutorial_stage = stage
	aim_direction = Vector3.FORWARD
	# Each lesson is a separate safe training bay, not a free movement action.
	var spawn := Vector3(0, 0, -90) if stage == 2 else Vector3(0, 0, 65)
	var jump_count: int = leader().jumps
	for actor in actors:
		actor.reset_to(spawn)
		actor.jumps = jump_count
	fill_mat = LevelData.stratum_at(spawn)
	aim_height = spawn.y
	_sync_team()
	_new_training_target()
	_update_focus()
	rig.snap()
	_notify(["第 1 步：鼠标移到金圈，左键点击瞬移", "第 2 步：直接点击高处和低处的金圈", "第 3 步：进入岩界训练区，学习按 B 换材料"][stage], 5.0)

func _tutorial_copy() -> Dictionary:
	if tutorial_stage == 0:
		return {"title": "第 1 步 / 3 · 点击瞬移", "task": "鼠标移到金圈，确认绿色落点，再点击左键直接瞬移。不用按住。", "keys": "移动鼠标 选择落点　左键 点击瞬移", "done": "%d / 2 个水平目标" % mini(target_hits, 2)}
	if tutorial_stage == 1:
		return {"title": "第 2 步 / 3 · 立体落点", "task": "直接点击悬空或低处的金圈，落点会对齐其高度。空白处可用滚轮调整瞄准高度。", "keys": "鼠标 指向金圈　左键 点击瞬移　滚轮 调空白处落点高度", "done": "%d / 4 个高度目标" % clampi(target_hits - 2, 0, 4)}
	return {"title": "第 3 步 / 3 · 材料与回填", "task": "红岩区用红材料。点击金圈进入蓝岩区后，按 B 换蓝材料再跳。", "keys": "红地面 → 红材料　蓝地面 → 蓝材料　B 切换", "done": "%d / 2 个岩界目标" % clampi(target_hits - 6, 0, 2)}

func _on_course_jump(_from: Vector3, to: Vector3, _distance: float) -> void:
	if course_mode != "training" or next_target_pending:
		return
	if to.distance_to(training_target) <= TARGET_RADIUS:
		target_hits += 1
		next_target_pending = true
		_notify("命中目标！等待准备完成后继续", 2.0)
	else:
		_notify("距目标还差 %.1f 米，恢复体力后再调整" % to.distance_to(training_target), 2.5)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: start_course("training")
			KEY_2: start_course("single")
			KEY_3: start_course("five")
			KEY_4: start_course("mission")
			KEY_ESCAPE:
				if state == "menu":
					resume_course()
				else:
					show_menu()
			KEY_R: start_course(course_mode)
			KEY_B:
				if state == "play" and not _paused and _material_unlocked():
					_swap_fill()
					_repair_matching_sites()
					if course_mode == "training" and fill_mat == LevelData.FILL_BLUE and fill_mat == LevelData.stratum_at(team_pos()):
						material_practiced = true
			KEY_T: toggle_theme()
			KEY_G: toggle_sfx()
			KEY_ENTER, KEY_KP_ENTER:
				if state == "menu":
					start_course("training")
				elif state == "lose" or state == "win":
					start_course(course_mode)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_click_teleport(event.position)

func _input(event: InputEvent) -> void:
	# Consume the wheel before CameraRig can also treat it as camera zoom.
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and state == "play":
		if not _paused and _height_unlocked() and not hud.blocks_world_click(event.position):
			var delta := 5.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -5.0
			aim_height = clampf(aim_height + delta, LevelData.AIRCLAMP_Y.x, LevelData.AIRCLAMP_Y.y)
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if _review_active:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_preview()
		_paused = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_paused = false



func _click_teleport(mouse_position: Vector2) -> bool:
	if state != "play" or _paused or hud.blocks_world_click(mouse_position):
		return false
	_update_aim(mouse_position)
	if not aim_valid:
		return false
	var a := leader()
	if not a.can_jump():
		_notify("下一跳还需准备 %.1f 秒" % a.backfill if a.backfill > 0.0 else "体力不足，请稍等恢复", 1.5)
		return false
	if not a.can_afford(aim_distance):
		_notify("体力不足：落点 %.1f 米，当前可跳 %.1f 米" % [aim_distance, a.stamina_budget()], 1.8)
		return false
	if a.try_teleport(preview, fill_mat):
		aim_height = a.position.y
		_play_sfx("jump")
		_sync_team()
		return true
	return false

func _clear_preview() -> void:
	aim_valid = false
	aim_distance = 0.0

func _update_aim(mouse_position: Vector2 = Vector2.INF) -> void:
	_clear_preview()
	if state != "play" or _paused:
		return
	var mouse := get_viewport().get_mouse_position() if mouse_position == Vector2.INF else mouse_position
	if hud.blocks_world_click(mouse):
		return
	var a := leader()
	var camera := rig.cam()
	var origin := camera.project_ray_origin(mouse)
	var ray := camera.project_ray_normal(mouse)
	var landing := a.position
	var snapped_target := false
	if course_mode == "training" and not next_target_pending:
		var along := (training_target - origin).dot(ray)
		if along > 0.0 and (origin + ray * along).distance_to(training_target) <= TARGET_RADIUS + 1.0:
			landing = training_target
			snapped_target = true
	if not snapped_target:
		if absf(ray.y) < 0.0001:
			return
		var depth := (aim_height - origin.y) / ray.y
		if depth <= 0.0:
			return
		landing = origin + ray * depth
	var offset := landing - a.position
	if offset.length() < 0.5:
		return
	aim_direction = offset.normalized()
	preview = _clamp_world(_bounded_landing(a.position, aim_direction, minf(MAX_HOP, offset.length())))
	aim_distance = a.position.distance_to(preview)
	aim_valid = aim_distance >= 0.5

func _bounded_landing(origin: Vector3, direction: Vector3, distance: float) -> Vector3:
	var limit := minf(MAX_HOP, distance)
	var landing := origin + direction.normalized() * limit
	# Vector3 stores float32 components. At kilometre coordinates rounding can put
	# a nominal 50m target just outside Actor's strict range check.
	if origin.distance_to(landing) > limit:
		landing = origin + direction.normalized() * maxf(0.0, limit - 0.003)
	return landing

func _repair_matching_sites() -> void:
	# Materials fill matching holes automatically, without a return trip, F key or extra cost.
	for site in leader().sites:
		if bool(site.get("wrong", false)) and str(site["band"]) == fill_mat:
			site["wrong"] = false
			site["fill"] = fill_mat
			site["left"] = LevelData.FILL_TAU

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	if state == "play" and not _paused:
		elapsed += dt
		world_time += dt
		_repair_matching_sites()
		for a in actors:
			a.tick(dt)
		_animate_course_team(dt)
		_sync_team()
		_update_mission_phase(dt)
		wave.focus = team_pos()
		wave.advance(dt)
		_update_aim()
		_check_course_rules()
		if course_mode == "training" and next_target_pending and state == "play" and leader().sites.is_empty():
			if target_hits >= TRAINING_HITS:
				if material_practiced:
					state = "win"
					win_info = "三步训练完成：鼠标点选、立体落点、材料与回填"
					_play_sfx("win")
				else:
					_notify("最后一步：按 B 切换到匹配的蓝带材料", 2.0)
			elif target_hits >= 6 and tutorial_stage < 2:
				_enter_tutorial_stage(2)
			elif target_hits >= 2 and tutorial_stage < 1:
				_enter_tutorial_stage(1)
			else:
				_new_training_target()
	if state != "play":
		_clear_preview()
	if message_left > 0.0:
		message_left -= dt
	_update_focus()
	rig.update_follow(dt)
	_update_ground()
	_update_course_visuals()
	_emit_presentation()

func _update_ground() -> void:
	if _ground != null:
		_ground.position = Vector3(team_pos().x, team_pos().y - 0.35, team_pos().z)
		_ground_mat.set_shader_parameter("focus_xz", Vector2(team_pos().x, team_pos().z))
		_ground_mat.set_shader_parameter("rock_switch_z", LevelData.rock_switch_z())



func _animate_course_team(dt: float) -> void:
	var actor := leader()
	actor.animate_follow(dt)
	var partner := follower()
	if partner != null:
		partner.animate_follow(dt)

func _clamp_world(p: Vector3) -> Vector3:
	var minimum_z := -95.0 if course_mode == "training" and tutorial_stage < 2 else -MISSION_DISTANCE - 150.0
	return Vector3(clampf(p.x, -720.0, 720.0), clampf(p.y, LevelData.AIRCLAMP_Y.x, LevelData.AIRCLAMP_Y.y), clampf(p.z, minimum_z, 500.0))

func _update_mission_phase(dt: float) -> void:
	if course_mode != "mission":
		return
	if phase_index == 0 and -team_pos().z >= FIVE_WAVE_AT:
		phase_index = 1
		quiet_left = QUIET_SECONDS
		_set_waves(0)
		phase_name = "无波间歇"
		_notify("球波暂歇 · 6 秒后五波启动", 4.0)
	elif phase_index == 1:
		quiet_left = maxf(0.0, quiet_left - dt)
		if quiet_left <= 0.0:
			phase_index = 2
			_set_waves(5)
			_notify("五波区启动 · 留意交叉波与旧洞", 4.0)

func _check_course_rules() -> void:
	var a := leader()
	var hit := wave.sample(team_pos())
	if float(hit["gap"]) <= LevelData.TOL_SAFE:
		_clear_preview()
		_drop(a, "被 %s 球波扫中，下次提前判断落点" % wave.clock_label(int(hit["clock"])))
		return
	for site in a.sites:
		var sample := wave.sample(site["pos"])
		if float(sample["gap"]) <= LevelData.TOL_SAFE:
			_clear_preview()
			_drop(a, "材料不匹配，旧洞未能回填" if site.get("wrong", false) else "旧洞回填完成前被球波扫中，需要更早离开")
			return
	if course_mode != "training" and team_pos().distance_to(level["goal"]) <= LevelData.RESCUE_RADIUS:
		state = "win"
		win_info = "抵达终点 · %d 跳 · %.1f 秒" % [a.jumps, elapsed]
		_play_sfx("win")

func _update_course_visuals() -> void:
	var a := leader()
	incoming_wave = _nearest_incoming_wave()
	# Actor's legacy teleport pulse resembles a wave emitted by the player.
	for actor in actors:
		actor._pulse.visible = false
		actor._pulse_t = -1.0
	for i in range(_aims.size()):
		_aims[i].visible = i == 0 and aim_valid and state == "play"
	if aim_valid:
		var marker: MeshInstance3D = _aims[0]
		marker.position = preview
		var material: StandardMaterial3D = marker.material_override
		var risky := wave.window_gap(preview, LevelData.FILL_TAU) <= LevelData.TOL_SAFE or not a.can_afford(aim_distance) or not a.can_jump()
		var col := Color(1.0, 0.42, 0.24) if risky else Color(0.35, 0.96, 0.79)
		material.albedo_color = col
		material.emission = col
	_draw_overlay()
	if state == "play":
		if not incoming_wave.is_empty() and float(incoming_wave["seconds"]) <= 8.0:
			var center: Vector3 = incoming_wave["center"]
			var radial: Vector3 = (team_pos() - center).normalized()
			var tangent := (Vector3.UP - radial * radial.dot(Vector3.UP)).normalized()
			if tangent.length() > 0.1:
				var radius: float = incoming_wave["radius"]
				_overlay_im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, _overlay_mat)
				for k in range(17):
					var angle := lerpf(-18.0, 18.0, float(k) / 16.0) / maxf(radius, 1.0)
					_overlay_im.surface_set_color(Color(1.0, 0.82, 0.32, 1.0))
					_overlay_im.surface_add_vertex(center + radius * (radial * cos(angle) + tangent * sin(angle)))
				_overlay_im.surface_end()
		if aim_valid and _material_unlocked():
			var band_color := LevelData.fill_color(LevelData.stratum_at(preview))
			_ring(preview, 4.5, Color(band_color.r, band_color.g, band_color.b, 0.9), 48)
		if aim_valid:
			var line_end := preview
			_overlay_im.surface_begin(Mesh.PRIMITIVE_LINES, _overlay_mat)
			_overlay_im.surface_set_color(Color(0.5, 1.0, 0.88, 0.9))
			_overlay_im.surface_add_vertex(team_pos() + Vector3.UP * 0.3)
			_overlay_im.surface_add_vertex(line_end + Vector3.UP * 0.3)
			_overlay_im.surface_end()
	if course_mode == "training":
		_target_label.text = "目标 %d / 8\n落入金圈内" % mini(target_hits + 1, TRAINING_HITS)
	else:
		_target_label.text = "终点"
	# Screen-space tags retain a readable size at every camera zoom.
	_target_label.visible = false
	_goal_node.visible = state == "play" or state == "menu"

func _notify(text: String, seconds: float) -> void:
	message = text
	message_left = seconds

func _nearest_incoming_wave() -> Dictionary:
	var nearest: Dictionary = {}
	var best := INF
	for i in range(wave.clocks.size()):
		var center: Vector3 = wave.clocks[i]["pos"]
		var distance := team_pos().distance_to(center)
		if distance < 0.01:
			continue
		for radius in wave.radii(i):
			var gap := distance - radius
			if gap >= 0.0 and gap < best:
				best = gap
				nearest = {"id": wave.clocks[i]["id"], "center": center, "radius": radius, "gap": gap, "seconds": gap / LevelData.V_WAVE, "point": center + (team_pos() - center).normalized() * radius}
	return nearest

func _emit_presentation() -> void:
	if leader() == null:
		return
	var a := leader()
	var band := LevelData.stratum_at(team_pos())
	var landing_band := LevelData.stratum_at(preview) if aim_valid else band
	var warning := ""
	if aim_valid:
		if wave.window_gap(a.position, LevelData.FILL_TAU) <= LevelData.TOL_SAFE:
			warning = "旧洞危险：现在离开，回填期间可能被扫中"
		elif wave.window_gap(preview, LevelData.FILL_TAU) <= LevelData.TOL_SAFE:
			warning = "落点危险：未来 1 秒内可能被球波扫中"
		elif fill_mat != band:
			warning = "材料错误：按 B 换材料后再起跳"
	var lesson := _tutorial_copy()
	var instruction := "鼠标选择落点 · 左键点击直接瞬移"
	if course_mode == "training":
		instruction = lesson["task"]
		if tutorial_stage == 2 and band == LevelData.FILL_BLUE and fill_mat != band:
			instruction = "已进入蓝岩区 · 按 B 换成蓝材料，再点击下一圈"
	if a.unfilled_count() > 0:
		instruction = "旧洞材料不匹配 · 按 B 切换匹配材料，自动补洞"
	elif a.backfill > 0.0:
		instruction = "旧洞自动回填中 · 完成后才能准备下一跳" if _material_unlocked() else "命中后稍等 1 秒，再准备下一跳"
	var markers: Array = []
	if state == "play":
		if not incoming_wave.is_empty() and float(incoming_wave["seconds"]) <= 8.0:
			_append_marker(markers, incoming_wave["point"] + Vector3.UP * 18.0, "最近球波 %s · %.0f 米 · %.1f 秒后到达" % [incoming_wave["id"], incoming_wave["gap"], incoming_wave["seconds"]], Color(1.0, 0.85, 0.4))
		for source in wave.clocks:
			var source_pos: Vector3 = source["pos"]
			var source_distance := team_pos().distance_to(source_pos)
			var source_text := "固定波源 %s · 向外发波" % source["id"]
			var camera := rig.cam()
			var projected := camera.unproject_position(source_pos)
			var viewport_size := get_viewport().get_visible_rect().size
			if not camera.is_position_behind(source_pos) and projected.x > 40.0 and projected.x < viewport_size.x - 40.0 and projected.y > 190.0 and projected.y < viewport_size.y - 230.0:
				_append_marker(markers, source_pos, source_text, Color(0.6, 0.92, 1.0))
			elif source == wave.clocks[0]:
				var direction := (source_pos - team_pos()).normalized()
				_append_marker(markers, team_pos() + direction * 70.0, "固定波源 %s 方向 · %.0f 米" % [source["id"], source_distance], Color(0.6, 0.92, 1.0))
		if course_mode == "training" and not next_target_pending:
			var label := "目标 %d / 8 · 点击金圈" % (target_hits + 1)
			if _material_unlocked():
				label += " · " + _region_name(LevelData.stratum_at(training_target))
			_append_marker(markers, training_target, label, Color(1.0, 0.82, 0.35))
		elif course_mode != "training":
			var goal: Vector3 = level["goal"]
			var direction := (goal - team_pos()).normalized()
			_append_marker(markers, team_pos() + direction * 65.0, "终点方向 · 剩余 %d 米" % int(maxf(0.0, route_distance + team_pos().z)), Color(1.0, 0.82, 0.35))
		if _material_unlocked():
			_append_marker(markers, team_pos() + Vector3(28, 0, 0), "脚下%s · 本次用%s" % [_region_name(band), _material_name(band)], LevelData.fill_color(band).lightened(0.25))
			if aim_valid and course_mode != "training":
				_append_marker(markers, preview, "落点%s · 落地后用%s" % [_region_name(landing_band), _material_name(landing_band)], LevelData.fill_color(landing_band).lightened(0.25))
		for i in range(mini(4, a.sites.size())):
			var site: Dictionary = a.sites[i]
			var wrong := bool(site.get("wrong", false))
			var timer_text := "旧洞回填 %.1f 秒" if _material_unlocked() else "下一跳准备 %.1f 秒"
			_append_marker(markers, site["pos"], "材料错误 · 按 B 换材料" if wrong else timer_text % float(site["left"]), Color(1.0, 0.49, 0.32) if wrong else Color(0.6, 1.0, 0.85))
	var snapshot := {
		"screen": state, "mode": course_mode, "paused": _paused,
		"title": lesson["title"] if course_mode == "training" else {"single": "单波练习", "five": "五波练习", "mission": "最终闯关 · 16 公里"}.get(course_mode, "训练"),
		"tutorial_stage": tutorial_stage, "lesson_progress": lesson["done"],
		"height_unlocked": _height_unlocked(), "material_unlocked": _material_unlocked(),
		"controls": lesson["keys"] if course_mode == "training" else "鼠标 选择落点　左键 点击瞬移　滚轮 调瞄准高度\nB 换材料　中键 拖动视角　R 重来　Esc 菜单",
		"target_dy": snappedf(training_target.y - team_pos().y, 0.1),
		"phase": phase_name, "quiet": snappedf(quiet_left, 0.1),
		"progress": clampf(-team_pos().z / route_distance, 0.0, 1.0),
		"remaining": int(ceilf(maxf(0.0, route_distance + team_pos().z))),
		"target_distance": snappedf(team_pos().distance_to(training_target), 0.1),
		"hits": target_hits, "aim_valid": aim_valid,
		"distance": snappedf(aim_distance, 0.1),
		"stamina": snappedf(a.stamina_budget(), 0.1),
		"backfill": snappedf(a.backfill, 0.1), "hollow": a.unfilled_count(),
		"material": _material_name(fill_mat), "required": _material_name(band),
		"region": _region_name(band), "landing_region": _region_name(landing_band),
		"material_color": LevelData.fill_color(fill_mat), "region_color": LevelData.fill_color(band),
		"matching": fill_mat == band, "warning": warning,
		"instruction": instruction, "jumps": a.jumps,
		"height": snappedf(team_pos().y, 0.1),
		"aim_height": snappedf(aim_height, 0.1),
		"landing_height": snappedf(preview.y, 0.1),
		"message": message if message_left > 0.0 else "",
		"result": lose_reason if state == "lose" else win_info,
		"markers": markers,
		"source_hint": "无球波 · 当前只练习操作" if wave.clocks.is_empty() else "完整三维球面从固定波源向外扩散 · 可从上下空隙瞬移",
	}
	if snapshot != _last_snapshot:
		_last_snapshot = snapshot
		presentation_changed.emit(snapshot)

func _region_name(band: String) -> String:
	return "蓝岩区" if band == LevelData.FILL_BLUE else "红岩区"

func _material_name(band: String) -> String:
	return "蓝材料" if band == LevelData.FILL_BLUE else "红材料"

func _append_marker(markers: Array, pos: Vector3, text: String, color: Color) -> void:
	var camera := rig.cam()
	if camera.is_position_behind(pos):
		return
	var screen := camera.unproject_position(pos + Vector3.UP * 5.0)
	var viewport_size := get_viewport().get_visible_rect().size
	if screen.x < 24.0 or screen.x > viewport_size.x - 24.0 or screen.y < 175.0 or screen.y > viewport_size.y - 235.0:
		return
	markers.append({"pos": screen.snapped(Vector2.ONE), "text": text, "color": color})

func _run_cli() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		return
	var capture := ""
	var frames := 60
	var review_dir := ""
	for arg in args:
		if arg.begins_with("--course="):
			start_course(arg.substr(9))
		elif arg.begins_with("--shot="):
			capture = arg.substr(7)
		elif arg.begins_with("--frames="):
			frames = int(arg.substr(9))
		elif arg == "--check":
			_check_run = true
		elif arg.begins_with("--review="):
			review_dir = arg.substr(9)
	if not review_dir.is_empty():
		await get_tree().process_frame
		await _capture_review(review_dir)
		return
	if _check_run:
		await get_tree().process_frame
		await _run_checks()
		return
	if capture.is_empty():
		return
	for i in range(frames):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(capture)
	print("COURSE_CAPTURE ", capture)
	get_tree().quit()

func _run_checks() -> void:
	# Implemented in the separate runner to exercise actual Actor signals and UI input.
	var runner = load("res://scripts/course_checks.gd").new()
	var result: int = await runner.run(self)
	runner = null
	await get_tree().process_frame
	get_tree().quit(result)

func _capture_review(directory: String) -> void:
	_review_active = true
	_paused = false
	set_process(false)
	show_menu()
	await _save_review_frame(directory.path_join("menu.png"))
	start_course("training")
	await _save_review_frame(directory.path_join("training.png"))
	_update_aim(rig.cam().unproject_position(training_target))
	await _save_review_frame(directory.path_join("aim.png"))
	_click_teleport(rig.cam().unproject_position(training_target))
	_process(0.05)
	rig.snap()
	await _save_review_frame(directory.path_join("backfill.png"))
	target_hits = 2
	_enter_tutorial_stage(1)
	_update_aim(rig.cam().unproject_position(training_target))
	await _save_review_frame(directory.path_join("height_lesson.png"))
	target_hits = 6
	_enter_tutorial_stage(2)
	await _save_review_frame(directory.path_join("material_lesson.png"))
	_click_teleport(rig.cam().unproject_position(training_target))
	for i in range(22):
		_process(0.05)
	rig.snap()
	await _save_review_frame(directory.path_join("material.png"))
	start_course("single")
	for i in range(60):
		_process(0.05)
	await _save_review_frame(directory.path_join("single_source.png"))
	leader().try_teleport(Vector3(-35, 0, -15), fill_mat)
	_sync_team()
	_update_focus()
	rig.snap()
	await _save_review_frame(directory.path_join("single_source_after_jump.png"))
	start_course("five")
	for i in range(120):
		_process(0.05)
	await _save_review_frame(directory.path_join("five_spheres.png"))
	start_course("mission")
	leader().position.z = -FIVE_WAVE_AT
	_sync_team()
	_update_focus()
	rig.snap()
	_update_mission_phase(0.05)
	_update_mission_phase(QUIET_SECONDS + 0.01)
	wave.advance(14.0)
	await _save_review_frame(directory.path_join("mission_spheres.png"))
	print("COURSE_REVIEW ", directory)
	get_tree().quit()

func _save_review_frame(path: String) -> void:
	_update_ground()
	_update_course_visuals()
	_emit_presentation()
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var result := get_viewport().get_texture().get_image().save_png(path)
	if result != OK:
		push_error("Could not save review frame: " + path)
