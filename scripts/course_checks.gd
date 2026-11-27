extends RefCounted

var checks := 0
var failures: Array[String] = []
var viewport: Viewport

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("COURSE_CHECK_FAILED: " + label)

func step(game: Node, seconds: float) -> void:
	for i in range(int(ceilf(seconds / 0.05))):
		game._process(0.05)

func button(position: Vector2, pressed: bool, which := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.button_index = which
	event.pressed = pressed
	# Projected points are viewport-local; avoid a second window stretch transform.
	viewport.push_input(event, true)

func key(code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func run(game: Node) -> int:
	viewport = game.get_viewport()
	game.set_process(false)
	game.sfx_on = false
	game.start_course("training")
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	var actor = game.leader()
	var origin: Vector3 = actor.position
	var point: Vector2 = game.rig.cam().unproject_position(game.training_target)
	game._update_aim(point)
	expect(game.aim_valid and game.preview.distance_to(game.training_target) < 0.01, "hover previews the actual clicked target")
	expect(actor.position == origin, "hovering alone never moves the player")
	button(point, true)
	expect(actor.jumps == 1 and game.target_hits == 1, "left button press immediately teleports and hits target")
	expect(actor.sites.size() == 1 and actor.backfill > 0.9, "single click retains cavity creation and 1s lockout")
	var position_after_click: Vector3 = actor.position
	var budget: float = actor.stamina
	button(point, true)
	expect(actor.jumps == 1 and actor.stamina == budget, "click during backfill is rejected without charging or cost")
	step(game, 1.1)
	expect(actor.jumps == 1, "holding the mouse does not auto-repeat teleport")
	button(point, false)
	expect(actor.position == position_after_click and actor.jumps == 1, "mouse release does not perform a second teleport")
	expect(actor.sites.is_empty(), "matching material still automatically fills the cavity")
	game.start_course("training")
	origin = actor.position
	for code in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_CTRL]:
		key(code)
		step(game, 0.1)
		key(code, false)
	expect(actor.position == origin and actor.jumps == 0, "removed keyboard aiming and charging cannot move the player")
	button(Vector2(30, 40), true)
	button(Vector2(30, 40), false)
	button(Vector2(700, 810), true)
	button(Vector2(700, 810), false)
	expect(actor.jumps == 0, "clicking HUD panels never teleports into the world behind them")
	button(Vector2(800, 450), true, MOUSE_BUTTON_WHEEL_UP)
	expect(game.aim_height == 0.0 and actor.position == origin, "height wheel stays locked in first lesson")
	key(KEY_B)
	key(KEY_B, false)
	expect(game.fill_mat == LevelData.FILL_RED, "materials remain locked before their lesson")
	game.start_course("training")
	for i in range(8):
		var target: Vector3 = game.training_target
		game._update_aim(game.rig.cam().unproject_position(target))
		expect(game.preview.distance_to(target) < 0.02, "3D mouse picking previews target %d at correct height" % (i + 1))
		if i == 6:
			game._emit_presentation()
			expect(game._last_snapshot["region"] == "红岩区" and game._last_snapshot["landing_region"] == "蓝岩区" and game._last_snapshot["required"] == "红材料", "material hint follows red departure ground while preview marks blue destination")
		if game.fill_mat != LevelData.stratum_at(game.team_pos()):
			key(KEY_B)
			key(KEY_B, false)
		var pointer: Vector2 = game.rig.cam().unproject_position(target)
		button(pointer, true)
		button(pointer, false)
		expect(game.target_hits == i + 1, "mouse click completes target %d" % (i + 1))
		step(game, 3.05)
		if i == 1:
			expect(game.tutorial_stage == 1 and game._height_unlocked(), "two clicks unlock 3D target lesson")
			button(Vector2(800, 450), true, MOUSE_BUTTON_WHEEL_UP)
			expect(game.aim_height == game.team_pos().y + 5.0, "wheel adjusts empty-space aim height without moving player")
			game.aim_height = game.team_pos().y
		if i == 5:
			expect(game.tutorial_stage == 2 and game._material_unlocked(), "3D targets unlock material lesson")
		if i == 6:
			expect(game.fill_mat == LevelData.FILL_RED and LevelData.stratum_at(game.team_pos()) == LevelData.FILL_BLUE, "crossing keeps departure material until player switches for next jump")
			expect(game._last_snapshot["required"] == "蓝材料" and not game._last_snapshot["matching"], "after landing on blue ground the HUD explicitly requests blue material")
	expect(game.state == "win" and game.material_practiced, "all eight targets and material practice complete with mouse clicks")
	game.start_course("training")
	game.target_hits = 6
	game._enter_tutorial_stage(2)
	game._click_teleport(game.rig.cam().unproject_position(game.training_target))
	step(game, 3.05)
	game._click_teleport(game.rig.cam().unproject_position(game.training_target))
	expect(actor.unfilled_count() == 1, "jumping from blue ground with red material leaves a wrong-material hole")
	var before_repair: Vector3 = actor.position
	var before_budget: float = actor.stamina
	key(KEY_B)
	key(KEY_B, false)
	expect(actor.position == before_repair and actor.stamina == before_budget and actor.unfilled_count() == 0, "matching blue material automatically repairs old hole without a return trip or cost")
	step(game, 1.05)
	expect(actor.sites.is_empty(), "switched material completes the original one-second fill timer")
	game.start_course("single")
	origin = actor.position
	var far := origin + Vector3.RIGHT * 90.0
	game._update_aim(game.rig.cam().unproject_position(far))
	expect(game.aim_distance <= 50.0 and game.aim_distance > 49.99, "out-of-range pointer previews the actual 50m edge")
	actor.stamina = 5.0
	var near := origin + Vector3.RIGHT * 20.0
	button(game.rig.cam().unproject_position(near), true)
	button(game.rig.cam().unproject_position(near), false)
	expect(actor.position == origin and actor.stamina == 5.0, "unaffordable click is rejected without movement or cost")
	game._notification(game.NOTIFICATION_APPLICATION_FOCUS_OUT)
	button(game.rig.cam().unproject_position(near), true)
	button(game.rig.cam().unproject_position(near), false)
	expect(actor.position == origin, "clicking while unfocused cannot trigger teleport")
	game._notification(game.NOTIFICATION_APPLICATION_FOCUS_IN)
	game.show_menu()
	var t: float = game.wave.t
	step(game, 1.0)
	expect(game.wave.t == t, "menu still freezes the waves")
	game.start_course("mission")
	expect(game.route_distance == 16000.0 and game.wave.clocks.size() == 1, "mission remains 16km and begins with one wave source")
	actor.position.z = -game.FIVE_WAVE_AT
	game._update_mission_phase(0.05)
	expect(game.wave.clocks.is_empty(), "mission clears waves at configured threshold")
	game._update_mission_phase(game.QUIET_SECONDS + 0.1)
	expect(game.wave.clocks.size() == 5, "quiet period still transitions to five sources")
	game.start_course("single")
	var fixed_center: Vector3 = game.wave.clocks[0]["pos"]
	var radii_before: PackedFloat32Array = game.wave._radii_of(0, 3.0)
	var immutable_specs: Array = []
	for clock in game.wave.clocks:
		immutable_specs.append({"id": clock["id"], "name": clock["name"], "stratum": clock["stratum"], "pos": clock["pos"], "phase": clock["phase"], "color": clock["color"]})
	game.wave.configure(immutable_specs, Vector3(300, 60, 400), 20.0, 0.0)
	expect(game.wave._radii_of(0, 3.0) == radii_before and game.wave.clocks[0]["pos"] == fixed_center, "configuring another viewer position cannot move source or reseed its clock")
	var radius_4: PackedFloat32Array = game.wave._radii_of(0, 4.0)
	expect(is_equal_approx(radius_4[0] - radii_before[0], 10.0), "fixed source wave expands outward at 10m/s")
	expect(actor.try_teleport(actor.position + Vector3.LEFT * 20.0, game.fill_mat), "player can teleport independently of the wave source")
	game._sync_team()
	game._update_course_visuals()
	expect(game.wave.clocks[0]["pos"] == fixed_center and game.wave.clocks[0]["body"].global_position == fixed_center, "teleport never moves the real emitter or its model")
	expect(not actor._pulse.visible, "teleport no longer emits a player-centered expanding pulse")
	game.wave.focus = actor.position
	expect(game.wave._radii_of(0, 3.0) == radii_before, "moving the wave rendering focus cannot change physical shell radii")
	game.start_course("single")
	var center: Vector3 = game.wave.clocks[0]["pos"]
	game.wave.advance(3.0)
	var radii: PackedFloat32Array = game.wave._radii_of(0, game.wave.t)
	var incoming: Dictionary = game._nearest_incoming_wave()
	var hit_point: Vector3 = incoming["point"]
	expect(absf(hit_point.distance_to(center) - float(incoming["radius"])) < 0.01 and absf(hit_point.distance_to(game.team_pos()) - float(incoming["gap"])) < 0.01, "nearest-wave locator lies on the real sphere and reports its actual spatial distance")
	expect(float(game.wave.gap_at(center + Vector3.UP * 30.0, game.wave.t)["gap"]) < 0.01, "upper pole is part of the physical 3D wave")
	expect(float(game.wave.gap_at(center + Vector3.DOWN * 30.0, game.wave.t)["gap"]) < 0.01, "lower pole is part of the physical 3D wave")
	var flat_point := center + Vector3(20, 0, 0)
	var raised_point := center + Vector3(20, sqrt(500.0), 0)
	expect(float(game.wave.gap_at(flat_point, game.wave.t)["gap"]) > 9.9 and float(game.wave.gap_at(raised_point, game.wave.t)["gap"]) < 0.01, "identical horizontal positions can be safe or hit depending on jump height")
	expect(game.wave._ring_im.get_surface_count() == 0, "wave renderer no longer substitutes ground circles or height bands")
	var active_shells := 0
	for shell in game.wave._shell_pool[0]:
		if shell.visible:
			active_shells += 1
			var material: ShaderMaterial = shell.material_override
			expect(material.get_shader_parameter("wave_center") == center and float(material.get_shader_parameter("wave_radius")) == 30.0, "complete sphere render uses the same fixed center and radius as collision")
	expect(active_shells == 1, "single emitted wave has a visible complete sphere")
	var on_shell := center + Vector3(0, 0, radii[-1])
	actor.sites.append({"pos": on_shell, "left": 0.5, "wrong": false, "fill": "red", "band": "red"})
	game._check_course_rules()
	expect(game.state == "lose" and game.lose_reason.contains("旧洞"), "old cavity contact still loses the team")
	game.start_course("single")
	game.wave.advance(3.0)
	actor.position = on_shell
	game._check_course_rules()
	expect(game.state == "lose" and not actor.alive, "player contact still loses the team")
	game.start_course("single")
	game.wave.advance(23.0)
	var between := game.wave.clocks[0]["pos"] as Vector3
	between += Vector3.UP * 130.0
	expect(float(game.wave.gap_at(between, game.wave.t)["gap"]) > 99.9, "there is a real vertical safe gap between concentric 3D wave shells")
	print("COURSE_CHECKS ", checks, " checks; failures=", failures.size())
	return 0 if failures.is_empty() else 1
