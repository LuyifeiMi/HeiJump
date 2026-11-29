extends SceneTree

const Course := preload("res://game/course.gd")
var field
var failures := 0
var total := 0
var shot_dir := OS.get_environment("HEIJUMP_SHOTS")

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	total += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func click(point: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		root.push_input(event,true)

func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)

func wheel(levels: int, position: Vector2, factor: float=1., pressed: bool=true) -> void:
	for i in absi(levels):
		var e := InputEventMouseButton.new()
		e.position = position
		e.button_index = MOUSE_BUTTON_WHEEL_UP if levels>0 else MOUSE_BUTTON_WHEEL_DOWN
		e.factor = factor
		e.pressed = pressed
		root.push_input(e,true)

func capture(label: String) -> void:
	if shot_dir.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img != null and img.save_png(shot_dir.path_join(label+".png")) == OK,"render "+label)

func replay(mode: int, route: Array) -> void:
	field.menu()
	key(KEY_1 + mode)
	var m = field.model
	var frame := 0
	for row in route:
		while frame < int(row[3]) and m.state == "play":
			field._physics_process(1./60.)
			frame += 1
		if m.state != "play":
			break
		if m.band(m.player) != m.material:
			key(KEY_B)
		var dest := Vector3(row[0],row[1],row[2])
		if m.player.distance_to(dest)<0.08:
			continue
		field.update_camera(0.,true)
		var screen: Vector2 = field.view_pos(dest)
		var levels := roundi((dest.y-field.aiming_y)/Course.HEIGHT_STEP)
		wheel(levels,screen)
		click(screen)
		if m.player.distance_to(dest) > 0.16:
			printerr("route ",mode," input failed at frame ",frame," on ",dest," got ",m.player," / ",m.note," screen ",screen)
			break
	check(m.state=="won","mouse replay reaches destination: "+str(mode)+" "+m.reason)
	print("ROUTE ",mode,"  jumps=",m.jumps,"  simulated_seconds=",m.time,"  state=",m.state)

func run() -> void:
	field = load("res://game/field.tscn").instantiate()
	root.add_child(field)
	await process_frame
	field.set_physics_process(false)
	check(field.model.state == "menu","default entry")
	await capture("menu")
	click(field.overlay.MENU_STUDY.get_center())
	var study = field.study
	check(study.active and not study.playing and is_equal_approx(study.radius(),40.),"menu opens frozen 50 m shell, +30 m slice at 40 m")
	check(field.view_pos(Vector3.ZERO).distance_to(study.LEFT_CENTER)<0.05,"source aligns with the cutaway")
	check(is_equal_approx(study.sample_distance(),50.),"default sample is on that wavefront")
	await capture("wave-at-30m")
	wheel(1,study.MAP_CENTER)
	wheel(1,study.MAP_CENTER,1.,false)
	check(study.height==31. and study.time==5.,"one detent advances a single metre; release and timeline are independent")
	wheel(-3,study.MAP_CENTER,0.25)
	check(study.height==31.,"a partial scroll is not a full detent")
	wheel(-1,study.MAP_CENTER,0.25)
	check(study.height==30.,"four quarter events are one downward metre")
	wheel(1,study.MAP_CENTER,0.6)
	wheel(-1,study.MAP_CENTER,0.6)
	check(study.height==30. and field.wheel_remainder==0.,"opposite partial scrolls cancel")
	wheel(1,study.MAP_CENTER,2.)
	check(study.height==32.,"coalesced detents use their reported distance")
	wheel(-1,study.MAP_CENTER,0.)
	check(study.height==31.,"ordinary wheel fallback")
	wheel(1,study.MAP_CENTER,0.75)
	click(study.preset_rect(1).get_center())
	wheel(1,study.MAP_CENTER,0.25)
	check(study.height==-30.,"preset clears prior fine-scroll remainder")
	check(study.height==-30. and study.radius()==40.,"symmetric upper and lower slice")
	click(study.preset_rect(2).get_center())
	check(study.radius()==50. and study.sample_distance()==40.,"same horizontal point, central layer wave has passed")
	click(study.preset_rect(4).get_center())
	check(study.radius()<0. and study.sample_distance()>50.,"higher plane is unreached")
	await capture("wave-above-shell")
	wheel(20,study.MAP_CENTER)
	wheel(1,study.MAP_CENTER,0.75)
	wheel(-1,study.MAP_CENTER)
	check(study.height==79.,"upper limit does not absorb the first reverse notch")
	wheel(-29,study.MAP_CENTER)
	check(study.height==50. and study.radius()==0.,"wheel reaches tangent point")
	click(study.preset_rect(3).get_center())
	for sec in [2,3,5,7]:
		click(Vector2(lerpf(study.TRACK.position.x,study.TRACK.end.x,sec/8.),study.TRACK.get_center().y))
		var expected: float = {2:-1.,3:0.,5:40.,7:sqrt(4000.)}[sec]
		check(is_equal_approx(study.time,sec) and is_equal_approx(study.radius(),expected),"actual timeline controls at second "+str(sec))
	click(study.MAP_CENTER + Vector2(0,30)*study.SCALE)
	check(study.sample.distance_to(Vector2(0,30))<0.05,"choose a new world point on radar")
	click(study.RESTART.get_center())
	check(study.playing and study.time==0.,"restart at emission")
	field._physics_process(3.)
	check(study.radius()==0.,"playing reaches first contact after three seconds")
	key(KEY_SPACE)
	field._physics_process(1.)
	check(not study.playing and study.time==3.,"freeze demo without time drift")
	key(KEY_ESCAPE)
	check(not study.active and field.model.state=="menu","exit to same menu")
	click(field.overlay.menu_rect(0).get_center())
	check(field.model.mode == 0 and field.model.state == "play","click training from menu")
	await capture("training")
	for i in 8:
		var m = field.model
		if i in [3,4]:
			key(KEY_TAB)
		if i == 7:
			check(m.band(m.player)==1 and m.material==0,"entered blue rock by jumping from red")
			key(KEY_B)
		var screen: Vector2 = field.view_pos(m.target)
		check(field.overlay.in_field(screen),"target visible "+str(i))
		if m.height_lesson():
			if i==2:
				var frame_before: Transform3D = field.cam.transform
				var position_before: Vector3 = m.player
				click(field.overlay.LESSON_STUDY.get_center())
				check(study.active,"height tutorial opens wave comparison")
				click(study.EXIT.get_center())
				check(not study.active and m.jumps==2 and m.player==position_before and field.cam.transform.is_equal_approx(frame_before),"wave lesson restores camera and training progress")
			var initial: Vector3 = m.player
			var budget: float = m.budget
			check(not field.overlay.in_field(Vector2(210,305)),"height panel excludes world clicks")
			click(Vector2(210,305))
			check(m.player==initial and m.notice_time<=0.,"height panel is inert")
			field.update_aim(screen)
			check(absf(field.aim.y-field.aiming_y)<0.06,"pointing at gold ring preserves manual height")
			click(screen)
			check(m.player==initial and m.jumps==i and m.budget==budget and m.holes.is_empty() and m.note.contains("瞄准点偏"),"wrong height rejected without motion or cost")
			var levels := roundi((m.target.y-field.aiming_y)/Course.HEIGHT_STEP)
			check(levels==[10,-10,15,-15][i-2],"ascending and descending readings in one-metre steps")
			wheel(signi(levels),screen)
			if i==2 or i==3:
				await capture("height-3d-up" if i==2 else "height-radar-down")
			click(screen)
			check(m.player==initial and m.jumps==i,"partially adjusted height is not auto-snapped")
			wheel(levels-signi(levels),screen)
			check(absf(field.aiming_y-m.target.y)<0.06,"wheel reaches indicated altitude")
		click(screen)
		check(m.player.distance_to(m.target)<0.06,"mouse landing "+str(i))
		check(m.jumps==i+1,"press and release = one jump")
		var landing: Vector3 = m.player
		var continuous := true
		for step in 185:
			var old_focus: Vector3 = field.focus
			var camera_before: Transform3D = field.cam.transform
			var expected_budget: float = minf(Course.RANGE,m.budget + Course.REGEN/60.) if m.state=="play" else m.budget
			field._physics_process(1./60.)
			continuous = continuous and m.player==landing and field.focus==old_focus and field.cam.transform==camera_before
			continuous = continuous and m.trail.size()==i+2 and absf(m.budget-expected_budget)<0.001
			field.update_camera(1./60.)
		check(continuous,"no movement, trail reset, camera cut or budget reset after landing "+str(i))
	check(field.model.state=="won","eight-hit course complete")
	click(Vector2(724,418))
	check(field.model.state=="menu","result returns to menu")
	key(KEY_3)
	check(field.model.sources.size()==5,"five emitters")
	var old: Vector3 = field.model.player
	click(Vector2(110,650))
	check(field.model.player==old,"HUD consumes click")
	field.model.advance(3.5)
	await capture("five")
	click(Vector2(1050,34))
	check(field.radar,"toggle radar")
	await capture("radar")
	click(field.overlay.HOLD_BUTTON.get_center())
	var frozen_time: float = field.model.wave_age
	key(KEY_H)
	wheel(2,study.MAP_CENTER)
	wheel(1,study.MAP_CENTER,0.75)
	key(KEY_ESCAPE)
	check(field.slice_hold and field.radar and field.aiming_y==0.,"live view restored after comparison")
	wheel(1,Vector2(845,370),0.25)
	check(field.aiming_y==0.,"lesson remainder is isolated from the actual game")
	wheel(3,Vector2(845,370),0.25)
	check(field.aiming_y==1.,"live inspection honours high-resolution scrolling")
	wheel(29,Vector2(845,370))
	var ground_contact := Course.slice_radius(frozen_time*Course.SPEED,0.)
	var raised_contact := Course.slice_radius(frozen_time*Course.SPEED,field.aiming_y)
	check(is_equal_approx(ground_contact,35.) and is_equal_approx(raised_contact,sqrt(325.)),"real source has distinct slices on two planes")
	click(Vector2(805,347))
	field._physics_process(2.)
	check(field.slice_hold and field.model.wave_age==frozen_time and field.model.jumps==0,"viewing other heights freezes world and blocks jumps")
	await capture("live-wave-slices")
	wheel(-30,Vector2(845,370))
	key(KEY_SPACE)
	check(not field.slice_hold,"resume the same field")
	key(KEY_ESCAPE)
	var t: float = field.model.time
	field._physics_process(1.)
	check(field.paused and field.model.time==t,"frozen pause")
	click(Vector2(548,420))
	check(not field.paused,"mouse resume")
	field.model.advance(6.)
	check(field.model.state=="lost","actor crossing between frames")
	key(KEY_R)
	check(field.model.state=="play" and field.model.jumps==0,"restart")
	var c := Course.new()
	c.start(0)
	check(not c.jump(c.player+Vector3.RIGHT*51.),"limit")
	check(c.jump(c.player+Vector3.RIGHT*50.),"full range")
	check(not c.jump(c.player+Vector3.RIGHT*10.),"backfill lock")
	c.advance(1.)
	check(not c.jump(c.player+Vector3.RIGHT*30.),"budget after short wait")
	c.advance(2.)
	check(is_equal_approx(c.budget,50.),"three seconds refill")
	c.start(1)
	c.player = Vector3(0,0,-111)
	c.jump(c.player+Vector3.FORWARD*12.)
	c.advance(1.2)
	check(c.holes.size()==1 and c.holes[0].wrong,"wrong material stays open")
	c.toggle_material()
	c.advance(1.1)
	check(c.holes.is_empty(),"matching material repairs the old site")
	c.start(1)
	c.wave_age = c.player.distance_to(c.sources[0])/Course.SPEED-0.5
	c.jump(c.player+Vector3.BACK*30.)
	c.advance(0.6)
	check(c.state=="lost" and "旧洞" in c.reason,"source sweeps old hole")
	c.start(3)
	c.player = Vector3(0,0,-9500.)
	c.advance(0.01)
	check(c.sources.is_empty() and c.phase==1,"quiet transition")
	c.advance(5.98)
	check(c.sources.is_empty(),"quiet lasts six seconds")
	c.advance(0.03)
	check(c.sources.size()==5 and c.phase==2,"five final emitters")
	c.start(1)
	c.player=c.goal+Vector3.BACK*20.
	c.jump(c.goal)
	check(c.state=="won","arrival at destination")
	field.start_mode(3)
	await capture("long-field")
	var routes = JSON.parse_string(FileAccess.get_file_as_string("res://checks/routes.json"))
	for mode in [1,2,3]:
		replay(mode,routes[str(mode)])
	field.start_mode(0)
	var ui = field.overlay
	check(not ui.height_unlocked() and not ui.material_unlocked(),"first lesson hides unlearned instruments")
	click(Vector2(600,660))
	check(field.model.material==0,"hidden material control cannot switch")
	field.model.hits=2
	check(ui.height_unlocked() and not ui.material_unlocked(),"height lesson only reveals height")
	field.model.hits=6
	check(ui.height_unlocked() and ui.material_unlocked(),"material lesson reveals material")
	field.model.player=Vector3(0,0,Course.BAND_Z+10.)
	field.valid_pointer=true
	field.aim=Vector3(0,0,Course.BAND_Z-10.)
	check("本次仍用红材料" in ui.material_reminder() and "落地后" in ui.material_reminder(),"crossing preview keeps departure material")
	var previous_position: Vector3=field.model.player
	click(ui.MATERIAL_BANNER.get_center())
	check(field.model.player==previous_position,"reminder consumes clicks")
	field.model.player=Vector3(0,0,Course.BAND_Z-10.)
	field.valid_pointer=false
	field.model.notice_time=0.
	check("按 B 换蓝材料" in ui.material_reminder(),"mismatch persists without pointer or timed notice")
	await capture("material-reminder")
	key(KEY_B)
	check(ui.material_reminder().is_empty(),"correct material immediately dismisses reminder")
	await capture("material-correct")
	field.radar=true
	field.update_camera(0.,true)
	await capture("region-radar")
	var red_bounds: Vector2=ui.region_bounds(Course.BAND_Z,0)
	var blue_bounds: Vector2=ui.region_bounds(Course.BAND_Z,1)
	check(red_bounds.x==Course.BAND_Z and blue_bounds.y==Course.BAND_Z,"region tints share the gameplay boundary")
	check(field.model.band(Vector3(0,0,(red_bounds.x+red_bounds.y)/2.))==0 and field.model.band(Vector3(0,0,(blue_bounds.x+blue_bounds.y)/2.))==1,"region tint sides match material rules")
	field.start_mode(1)
	check(ui.height_unlocked() and ui.material_unlocked(),"formal modes retain all instruments")
	print("FIELD_CHECKS ",total," checks, failures=",failures)
	# The accelerated replays submit hundreds of sounds in under two seconds.
	# Give the audio thread its normal real-time mix window before terminating.
	await create_timer(0.8).timeout
	field.audio.stop()
	field.queue_free()
	await create_timer(0.5).timeout
	await process_frame
	await process_frame
	quit(1 if failures else 0)
