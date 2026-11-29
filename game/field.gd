extends Node3D

const Course := preload("res://game/course.gd")
const Overlay := preload("res://game/overlay.gd")
const WaveStudy := preload("res://game/wave_lesson.gd")
const Bell := preload("res://art/bell.glb")
const Metal := preload("res://art/metal.gdshader")
const Points := preload("res://art/particles.gdshader")
# The measured film uses (x,y,height). Godot uses (x,height,-y).
const SURVEY := [Vector3(0,0,0),Vector3(200.86,-105.76,-226.34),Vector3(488.39,36.39,-318.06),Vector3(169.01,76.33,251.08),Vector3(470.47,-34.77,287.64)]
const INTRO_RADII := [104.,147.,110.,162.,94.]
const TRAIN_PROP := [Vector3(-42,0,48),Vector3(49,-7,-35),Vector3(-39,4,-133)]
var model := Course.new()
var cam := Camera3D.new()
var overlay := Overlay.new()
var study := WaveStudy.new()
var sky := WorldEnvironment.new()
var bells: Array[Node3D] = []
var shells: Array[Array] = []
var focus := Vector3.ZERO
var yaw := 0.22
var pitch := 0.60
var radar := false
var orbit := false
var aiming_y := 0.0
var wheel_remainder := 0.0
var aim := Vector3.ZERO
var pointer := Vector2.ZERO
var valid_pointer := false
var intro_t := 0.0
var pulse := 0.0
var paused := false
var slice_hold := false
var menu_hover := -1
var audio := AudioStreamPlayer.new()
var sounds: Dictionary = {}
var viewport_size := Vector2(1280,720)

func _ready() -> void:
	get_window().title = "和师父一起跳！ · 线间读数版"
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color("#070910")
	add_child(sky)
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.1
	cam.far = 60000.
	cam.current = true
	build_models()
	add_child(overlay)
	overlay.field = self
	add_child(audio)
	sounds["jump"] = tone(550.,220.,0.14)
	sounds["switch"] = tone(320.,520.,0.08)
	sounds["lost"] = tone(140.,60.,0.32)
	sounds["won"] = tone(450.,820.,0.35)
	update_camera(0.,true)
	update_field()
	if "--wave-lesson" in OS.get_cmdline_user_args():
		open_study()

func open_study() -> void:
	wheel_remainder = 0.
	study.open()
	orbit = false
	valid_pointer = false
	update_camera(0.)
	update_field()

func close_study() -> void:
	wheel_remainder = 0.
	study.active = false
	study.playing = false
	study.dragging = false
	update_camera(0.)
	update_field()

func tone(from: float, to: float, seconds: float) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var n := int(seconds*wav.mix_rate)
	var data := PackedByteArray()
	data.resize(n*2)
	var phase := 0.
	for i in n:
		var t := float(i)/n
		phase += TAU*lerpf(from,to,t)/wav.mix_rate
		var amp := minf(1.,t*19.)*pow(1.-t,2)
		data.encode_s16(i*2,int(sin(phase)*amp*5400.))
	wav.data = data
	return wav

func sound(key: String) -> void:
	audio.stream = sounds[key]
	audio.play()

func build_models() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4027
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	for i in 8500:
		var lat := rng.randf_range(-1.,1.)
		var az := rng.randf()*TAU
		var ring := sqrt(1.-lat*lat)
		verts.append(Vector3(ring*cos(az),lat,ring*sin(az)))
		var g := rng.randf()
		colors.append(Color(g,rng.randf(),g))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	var cloud := ArrayMesh.new()
	cloud.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS,arrays)
	var metal := ShaderMaterial.new()
	metal.shader = Metal
	for i in 5:
		var bell := Bell.instantiate() as Node3D
		add_child(bell)
		for part in bell.find_children("*","MeshInstance3D",true,false):
			part.material_override = metal
		bells.append(bell)
		var group := []
		for j in 4:
			var instance := MeshInstance3D.new()
			instance.mesh = cloud
			var mat := ShaderMaterial.new()
			mat.shader = Points
			instance.material_override = mat
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			instance.custom_aabb = AABB(Vector3.ONE*-21000.,Vector3.ONE*42000.)
			instance.rotation = Vector3(i*0.8+j*0.3,i+j*1.8,j)
			add_child(instance)
			group.append(instance)
		shells.append(group)

func start_mode(which: int) -> void:
	model.start(which)
	wheel_remainder = 0.
	paused = false
	slice_hold = false
	radar = false
	yaw = 0.22
	pitch = 0.65
	aiming_y = model.player.y
	valid_pointer = false
	pulse = 0.
	orbit = false
	update_camera(0.,true)
	update_field()

func menu() -> void:
	model.state = "menu"
	paused = false
	slice_hold = false
	orbit = false
	radar = false
	update_camera(0.,true)
	update_field()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		wheel_remainder = 0.
		if study != null and study.active:
			study.playing = false
			study.dragging = false
		elif model != null and model.state == "play":
			paused = true
			orbit = false

func _physics_process(dt: float) -> void:
	if study.active:
		study.tick(dt)
		return
	if not paused and not slice_hold and model.state == "play":
		model.advance(dt)
		if model.state == "lost" or model.state == "won":
			sound(model.state)

func _process(dt: float) -> void:
	viewport_size = get_viewport().get_visible_rect().size
	if study.active:
		update_field()
		overlay.queue_redraw()
		return
	if model.state == "menu":
		intro_t += dt
	if not paused:
		pulse = maxf(0.,pulse-dt)
	update_camera(dt)
	update_field()
	pointer = get_viewport().get_mouse_position()
	update_aim(pointer)
	overlay.queue_redraw()

func update_camera(dt: float, snap: bool = false) -> void:
	if study.active:
		var tilt := 0.31
		var right := Vector3.RIGHT
		var direction := Vector3(0.,sin(tilt),cos(tilt))
		var up := direction.cross(right)
		var offset := (Vector2(640,360)-WaveStudy.LEFT_CENTER)/WaveStudy.SCALE
		var center := right*offset.x-up*offset.y
		cam.size = 720./WaveStudy.SCALE
		cam.position = center+direction*700.
		cam.look_at(center)
		return
	if model.state == "menu":
		var basis_right := Vector3(0.80,0.,-0.60)
		var direction := Vector3(0.60,0.94,0.80).normalized()
		var up := direction.cross(basis_right).normalized()
		focus = Vector3(241,0,-2) - basis_right * 104. - up * 41.
		cam.size = 795.
		cam.position = focus + direction*1300.
		cam.look_at(focus)
		return
	var desired := model.player + Vector3(0.,0.,-14.)
	if snap:
		focus = desired
	else:
		focus = focus.lerp(desired,1.-exp(-8.*dt))
	cam.size = 176. if radar else 147.
	var direction := Vector3(0.,1.,0.0001) if radar else Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	cam.position = focus + direction*20000.
	cam.look_at(focus)

func view_pos(p: Vector3) -> Vector2:
	return cam.unproject_position(p)

func update_aim(pos: Vector2) -> void:
	valid_pointer = model.state == "play" and not paused and overlay.in_field(pos)
	if not valid_pointer:
		return
	var ground := Plane(Vector3.UP,aiming_y)
	var point = ground.intersects_ray(cam.project_ray_origin(pos),cam.project_ray_normal(pos))
	if point == null:
		valid_pointer = false
		return
	aim = model.bounded(point)

func change_view() -> void:
	radar = not radar
	update_camera(0.)
	update_field()

func action_jump(pos: Vector2) -> void:
	if slice_hold:
		return
	update_aim(pos)
	if valid_pointer and model.jump(aim):
		wheel_remainder = 0.
		aiming_y = model.player.y
		pulse = 0.38
		sound("jump" if model.state == "play" else model.state)

func scroll_height(e: InputEventMouseButton) -> void:
	if not e.pressed or e.canceled:
		return
	if not study.active and (model.state!="play" or paused or (model.mode==0 and model.hits<2)):
		return
	var direction := 1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1
	# factor is expressed in wheel notches. Drivers without precision data can send zero.
	var amount := absf(e.factor) if e.factor!=0. else 1.
	wheel_remainder += direction*amount
	var steps := int(signf(wheel_remainder)) * floori(absf(wheel_remainder)+0.000001)
	var current := study.height if study.active else aiming_y
	var low := -80. if study.active else -120.
	var high := 80. if study.active else 140.
	var height := clampf(current+steps*Course.HEIGHT_STEP,low,high)
	wheel_remainder -= steps
	if absf(wheel_remainder)<0.000001 or (height<=low and wheel_remainder<0.) or (height>=high and wheel_remainder>0.):
		wheel_remainder = 0.
	if study.active:
		study.height = height
	else:
		aiming_y = height
		if steps!=0 and model.height_lesson():
			model.notice_time = 0.

func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		scroll_height(e)
		return
	if study.active:
		study.handle(e,self)
		return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_H and not paused and model.state in ["menu","play"]:
		open_study()
		return
	if e is InputEventMouseMotion:
		if orbit and not radar and not paused and model.state == "play":
			yaw -= e.relative.x * 0.006
			pitch = clampf(pitch+e.relative.y*0.004,0.27,1.42)
		return
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_RIGHT]:
			orbit = e.pressed and not paused and model.state == "play"
		if not e.pressed:
			return
		if e.button_index == MOUSE_BUTTON_LEFT:
			if not overlay.click(e.position):
				action_jump(e.position)
		return
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	if model.state == "menu":
		if e.keycode in [KEY_1,KEY_2,KEY_3,KEY_4]:
			start_mode(e.keycode-KEY_1)
		elif e.keycode == KEY_ENTER:
			start_mode(0)
		return
	if e.keycode == KEY_ESCAPE:
		if model.state != "play":
			menu()
		else:
			paused = not paused
		return
	if e.keycode == KEY_R:
		start_mode(model.mode)
	elif e.keycode == KEY_ENTER and (paused or model.state != "play"):
		if paused:
			paused = false
		else:
			start_mode(model.mode)
	elif model.state == "play" and not paused:
		if e.keycode == KEY_TAB:
			change_view()
		elif e.keycode == KEY_SPACE and model.mode!=0:
			slice_hold = not slice_hold
		elif e.keycode == KEY_B and not slice_hold:
			var before := model.material
			model.toggle_material()
			if before != model.material:
				sound("switch")

func update_field() -> void:
	if study.active:
		sky.environment.background_color = Color("#070910")
		for i in bells.size():
			bells[i].visible = i==0
			for j in shells[i].size():
				shells[i][j].visible = i==0 and j==0 and study.time>0.
		bells[0].position = Vector3.ZERO
		bells[0].scale = Vector3.ONE*0.50
		var shown: MeshInstance3D = shells[0][0]
		shown.position = Vector3.ZERO
		var material := shown.material_override as ShaderMaterial
		var r := study.time*Course.SPEED
		material.set_shader_parameter("shell_radius",r)
		material.set_shader_parameter("near_detail",false)
		material.set_shader_parameter("pixel_size",1.4)
		material.set_shader_parameter("fraction",clampf(pow(r/53.,2.),0.02,1.))
		material.set_shader_parameter("strength",0.9)
		return
	var intro := model.state == "menu"
	sky.environment.background_color = Color("#419ed0") if radar else Color("#070910")
	for i in 5:
		var prop := model.mode == 0 and not intro and i < TRAIN_PROP.size()
		var active := intro or i < model.sources.size()
		var bell := bells[i]
		bell.visible = (active or prop) and not radar
		if intro:
			bell.position = SURVEY[i]
		elif active:
			bell.position = model.sources[i]
		elif prop:
			bell.position = TRAIN_PROP[i]
		bell.scale = Vector3.ONE * (1.0 if intro else 0.67)
		var time := model.wave_age
		var distance := model.player.distance_to(bell.position)
		var nearest := clampi(roundi((time-distance/Course.SPEED)/Course.PERIOD),0,maxi(0,floori(time/Course.PERIOD)))
		for j in 4:
			var shell: MeshInstance3D = shells[i][j]
			shell.visible = false
			if not active or radar:
				continue
			var radius: float
			if intro:
				if j != 0:
					continue
				radius = INTRO_RADII[i] + 32.*sin(intro_t*0.14 + float(i)*1.25)
			else:
				var wave_number := nearest + j - 1
				if wave_number < 0:
					continue
				radius = (time - wave_number*Course.PERIOD)*Course.SPEED
				if radius < 0.45 or absf(radius-distance)>320.:
					continue
			shell.position = bell.position
			shell.visible = true
			var mat := shell.material_override as ShaderMaterial
			mat.set_shader_parameter("shell_radius",radius)
			var local_dir := shell.basis.inverse() * (model.player - bell.position).normalized()
			mat.set_shader_parameter("near_normal",local_dir)
			mat.set_shader_parameter("near_detail",not intro and radius>240.)
			mat.set_shader_parameter("pixel_size",1.56 if intro else 1.40)
			mat.set_shader_parameter("fraction",clampf(pow(radius/131.,2.),0.16,1.) if intro else 1.)
			mat.set_shader_parameter("strength",0.88 if intro else clampf(radius/95.,0.13,0.86))
