extends RefCounted

const Course := preload("res://game/course.gd")
const END_TIME := 8.0
const SCALE := 1.88
const LEFT_CENTER := Vector2(340,306)
const MAP_CENTER := Vector2(962,306)
const MAP := Rect2(666,120,590,371)
const EXIT := Rect2(1080,16,166,37)
const PLAY := Rect2(42,638,130,42)
const RESTART := Rect2(183,638,130,42)
const TRACK := Rect2(359,653,844,13)
const HEIGHTS := [-60,-30,0,30,60]
const GOLD := Color("#ffd092")
const MINT := Color("#b9f2e3")
const WHITE := Color("#f2f7f8")
const MUTED := Color("#a7b8c3")
const BG := Color("#090d15")
const ALERT := Color("#ff9b85")

var active := false
var playing := false
var dragging := false
var time := 5.
var height := 30.
var sample := Vector2(40,0)

func open() -> void:
	active = true
	playing = false
	dragging = false
	time = 5.
	height = 30.
	sample = Vector2(40,0)

func tick(dt: float) -> void:
	if playing:
		time = minf(END_TIME,time+dt)
		if time >= END_TIME:
			playing = false

func toggle_play() -> void:
	if time >= END_TIME:
		time = 0.
	playing = not playing

func preset_rect(i: int) -> Rect2:
	return Rect2(238.+i*85.,535.,77.,35.)

func scrub(x: float) -> void:
	playing = false
	time = snappedf(clampf((x-TRACK.position.x)/TRACK.size.x,0.,1.)*END_TIME,0.05)

func handle(e: InputEvent, field) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE,KEY_ENTER,KEY_H:
				field.close_study()
			KEY_SPACE:
				toggle_play()
			KEY_UP,KEY_DOWN:
				field.wheel_remainder = 0.
				adjust(1 if e.keycode==KEY_UP else -1)
	elif e is InputEventMouseMotion and dragging:
		scrub(e.position.x)
	elif e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT and not e.pressed:
			dragging = false
			return
		if not e.pressed:
			return
		if e.button_index==MOUSE_BUTTON_LEFT:
			var p: Vector2 = e.position
			if EXIT.has_point(p):
				field.close_study()
			elif PLAY.has_point(p):
				toggle_play()
			elif RESTART.has_point(p):
				time = 0.
				playing = true
			elif TRACK.grow(15.).has_point(p):
				dragging = true
				scrub(p.x)
			elif Rect2(MAP.position,Vector2(MAP.size.x,330)).has_point(p):
				sample = (p-MAP_CENTER)/SCALE
			else:
				for i in HEIGHTS.size():
					if preset_rect(i).has_point(p):
						field.wheel_remainder = 0.
						height = HEIGHTS[i]
						break

func adjust(steps: int) -> void:
	height = clampf(height+steps*Course.HEIGHT_STEP,-80.,80.)

func radius() -> float:
	return Course.slice_radius(time*Course.SPEED,height)

func sample_distance() -> float:
	return Vector3(sample.x,height,sample.y).length()

func draw(ui) -> void:
	var field = ui.field
	var r := radius()
	var shell := time*Course.SPEED
	ui.draw_rect(Rect2(0,0,1280,68),BG)
	ui.line(Vector2(0,67),Vector2(1280,67),ui.BORDER)
	ui.txt(Vector2(35,43),"HEIJUMP",18,MINT,ui.mono)
	ui.txt(Vector2(162,44),"不同高度怎么看波",26,WHITE,ui.serif)
	ui.button(EXIT,"返回选关   Esc" if field.model.state=="menu" else "继续游戏   Esc")
	ui.txt(Vector2(37,105),"立体图   /   观察层切过球壳的位置",18,WHITE)
	ui.txt(Vector2(685,105),"俯视雷达   /   同一道波，同一时刻",18,WHITE)
	draw_space(ui,r)
	draw_map(ui,r,shell)
	draw_controls(ui,r,shell)

func draw_space(ui,r: float) -> void:
	var field = ui.field
	var corners := PackedVector2Array()
	for q in [Vector2(-93,-48),Vector2(93,-48),Vector2(93,48),Vector2(-93,48)]:
		corners.append(field.view_pos(Vector3(q.x,height,q.y)))
	ui.draw_colored_polygon(corners,Color(MINT,0.12))
	corners.append(corners[0])
	ui.draw_polyline(corners,Color(MINT,0.6),1.,true)
	var center: Vector2 = field.view_pos(Vector3(0,height,0))
	if r > 0.001:
		var ring := PackedVector2Array()
		for i in 145:
			var a := TAU*i/144.
			ring.append(field.view_pos(Vector3(r*cos(a),height,r*sin(a))))
		ui.draw_polyline(ring,MINT,2.3,true)
	elif r>=0.:
		ui.draw_circle(center,4.,MINT)
		ui.circle_line(center,8.,MINT)
	var bottom: Vector2 = field.view_pos(Vector3(-90.,0.,0.))
	var top: Vector2 = field.view_pos(Vector3(-90.,height,0.))
	ui.line(bottom,top,GOLD,1.4)
	for end in [bottom,top]:
		ui.line(end-Vector2(5,0),end+Vector2(5,0),GOLD)
	ui.plate((top+bottom)*0.5+Vector2(-57,4),"%+d m" % roundi(height),GOLD,13)
	ui.plate(center+Vector2(104,18),"观察层",MINT,13)
	ui.diamond(field.view_pos(Vector3(sample.x,height,sample.y)),5.,GOLD)
	ui.txt(Vector2(36,488),"白点是球壳，青色面是你选的高度，亮边是两者的交线。",15,MUTED)

func draw_map(ui,r: float,shell: float) -> void:
	ui.draw_rect(MAP,Color("#285b78"))
	for i in range(-7,8):
		var x := MAP_CENTER.x+i*20.*SCALE
		ui.line(Vector2(x,MAP.position.y),Vector2(x,MAP.end.y),Color(WHITE,0.12))
	for i in range(-4,5):
		var y := MAP_CENTER.y+i*20.*SCALE
		ui.line(Vector2(MAP.position.x,y),Vector2(MAP.end.x,y),Color(WHITE,0.12))
	if shell>0.01:
		for i in 48:
			var a := TAU*i/48.
			ui.draw_arc(MAP_CENTER,shell*SCALE,a,a+0.072,5,Color(WHITE,0.52),1.4,true)
	if r>0.001:
		ui.circle_line(MAP_CENTER,r*SCALE,WHITE,2.6)
	elif r>=0.:
		ui.draw_circle(MAP_CENTER,4.,WHITE)
		ui.circle_line(MAP_CENTER,8.,WHITE)
	ui.diamond(MAP_CENTER,2.5,MINT)
	var marker := MAP_CENTER+sample*SCALE
	ui.draw_dashed_line(MAP_CENTER,marker,Color(GOLD,0.82),1.,4.)
	ui.draw_circle(marker,5.,GOLD)
	ui.circle_line(marker,8.,Color(BG,0.8))
	ui.txt(Vector2(683,148),"虚线  钟心层",14,WHITE)
	ui.txt(Vector2(683,172),"实线  观察层",14,WHITE)
	var dist := sample_distance()
	var until := dist/Course.SPEED-time
	var status := "球波正在扫过" if absf(dist-shell)<=Course.CONTACT else ("%.1f s 后扫到" % until if until>0. else "已扫过 %.1f s" % -until)
	ui.draw_rect(Rect2(666,450,590,41),Color("#193c50"))
	ui.txt(Vector2(680,476),"点图选落点   ·   水平距钟 %.0f m   ·   %s" % [sample.length(),status],15,GOLD)

func draw_controls(ui,r: float,shell: float) -> void:
	ui.draw_rect(Rect2(0,504,1280,216),BG)
	ui.line(Vector2(26,504),Vector2(1254,504),ui.BORDER)
	ui.txt(Vector2(37,555),"相对钟心   %+d m" % roundi(height),19,GOLD)
	ui.txt(Vector2(38,578),"滚轮每格 %d m" % int(Course.HEIGHT_STEP),14,MUTED)
	for i in HEIGHTS.size():
		ui.button(preset_rect(i),"%+d m" % HEIGHTS[i],height==HEIGHTS[i])
	ui.txt(Vector2(683,556),"钟心层   %.1f m" % shell,19,MUTED)
	var value := "%.1f m" % r if r>=0. else "尚未到层"
	ui.txt(Vector2(918,556),"观察层半径   "+value,20,MINT)
	var first := absf(height)/Course.SPEED
	var tip: String
	if r<0.:
		tip = "再过 %.1f s，球波才会碰到这层。" % (first-time)
	elif r<0.001:
		tip = "刚碰到这一层，截面是钟心正上方或正下方的一个点。" if height!=0. else "发波瞬间，波从钟心的一个点开始。"
	elif height==0.:
		tip = "这一层穿过钟心，亮圈与虚线重合。"
	else:
		tip = "这一层在 %.1f s 首次接触，当前波圈比钟心层小 %.1f m。" % [first,shell-r]
	ui.txt(Vector2(38,603),tip,16,WHITE)
	ui.txt(Vector2(701,603),"实战中按空格定格，Tab 切俯视，滚轮微调观察层。",15,MUTED)
	ui.button(PLAY,"暂停   Space" if playing else "播放   Space")
	ui.button(RESTART,"从发波重播")
	ui.line(Vector2(360,659),Vector2(1203,659),ui.BORDER,3.)
	var x := lerpf(359.,1203.,time/END_TIME)
	ui.line(Vector2(359,659),Vector2(x,659),MINT,3.)
	ui.draw_circle(Vector2(x,659),6.,MINT)
	for sec in [0,3,5,8]:
		var tx := lerpf(359.,1203.,sec/END_TIME)
		ui.line(Vector2(tx,667),Vector2(tx,673),MUTED)
		ui.txt(Vector2(tx-6,690),"%d s" % sec,13,MUTED,ui.mono)
	ui.txt(Vector2(358,639),"发波后  %.2f s" % time,15,WHITE,ui.mono)
