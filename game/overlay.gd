extends Node2D

const Course := preload("res://game/course.gd")
const INK := Color("#080b11")
const PANEL := Color("#0d1119")
const WHITE := Color("#f0f2f2")
const PALE := Color("#b5e1e2")
const WARM := Color("#edc992")
const DIM := Color("#9ba8b4")
const BORDER := Color("#34404a")
const RED := Color("#f6a08e")
const BLUE := Color("#8fcbfa")
const MENU_X := 46.
const MENU_Y := 314.
const MENU_STUDY := Rect2(46,567,290,42)
const GAME_STUDY := Rect2(813,15,144,37)
const LESSON_STUDY := Rect2(41,338,313,34)
const HOLD_BUTTON := Rect2(42,190,268,32)
const MATERIAL_BANNER := Rect2(392,80,850,62)
var field
var sans := ui_font(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
var serif := ui_font(["STZhongsong","SimSun","Microsoft YaHei"], 500)
var mono := ui_font(["Cascadia Mono","Consolas","Microsoft YaHei"])
var mouse := Vector2.ZERO

func ui_font(names: PackedStringArray, weight: int = 400) -> Font:
	if OS.has_feature("web"):
		var bundled := FontVariation.new()
		bundled.base_font = preload("res://assets/fonts/cn.woff2")
		bundled.variation_opentype = { "weight": weight }
		return bundled
	var font := SystemFont.new()
	font.font_names = names
	return font

func txt(p: Vector2, text: String, px: int = 16, color: Color = WHITE, font: Font = null) -> void:
	draw_string(sans if font == null else font,p,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func line(a: Vector2,b: Vector2,col: Color,width: float = 1.) -> void:
	draw_line(a,b,col,width,true)

func circle_line(p: Vector2,r: float,col: Color,width: float=1.2) -> void:
	draw_arc(p,r,0,TAU,72,col,width,true)

func diamond(p: Vector2,r: float,col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r]),col)

func menu_rect(i: int) -> Rect2:
	return Rect2(MENU_X,MENU_Y+i*62,290,53)

func button(rect: Rect2, label: String, active: bool = false) -> void:
	var hover := rect.has_point(mouse)
	draw_rect(rect,PALE if active else (Color("#293942") if hover else PANEL))
	draw_rect(rect,PALE if active or hover else BORDER,false,1.)
	var width := sans.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
	txt(rect.position+Vector2((rect.size.x-width)*0.5,rect.size.y/2.+5.),label,15,INK if active else WHITE)

func in_field(p: Vector2) -> bool:
	if p.y < 68. or p.y > 624. or p.x < 0. or p.x > 1280.:
		return false
	return not lesson_panel().has_point(p) and not (material_unlocked() and MATERIAL_BANNER.has_point(p))

func height_unlocked() -> bool:
	return field.model.mode != 0 or field.model.hits >= 2

func material_unlocked() -> bool:
	return field.model.mode != 0 or field.model.hits >= 6

func material_reminder() -> String:
	var m = field.model
	if not material_unlocked() or m.state != "play" or field.paused or field.slice_hold:
		return ""
	var current: int = m.band(m.player)
	var names := ["红", "蓝"]
	if m.material != current:
		return "脚下是%s岩区，按 B 换%s材料；选对后自动回填。" % [names[current], names[current]]
	if field.valid_pointer and m.band(field.aim) != current:
		return "前方%s岩区：本次仍用%s材料，落地后按 B 换%s材料。" % [names[1-current], names[current], names[1-current]]
	return ""

func material_popup() -> void:
	var message := material_reminder()
	if message.is_empty():
		return
	draw_rect(MATERIAL_BANNER,PANEL)
	draw_rect(MATERIAL_BANNER,WARM,false,1.5)
	txt(MATERIAL_BANNER.position+Vector2(20,37),message,19,WARM)

func lesson_panel() -> Rect2:
	if field.model.height_lesson():
		return Rect2(25,86,344,297)
	return Rect2(25,86,299,146 if field.model.mode!=0 else 105)

func click(p: Vector2) -> bool:
	var m = field.model
	if m.state == "menu":
		if MENU_STUDY.has_point(p):
			field.open_study()
			return true
		for i in 4:
			if menu_rect(i).has_point(p):
				field.start_mode(i)
		return true
	if field.paused or m.state in ["lost","won"]:
		if Rect2(464,396,170,46).has_point(p):
			if field.paused:
				field.paused = false
			else:
				field.start_mode(m.mode)
		elif Rect2(646,396,170,46).has_point(p):
			field.menu()
		return true
	if GAME_STUDY.has_point(p) or (m.height_lesson() and LESSON_STUDY.has_point(p)):
		field.open_study()
		return true
	if m.mode!=0 and HOLD_BUTTON.has_point(p):
		field.slice_hold = not field.slice_hold
		return true
	if Rect2(970,15,148,37).has_point(p):
		field.change_view()
		return true
	if Rect2(1131,15,120,37).has_point(p):
		field.paused = true
		return true
	if Rect2(520,627,174,72).has_point(p):
		var before: int = m.material
		if material_unlocked() and not field.slice_hold:
			m.toggle_material()
		if m.material != before:
			field.sound("switch")
		return true
	return not in_field(p)

func _draw() -> void:
	if field == null:
		return
	mouse = get_viewport().get_mouse_position()
	if field.study.active:
		field.study.draw(self)
		return
	if field.model.state == "menu":
		menu_art()
		menu_ui()
		return
	game_map()
	header()
	instruments()
	material_popup()
	if field.paused or field.model.state != "play":
		dialog()

# Break the dimension line at the actual width of its rotated reading.
func dimension(a: Vector2,b: Vector2,label: String, col: Color, px: int=15) -> void:
	var length := a.distance_to(b)
	var text_width := mono.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var unit := a.direction_to(b)
	var mid := (a+b)*0.5
	var angle := unit.angle()
	if absf(angle) > PI/2.:
		angle += PI
	var gap := text_width*0.5+6.
	if length < gap*2.+12.:
		line(a,b,Color(col,0.65))
		if col == WARM:
			var offset := Vector2(11,7)
			line(mid,mid+offset,Color(col,0.72))
			plate(mid+offset+Vector2(3,4),label,col,12)
		return
	line(a,mid-unit*gap,Color(col,0.78),1.2)
	line(mid+unit*gap,b,Color(col,0.78),1.2)
	draw_set_transform(mid,angle,Vector2.ONE)
	draw_rect(Rect2(-text_width*0.5-2.,-px*0.68,text_width+4.,px*1.3),Color(0.026,0.039,0.055,0.75))
	txt(Vector2(-text_width/2.,px*0.34),label,px,col,mono)
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

func plate(p: Vector2,label: String,col: Color,px: int=14) -> void:
	var width := sans.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	draw_rect(Rect2(p+Vector2(-5.,-px-1),Vector2(width+10.,px+7.)),Color(0.026,0.039,0.055,0.88))
	txt(p,label,px,col)

func menu_art() -> void:
	var planar: Array[Vector3] = []
	for point in field.SURVEY:
		planar.append(Vector3(point.x,0.,point.z))
	var junctions: Array[Vector3] = []
	for pair in [[1,3],[2,4]]:
		var a := planar[pair[0]]
		var b := planar[pair[1]]
		junctions.append(a.lerp(b,-a.z/(b.z-a.z)))
	var segments := [[planar[0],junctions[0]],[junctions[0],junctions[1]],[junctions[0],planar[1]],[junctions[0],planar[3]],[junctions[1],planar[2]],[junctions[1],planar[4]]]
	for pair in segments:
		var a: Vector3 = pair[0]
		var b: Vector3 = pair[1]
		dimension(field.view_pos(a),field.view_pos(b),"%.1f" % a.distance_to(b),PALE)
	for i in 5:
		var p: Vector3 = field.SURVEY[i]
		var icon: Vector2 = field.view_pos(p)
		if i != 0:
			dimension(field.view_pos(planar[i]),icon,"%+.1f" % p.y,WARM,14)
		var offset := Vector2(-39,-13) if i in [2,4] else Vector2(12,-11)
		plate(icon+offset,String.chr(65+i)+" 钟",WHITE,12)

func menu_ui() -> void:
	draw_rect(Rect2(0,0,378,720),Color("#0b0e15"))
	line(Vector2(377,0),Vector2(377,720),BORDER)
	draw_rect(Rect2(46,47,7,7),PALE)
	txt(Vector2(65,56),"HEIJUMP",16,PALE,mono)
	txt(Vector2(46,119),"冬冬营救行动",19,DIM)
	txt(Vector2(42,193),"和师父",64,WHITE,serif)
	txt(Vector2(42,260),"一起跳！",64,WHITE,serif)
	for i in 4:
		var rect := menu_rect(i)
		var hover := rect.has_point(mouse)
		draw_rect(rect,Color("#c9e7e5") if hover else (Color("#223039") if i == 0 else Color("#111720")))
		draw_rect(rect,(PALE if hover or i == 0 else BORDER),false,1.)
		var fg := INK if hover else WHITE
		txt(rect.position+Vector2(15,32),str(i+1),15,(INK if hover else PALE),mono)
		txt(rect.position+Vector2(42,33),Course.LABELS[i],20,fg)
		txt(rect.position+Vector2(201,32),["8 个落点","1 km","1 km","16 km"][i],13,(INK if hover else DIM))
		txt(rect.position+Vector2(268,32),"›",18,fg)
	button(MENU_STUDY,"不同高度怎么看波    H")
	line(Vector2(46,630),Vector2(336,630),BORDER)
	txt(Vector2(46,660),"鼠标点选模式，或按数字 1—4",14,DIM)
	txt(Vector2(414,52),"五钟空间测绘",20,WHITE,serif)
	txt(Vector2(414,77),"球面波场  /  线间读数",13,DIM)
	line(Vector2(412,644),Vector2(1242,644),BORDER)
	line(Vector2(414,674),Vector2(445,674),PALE,2.)
	txt(Vector2(454,680),"平面距离",14,PALE)
	line(Vector2(559,674),Vector2(590,674),WARM,2.)
	txt(Vector2(599,680),"垂直高差",14,WARM)
	txt(Vector2(1127,680),"单位   m",14,DIM)

func grid() -> void:
	var m = field.model
	var center: Vector3 = m.player
	var x0 := floorf(center.x/20.)*20.
	var z0 := floorf(center.z/20.)*20.
	var y: float = field.aiming_y if field.radar else 0.
	for region in 2:
		var bounds := region_bounds(z0,region)
		if bounds.y <= bounds.x:
			continue
		var points := PackedVector2Array()
		for corner in [Vector3(x0-220.,y,bounds.x),Vector3(x0+220.,y,bounds.x),Vector3(x0+220.,y,bounds.y),Vector3(x0-220.,y,bounds.y)]:
			points.append(field.view_pos(corner))
		var tint := Color("#291c22") if region==0 else Color("#192b3a")
		draw_colored_polygon(points,tint if field.radar else Color(RED if region==0 else BLUE,0.12))
	var col := Color(0.85,0.94,1.,0.20) if field.radar else Color(0.45,0.66,0.72,0.13)
	for i in range(-11,12):
		var x := x0+i*20.
		var z := z0+i*20.
		line(field.view_pos(Vector3(x,y,z0-220.)),field.view_pos(Vector3(x,y,z0+220.)),col)
		line(field.view_pos(Vector3(x0-220.,y,z)),field.view_pos(Vector3(x0+220.,y,z)),col)
	if absf(z0-Course.BAND_Z)<165.:
		var a: Vector2 = field.view_pos(Vector3(x0-230.,y,Course.BAND_Z))
		var b: Vector2 = field.view_pos(Vector3(x0+230.,y,Course.BAND_Z))
		line(a,b,Color(WARM,0.65),1.6)
		var pos: Vector2 = a.lerp(b,0.53)
		if in_field(pos):
			plate(pos + Vector2(10,-7),"红岩 / 蓝岩",WARM,13)

func region_bounds(z0: float,region: int) -> Vector2:
	# Use the same world-space boundary as Course.band, on either observation plane.
	return Vector2(maxf(z0-220.,Course.BAND_Z),z0+220.) if region==0 else Vector2(z0-220.,minf(z0+220.,Course.BAND_Z))

func sections() -> void:
	if field.slice_hold and absf(field.model.player.y-field.aiming_y)>0.01:
		draw_sections_at(field.model.player.y,true)
	draw_sections_at(field.aiming_y,false)

func draw_sections_at(alt: float,reference: bool) -> void:
	var m = field.model
	var here := Vector2(m.player.x,m.player.z)
	var closest := 20.*20.
	var readout := ""
	for idx in m.sources.size():
		var source: Vector3 = m.sources[idx]
		var flat := Vector2(source.x,source.z)
		var dist := here.distance_to(flat)
		var near3d := Vector3(m.player.x,alt,m.player.z).distance_to(source)
		var nearest := clampi(roundi((m.wave_age-near3d/Course.SPEED)/Course.PERIOD),0,maxi(0,floori(m.wave_age/Course.PERIOD)))
		for emission in range(maxi(0,nearest-2),nearest+3):
			var radius: float = (m.wave_age-Course.PERIOD*emission)*Course.SPEED
			var r := Course.slice_radius(radius,alt-source.y)
			if r < 0.:
				continue
			if r < 0.001:
				var contact: Vector2 = field.view_pos(Vector3(source.x,alt,source.z))
				draw_circle(contact,3.,DIM if reference else WHITE)
				if field.slice_hold and not reference and mouse.distance_squared_to(contact)<closest:
					closest = mouse.distance_squared_to(contact)
					readout = "%s 钟 · 刚到本层，截面是一个点" % String.chr(65+idx)
				continue
			if absf(r-dist)>250.:
				continue
			var center_angle := (here-flat).angle()
			var arc := PI if dist < 210. else minf(PI,asin(minf(1.,210./dist))*1.18)
			var points := PackedVector2Array()
			var count := clampi(ceili(2.*arc*r/3.5),16,250)
			for k in count+1:
				var angle := center_angle-arc+2.*arc*k/count
				var pos := Vector3(flat.x+r*cos(angle),alt,flat.y+r*sin(angle))
				points.append(field.view_pos(pos))
			if reference:
				var dashes := PackedVector2Array()
				for k in range(0,points.size()-1,2):
					dashes.append(points[k])
					dashes.append(points[k+1])
				draw_multiline(dashes,Color(PALE,0.58),1.2,true)
				continue
			var tint := Color(0.95,0.98,1.,0.95 if field.radar or field.slice_hold else 0.42)
			draw_polyline(points,tint,1.45,true)
			if field.slice_hold and in_field(mouse):
				for k in points.size()-1:
					var mark := Geometry2D.get_closest_point_to_segment(mouse,points[k],points[k+1])
					var separation := mouse.distance_squared_to(mark)
					if separation<closest:
						closest = separation
						readout = "%s 钟 · 层差 %+.0f m · 波圈半径 %.1f m" % [String.chr(65+idx),alt-source.y,r]
	if not readout.is_empty():
		plate(Vector2(clampf(mouse.x+13.,25.,988.),clampf(mouse.y-12.,93.,600.)),readout,WARM,15)

func beacon(p: Vector2,color: Color) -> void:
	circle_line(p,13., color,1.8)
	circle_line(p,19.,Color(color,0.42))
	diamond(p,3.5,color)

func game_map() -> void:
	var m = field.model
	grid()
	sections()
	for i in m.sources.size():
		var p: Vector2 = field.view_pos(m.sources[i])
		if in_field(p):
			if field.radar:
				diamond(p,4.,WHITE)
			plate(p+Vector2(11,-8),"%s 钟 · 层差 %+.0f m" % [String.chr(65+i),field.aiming_y-m.sources[i].y],PALE,13)
	for i in range(1,m.trail.size()):
		line(field.view_pos(m.trail[i-1]),field.view_pos(m.trail[i]),Color(PALE,0.68),1.6)
	for hole in m.holes:
		var pos: Vector2 = field.view_pos(hole.pos)
		circle_line(pos,8.,RED if hole.wrong else WARM,1.5)
		if hole.wrong:
			plate(pos+Vector2(11,21),"待补洞",RED,12)
	var here: Vector2 = field.view_pos(m.player)
	var objective: Vector3 = m.target if m.mode==0 else m.goal
	var target: Vector2 = field.view_pos(objective)
	if m.mode == 0 and not m.matched_target:
		var flat := Vector3(objective.x,m.player.y,objective.z)
		var foot: Vector2 = field.view_pos(flat)
		dimension(here,foot,"%.1f m" % m.player.distance_to(flat),PALE)
		if m.height_lesson():
			var rise: float = objective.y-m.player.y
			if not field.radar and target.distance_to(foot)>3.:
				circle_line(foot,4.,PALE)
				draw_dashed_line(foot,target,WARM,1.4,4.)
				line(foot-Vector2(6,0),foot+Vector2(6,0),PALE)
			plate(target+Vector2(23,-16),"高差  %+.0f m" % rise,WARM,14)
	if Rect2(27,83,1226,526).has_point(target):
		beacon(target,WARM)
		plate(target+Vector2(23,5),"目标" if m.mode==0 else "终点",WARM)
	else:
		var dir := here.direction_to(target)
		var edge := here + dir * minf(242./maxf(0.01,absf(dir.y)),470./maxf(0.01,absf(dir.x)))
		var side := dir.orthogonal()
		draw_colored_polygon(PackedVector2Array([edge+dir*8.,edge-dir*5.+side*5.,edge-dir*5.-side*5.]),WARM)
		plate(edge+Vector2(11,4),"%s %.0f m" % ["目标" if m.mode==0 else "终点",m.player.distance_to(objective)],WARM,13)
	draw_circle(here,8.,INK)
	circle_line(here,8.,PALE,1.6)
	draw_circle(here-Vector2(2,0),2.8,WHITE)
	draw_circle(here+Vector2(3,0),1.9,WARM)
	if field.pulse>0.:
		circle_line(here,8.+(0.38-field.pulse)*24.,Color(PALE,field.pulse/0.38))
	plate(here+Vector2(12,24),"小黑 · 无限",PALE,12)
	if field.valid_pointer and m.state=="play" and not field.paused and not field.slice_hold:
		var dest: Vector2 = field.view_pos(field.aim)
		var d: float = m.player.distance_to(field.aim)
		var height_ok: bool = not m.height_lesson() or absf(field.aim.y-m.target.y)<=Course.HEIGHT_EPS
		var accent := PALE if d <= m.budget+0.003 and m.lock<0.001 and height_ok else RED
		if dest.distance_to(here)>18. and (m.mode!=0 or dest.distance_to(target)>6.):
			dimension(here,dest,"%.1f m" % d,accent)
		circle_line(dest,6.,accent)
		line(dest-Vector2(9,0),dest-Vector2(4,0),accent)
		line(dest+Vector2(4,0),dest+Vector2(9,0),accent)
		if m.mode != 0 and d > 3. and not m.sources.is_empty():
			var arrival: float = m.eta(field.aim)
			var unsafe := false
			for source: Vector3 in m.sources:
				if m.struck(field.aim,source,m.wave_age,m.wave_age+Course.REFILL):
					unsafe = true
					break
			var label := "落点将触波" if unsafe else "落点 %.1f s 后过波" % arrival
			var tag := Vector2(clampf(dest.x+12.,18.,1120.),clampf(dest.y+24.,92.,604.))
			plate(tag,label,RED if unsafe else PALE,13)

func height_panel() -> void:
	var m = field.model
	var rise: float = m.target.y-m.player.y
	var aim_rise: float = field.aiming_y-m.player.y
	var delta: float = m.target.y-field.aiming_y
	var aligned := absf(delta) <= Course.HEIGHT_EPS
	var direction := "上" if delta > 0. else "下"
	txt(Vector2(42,115),"判读高度" if m.hits<4 else "独立练习 · 判读高度",20,WHITE)
	txt(Vector2(270,114),"第 %d / 4 跳" % (m.hits-1),14,PALE)
	txt(Vector2(42,144),"侧视剖面 · 青线经过人物脚下",14,DIM)
	var base_y := 205.
	var pixels_per_m := 42./maxf(15.,maxf(absf(rise),absf(aim_rise)))
	var target_mark := Vector2(126,base_y-rise*pixels_per_m)
	var aim_mark := Vector2(155,base_y-aim_rise*pixels_per_m)
	draw_dashed_line(Vector2(47,base_y),Vector2(171,base_y),PALE,1.4,4.)
	draw_circle(Vector2(63,base_y),4.,PALE)
	line(Vector2(126,base_y),target_mark,WARM,1.4)
	circle_line(target_mark,6.,WARM,2.)
	diamond(aim_mark,4.5,WHITE)
	draw_dashed_line(target_mark,Vector2(155,target_mark.y),Color(WARM,0.65),1.,3.)
	var readings := [["人物",m.player.y,PALE],["目标",m.target.y,WARM],["瞄准",field.aiming_y,WHITE]]
	for i in readings.size():
		var y := 177.+29.*i
		txt(Vector2(190,y),readings[i][0],15,readings[i][2])
		txt(Vector2(255,y),"%+.0f m" % float(readings[i][1]),18,readings[i][2],mono)
	line(Vector2(42,259),Vector2(352,259),BORDER)
	var read_tip := "金圈比青线%s %.0f m。" % ["高" if rise > 0. else "低",absf(rise)]
	var control_tip := "滚轮向%s %d 格，再左键点金圈。" % [direction,ceili(maxf(0.,absf(delta)-Course.HEIGHT_EPS)/Course.HEIGHT_STEP)]
	if m.hits >= 4:
		read_tip = "看金圈在青线哪一侧，自行判断升降。"
		control_tip = "上滚升高，下滚降低，每格 %d m。" % int(Course.HEIGHT_STEP)
	if aligned:
		control_tip = "瞄准与目标同高，左键点金圈。"
	if m.matched_target:
		read_tip = "已到达目标高度。"
		control_tip = "旧洞回填后继续。"
	txt(Vector2(42,288),read_tip,16,WHITE)
	txt(Vector2(42,317),control_tip,15,PALE if aligned else WARM)
	button(LESSON_STUDY,"用同一道波比较不同高度   H")

func header() -> void:
	var m = field.model
	draw_rect(Rect2(0,0,1280,67),INK)
	line(Vector2(0,67),Vector2(1280,67),BORDER)
	draw_rect(Rect2(29,28,7,7),PALE)
	txt(Vector2(48,41),"HEIJUMP",17,PALE,mono)
	line(Vector2(144,20),Vector2(144,46),BORDER)
	txt(Vector2(165,43),Course.LABELS[m.mode],23,WHITE,serif)
	txt(Vector2(366,41),"%d m  /  %d m" % [maxi(0,roundi(-m.player.z)),roundi(-m.goal.z)] if m.mode!=0 else "目标   %d / 8" % m.hits,15,DIM)
	button(GAME_STUDY,"波面怎么看   H")
	button(Rect2(970,15,148,37),"立体视图   Tab" if field.radar else "俯视雷达   Tab")
	button(Rect2(1131,15,120,37),"暂停    Esc")
	var panel := lesson_panel()
	draw_rect(panel,Color(0.035,0.048,0.065,0.96))
	draw_rect(Rect2(panel.position,Vector2(3,panel.size.y)),WARM if m.mode==0 else PALE)
	if m.notice_time>0. and m.state=="play":
		plate(Vector2(37,panel.end.y+25.),m.note,WARM,15)
	if m.height_lesson():
		height_panel()
		return
	var title: String
	var instruction: String
	var detail: String
	if m.mode==0:
		title = "点击瞬移" if m.hits<2 else "换材回填"
		instruction = "左键点击金色目标圈。" if m.hits<2 else "按出发区选材料，按 B 切换红 / 蓝。"
		detail = "无波训练区   ·   %d / 8" % m.hits
	else:
		title = "球波间歇   %.1f s" % maxf(0.,m.quiet) if m.mode==3 and m.phase==1 else ("单钟波场" if m.sources.size()==1 else "五钟交叠波场")
		instruction = "滚轮换层，指向白线看钟号与半径。" if field.slice_hold else "滚轮选层，白线是这一高度的波圈。"
		detail = "实线是观察层，虚线是脚下层。" if field.slice_hold else ("最近球波抵达   %.1f s" % m.eta(m.player) if m.sources.size()>0 else "等待五钟启动")
		button(HOLD_BUTTON,"继续行动   空格" if field.slice_hold else "定格对比波面   空格",field.slice_hold)
	txt(Vector2(42,114),title,19,WHITE)
	txt(Vector2(42,145),instruction,15,WHITE)
	txt(Vector2(42,173),detail,14,PALE)

func instruments() -> void:
	var m = field.model
	draw_rect(Rect2(0,624,1280,96),INK)
	line(Vector2(0,624),Vector2(1280,624),BORDER)
	for x in [235.,505.,703.,901.]:
		line(Vector2(x,643),Vector2(x,697),BORDER)
	txt(Vector2(30,651),"瞬移体力",14,DIM)
	txt(Vector2(30,680),"%.1f / 50 m" % m.budget,22,WHITE,mono)
	draw_rect(Rect2(31,692,165,3),BORDER)
	draw_rect(Rect2(31,692,165*m.budget/50.,3),PALE)
	if material_unlocked():
		txt(Vector2(257,651),"脚下岩层   /   旧洞",14,DIM)
		txt(Vector2(257,681),"%s    ·    %s" % ["红岩" if m.band(m.player)==0 else "蓝岩","已填好" if m.holes.is_empty() else ("%d 处待填" % m.holes.size())],19,RED if m.band(m.player)==0 else BLUE)
		txt(Vector2(525,651),"回填材料    [ B ]",14,DIM)
		draw_circle(Vector2(532,675),6.,RED if m.material==0 else BLUE)
		txt(Vector2(548,682),"红岩材料" if m.material==0 else "蓝岩材料",19,WHITE)
	else:
		txt(Vector2(257,651),"本步练习",14,DIM)
		txt(Vector2(257,681),"判断高度" if height_unlocked() else "点击金圈",19,WHITE)
	if height_unlocked():
		txt(Vector2(725,651),"瞄准高度   滚轮 %d m/格" % int(Course.HEIGHT_STEP),14,DIM)
		txt(Vector2(725,682),"%+.0f m" % field.aiming_y,23,WARM,mono)
	txt(Vector2(923,651),"波面已定格   ·   空格继续" if field.slice_hold else "左键  瞬移     中键拖动  旋转",14,DIM)
	txt(Vector2(923,682),"%03d 跳     %02d:%02d" % [m.jumps,int(m.time/60),int(m.time)%60],19,PALE)

func dialog() -> void:
	var m = field.model
	draw_rect(Rect2(0,0,1280,720),Color(0.018,0.024,0.035,0.72))
	draw_rect(Rect2(410,222,460,260),PANEL)
	draw_rect(Rect2(410,222,460,260),BORDER,false,1.)
	txt(Vector2(458,269),Course.LABELS[m.mode],16,PALE)
	var title := "行动暂停" if field.paused else ("训练完成" if m.state=="won" and m.mode==0 else ("成功抵达" if m.state=="won" else "行动暴露"))
	txt(Vector2(456,326),title,38,WHITE,serif)
	var message := "继续后从当前落点恢复。" if field.paused else (str(m.reason) if m.state=="lost" else "共 %d 跳，耗时 %.1f 秒。" % [m.jumps,m.time])
	txt(Vector2(459,365),message,16,DIM)
	button(Rect2(464,396,170,46),"继续行动" if field.paused else "再玩一次",true)
	button(Rect2(646,396,170,46),"返回选关")
