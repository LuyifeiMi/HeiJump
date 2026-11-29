extends RefCounted

# Distances use metres, Y is altitude. Each cavity stays at its departure point.
const RANGE := 50.0
const REFILL := 1.0
const REGEN := RANGE / 3.0
const SPEED := 10.0
const PERIOD := 20.0
const BAND_Z := -110.0
const CONTACT := 1.0
const LABELS := ["分步训练", "单钟穿越", "五钟穿越", "长线营救"]
const PRACTICE := [Vector3(65,0,-45),Vector3(-90,-25,-175),Vector3(150,30,-260),Vector3(-130,45,-380),Vector3(80,-20,-520)]
const END_FIELD := [Vector3.ZERO,Vector3(-35,-80,195),Vector3(235,40,-55),Vector3(-120,90,-150),Vector3(95,-30,-110)]
const TARGET_LENGTH := [28.,36.,32.,38.,34.,40.,35.,33.]
const TURN := [-0.35,0.28,0.32,-0.22,0.38,-0.20,0.,0.22]
const RISE := [0.,0.,10.,-10.,15.,-15.,0.,0.]
const TRAIN_START := Vector3(0.,0.,100.)
const HEIGHT_STEP := 1.0
const HEIGHT_EPS := 0.15

var mode := 0
var state := "menu"
var player := Vector3.ZERO
var goal := Vector3.ZERO
var target := Vector3.ZERO
var time := 0.0
var wave_age := 0.0
var budget := RANGE
var lock := 0.0
var material := 0
var jumps := 0
var hits := 0
var phase := 0
var quiet := 0.0
var matched_target := false
var switched := false
var reason := ""
var note := ""
var notice_time := 0.0
var sources: Array[Vector3] = []
var holes: Array[Dictionary] = []
var trail: Array[Vector3] = []

func band(point: Vector3) -> int:
	return int(point.z <= BAND_Z + 0.0001)

func start(which: int) -> void:
	mode = which
	state = "play"
	time = 0.0
	jumps = 0
	hits = 0
	phase = 0
	quiet = 0.0
	switched = false
	reason = ""
	note = ""
	notice_time = 0.0
	goal = Vector3(0, 0, -16000 if mode == 3 else -1000)
	reset_at(TRAIN_START if mode == 0 else Vector3.ZERO)
	set_sources([0,1,5,1][mode])
	if mode == 0:
		target = TRAIN_START
		next_target()

func reset_at(point: Vector3) -> void:
	player = point
	budget = RANGE
	lock = 0.0
	material = band(point)
	matched_target = false
	holes.clear()
	trail.assign([point])

func next_target() -> void:
	var rise: float = RISE[hits]
	var length: float = TARGET_LENGTH[hits]
	var flat := Vector3.FORWARD.rotated(Vector3.UP, TURN[hits]) * sqrt(length*length-rise*rise)
	# Chain the surveyed targets, even if the player lands a little off centre.
	target += flat + Vector3.UP * rise

func height_lesson() -> bool:
	return mode == 0 and hits >= 2 and hits < 6

# A negative result means the shell has no intersection with this horizontal plane.
static func slice_radius(shell_radius: float, height_from_source: float) -> float:
	var height := absf(height_from_source)
	if shell_radius < 0. or shell_radius < height:
		return -1.
	return sqrt((shell_radius-height)*(shell_radius+height))

func set_sources(count: int) -> void:
	sources.clear()
	for i in count:
		sources.append(goal + END_FIELD[i] if mode == 3 else PRACTICE[i])
	wave_age = (16000.0 - 65.0) / SPEED + time if mode == 3 else 0.0

func notify(value: String) -> void:
	note = value
	notice_time = 2.2

func toggle_material() -> void:
	if state != "play" or (mode == 0 and hits < 6):
		return
	material = 1 - material
	switched = true
	for hole in holes:
		if hole.wrong and hole.band == material:
			hole.wrong = false
			hole.remaining = REFILL

func bounded(point: Vector3) -> Vector3:
	var minimum_z := -95. if mode == 0 and hits < 6 else -16150.
	var inside := point.clamp(Vector3(-720.,-120.,minimum_z),Vector3(720.,140.,500.))
	var delta := inside - player
	return player + delta.limit_length(RANGE)

func jump(point: Vector3) -> bool:
	if state != "play":
		return false
	var distance := player.distance_to(point)
	if lock > 0.00001:
		notify("回填中 · %.1f 秒后可跳" % lock)
		return false
	if height_lesson() and absf(point.y-target.y) > HEIGHT_EPS:
		notify("瞄准点偏%s %.0f m，调好高度再点金圈" % ["低" if point.y < target.y else "高",absf(point.y-target.y)])
		return false
	if distance > RANGE + 0.003 or distance < 0.5:
		return false
	if distance > budget + 0.003:
		notify("体力可跳 %.0f m，请缩短距离或稍等" % budget)
		return false
	if mode == 0 and hits < 6 and band(point) != 0:
		notify("当前训练在红岩区，点击金色目标")
		return false
	holes.append({"pos":player, "band":band(player), "wrong":material != band(player), "remaining":REFILL})
	notice_time = 0.
	player = point
	budget = maxf(0.,budget - distance)
	lock = REFILL
	jumps += 1
	trail.append(player)
	if trail.size() > 60:
		trail.pop_front()
	if mode == 0 and not matched_target and player.distance_to(target) <= 4.:
		matched_target = true
	check_contact(wave_age, wave_age, 0.0)
	if state == "play" and mode != 0 and player.distance_to(goal) <= 15.0:
		state = "won"
	return true

# Absolute time when the next shell's centre surface reaches this position.
func arrival(point: Vector3, source: Vector3, after: float) -> float:
	var first := point.distance_to(source) / SPEED
	return first + maxf(0., ceilf((after-first)/PERIOD)) * PERIOD

func eta(point: Vector3) -> float:
	var nearest := INF
	for source in sources:
		nearest = minf(nearest, arrival(point,source,wave_age)-wave_age)
	return nearest

func struck(point: Vector3, source: Vector3, begin: float, end: float) -> bool:
	return arrival(point,source,begin-CONTACT/SPEED) <= end + CONTACT/SPEED

func check_contact(begin: float, end: float, dt: float) -> void:
	for i in sources.size():
		var source := sources[i]
		if struck(player,source,begin,end):
			reason = "%s 钟的球波扫到了两人" % String.chr(65+i)
			state = "lost"
			return
		for hole in holes:
			var until := end if hole.wrong else minf(end, begin + float(hole.remaining))
			if not hole.wrong and dt > 0.0 and float(hole.remaining) <= dt:
				until -= 0.00001
			if struck(hole.pos,source,begin,until):
				reason = "旧洞材料不匹配，球波发现了空腔" if hole.wrong else "旧洞还在回填，被 %s 钟扫中" % String.chr(65+i)
				state = "lost"
				return

func advance(dt: float) -> void:
	if state != "play":
		return
	time += dt
	notice_time = maxf(0.,notice_time-dt)
	if mode == 3:
		if phase == 0 and -player.z >= 9500.:
			phase = 1
			quiet = 6.
			set_sources(0)
		elif phase == 1:
			quiet -= dt
			if quiet <= 0.:
				phase = 2
				set_sources(5)
	check_contact(wave_age,wave_age+dt,dt)
	if state != "play":
		return
	wave_age += dt
	budget = minf(RANGE,budget+dt*REGEN)
	lock = maxf(0.,lock-dt)
	for i in range(holes.size()-1,-1,-1):
		if not holes[i].wrong:
			holes[i].remaining -= dt
			if holes[i].remaining <= 0.00001:
				holes.remove_at(i)
	if mode != 0 or not matched_target or not holes.is_empty():
		return
	matched_target = false
	hits += 1
	if hits == 8:
		state = "won"
		return
	next_target()
