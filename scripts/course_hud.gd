extends "res://scripts/hud.gd"

const INK := Color(0.035, 0.065, 0.085, 0.96)
const TEXT := Color(0.9, 0.97, 1.0)
const MUTED := Color(0.64, 0.79, 0.84)
const MINT := Color(0.4, 0.96, 0.79)
const AMBER := Color(1.0, 0.78, 0.35)
const ALERT := Color(1.0, 0.49, 0.32)

var heading: Label
var objective: Label
var progress: ProgressBar
var material_label: Label
var required: Label
var material_status: Label
var distance_readout: Label
var distance_bar: ProgressBar
var stamina_readout: Label
var refill: Label
var instruction: Label
var warning: Label
var toast: Label
var menu: PanelContainer
var result_panel: PanelContainer
var result_title: Label
var result_text: Label
var retry: Button
var first_button: Button
var _screen := ""
var header_root: Control
var footer_root: Control
var marker_labels: Array[Label] = []
var materials_panel: Control
var controls_hint: Label
var source_hint: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var header := MarginContainer.new()
	header_root = header
	add_child(header)
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = 24
	header.offset_top = 24
	header.offset_right = -24
	_ignore(header)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	header.add_child(top)
	_ignore(top)
	var overview := _course_panel(top)
	overview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var summary := _column(overview)
	heading = _label(summary, "", 26, TEXT)
	objective = _label(summary, "", 18, AMBER)
	source_hint = _label(summary, "", 16, MUTED)
	progress = _bar(summary, MINT)
	var materials := _course_panel(top)
	materials_panel = materials
	materials.custom_minimum_size.x = 330
	var stack := _column(materials)
	material_label = _label(stack, "", 20, TEXT)
	required = _label(stack, "", 17, MUTED)
	material_status = _label(stack, "", 18, MINT)
	var footer := MarginContainer.new()
	footer_root = footer
	add_child(footer)
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 24
	footer.offset_right = -24
	footer.offset_top = -195
	footer.offset_bottom = -24
	_ignore(footer)
	var lower := HBoxContainer.new()
	lower.add_theme_constant_override("separation", 18)
	footer.add_child(lower)
	_ignore(lower)
	var meter := _course_panel(lower)
	meter.custom_minimum_size.x = 420
	var meter_stack := _column(meter)
	distance_readout = _label(meter_stack, "", 28, MINT)
	distance_bar = _bar(meter_stack, MINT)
	stamina_readout = _label(meter_stack, "", 18, TEXT)
	refill = _label(meter_stack, "", 18, MUTED)
	var help := _course_panel(lower)
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var help_stack := _column(help)
	instruction = _label(help_stack, "", 20, TEXT, true)
	warning = _label(help_stack, "", 18, ALERT, true)
	controls_hint = _label(help_stack, "", 18, MUTED, true)
	toast = Label.new()
	add_child(toast)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast.offset_left = -480
	toast.offset_right = 480
	toast.offset_top = -248
	toast.offset_bottom = -208
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_font_size_override("font_size", 20)
	toast.add_theme_color_override("font_color", AMBER)
	toast.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06))
	toast.add_theme_constant_override("outline_size", 8)
	_ignore(toast)
	_build_menu()
	_build_result()

func _draw() -> void:
	pass

func _process(_dt: float) -> void:
	pass

func _ignore(control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _course_panel(parent: Node) -> PanelContainer:
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = INK
	box.border_color = Color(0.22, 0.38, 0.43)
	box.set_border_width_all(1)
	box.content_margin_left = 20
	box.content_margin_right = 20
	box.content_margin_top = 16
	box.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", box)
	parent.add_child(panel)
	_ignore(panel)
	return panel

func _column(parent: Node) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	parent.add_child(column)
	_ignore(column)
	return column

func _label(parent: Node, text: String, size: int, color: Color, wrap := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	_ignore(label)
	return label

func _bar(parent: Node, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 50
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.09, 0.18, 0.21)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	parent.add_child(bar)
	_ignore(bar)
	return bar

func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 46
	button.add_theme_font_size_override("font_size", 19)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _build_menu() -> void:
	menu = _course_panel(self)
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	menu.offset_left = -340
	menu.offset_right = 340
	menu.offset_top = -234
	menu.offset_bottom = 234
	menu.mouse_filter = Control.MOUSE_FILTER_STOP
	var stack := _column(menu)
	_label(stack, "和师父一起跳！", 32, TEXT)
	_label(stack, "鼠标选择落点，左键点一下就瞬移；训练会逐步引导。", 18, MUTED, true)
	first_button = _button(stack, "1  定点训练 · 跳进 50 米内的指定金圈", func(): game.start_course("training"))
	_button(stack, "2  单波练习 · 1 公里", func(): game.start_course("single"))
	_button(stack, "3  五波练习 · 1 公里", func(): game.start_course("five"))
	_button(stack, "4  最终闯关 · 16 公里 / 单波 → 无波 → 五波", func(): game.start_course("mission"))
	_button(stack, "返回当前场景 · Esc", func(): game.resume_course())
	_label(stack, "训练分三步，每一步只显示当前要学的操作。", 17, AMBER, true)
	_label(stack, "最终关：9.5 公里后无波 6 秒，再进入五波。16 公里至少 320 跳。", 16, MUTED, true)

func _build_result() -> void:
	result_panel = _course_panel(self)
	result_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	result_panel.offset_left = -340
	result_panel.offset_right = 340
	result_panel.offset_top = -145
	result_panel.offset_bottom = 145
	result_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var stack := _column(result_panel)
	result_title = _label(stack, "", 30, TEXT)
	result_text = _label(stack, "", 19, AMBER, true)
	retry = _button(stack, "再试一次 · Enter", func(): game.start_course(game.course_mode))
	_button(stack, "选择其他模式 · Esc", func(): game.show_menu())

func present(data: Dictionary) -> void:
	heading.text = str(data["title"])
	source_hint.text = data["source_hint"]
	if data["mode"] == "training":
		objective.text = "%s · 距目标 %.1f 米" % [data["lesson_progress"], data["target_distance"]]
		if data["height_unlocked"]:
			objective.text += " · 高度差 %+.1f 米" % data["target_dy"]
		progress.value = float(data["hits"]) / 8.0 * 50.0
	else:
		objective.text = "%s · 距终点 %d 米 · %d 跳" % [data["phase"], data["remaining"], data["jumps"]]
		if data["quiet"] > 0.0:
			objective.text += " · %.1f 秒后五波启动" % data["quiet"]
		progress.value = float(data["progress"]) * 50.0
	material_label.text = "已选：" + str(data["material"])
	material_label.add_theme_color_override("font_color", data["material_color"].lightened(0.3))
	materials_panel.visible = data["material_unlocked"]
	required.text = "脚下%s → 用%s" % [data["region"], data["required"]]
	required.add_theme_color_override("font_color", data["region_color"].lightened(0.35))
	material_status.text = "匹配 · 可以自动填洞" if data["matching"] else "按 B 换成" + str(data["required"])
	material_status.add_theme_color_override("font_color", MINT if data["matching"] else ALERT)
	distance_readout.text = "落点 %.1f / 50 米" % data["distance"] if data["aim_valid"] else "移动鼠标选择落点"
	if data["backfill"] > 0.0:
		distance_readout.text = "回填中 · 暂不能起跳"
	elif data["stamina"] < 1.0:
		distance_readout.text = "体力恢复中 · 稍等再跳"
	if data["hollow"] > 0:
		distance_readout.text = "旧洞待补 · 按 B 换材料"
	distance_bar.value = data["distance"]
	stamina_readout.text = "当前可跳 %.1f 米" % data["stamina"]
	if not data["height_unlocked"]:
		stamina_readout.text = "当前可跳 %.1f 米 · 本步练习水平跳跃" % data["stamina"]
	if data["aim_valid"] and data["height_unlocked"]:
		stamina_readout.text = "落点高度 %.1f 米 · 当前可跳 %.1f 米" % [data["landing_height"], data["stamina"]]
	refill.text = "旧洞回填 · 剩余 %.1f 秒" % data["backfill"] if data["backfill"] > 0.0 else "回填完成 · 可以准备下一跳"
	if not data["material_unlocked"]:
		refill.text = "下一跳准备中 · 剩余 %.1f 秒" % data["backfill"] if data["backfill"] > 0.0 else "准备就绪 · 可以开始下一跳"
	if data["hollow"] > 0:
		refill.text = "未填旧洞 %d 个 · 换对材料后自动补洞" % data["hollow"]
	refill.add_theme_color_override("font_color", ALERT if data["hollow"] > 0 else MUTED)
	instruction.text = data["instruction"]
	controls_hint.text = data["controls"]
	warning.text = data["warning"]
	warning.visible = not warning.text.is_empty()
	toast.text = data["message"]
	menu.visible = data["screen"] == "menu"
	header_root.visible = not menu.visible
	footer_root.visible = not menu.visible
	toast.visible = not menu.visible
	result_panel.visible = data["screen"] in ["win", "lose"]
	result_title.text = "训练完成" if data["mode"] == "training" else "抵达终点"
	if data["screen"] == "lose":
		result_title.text = "被发现了，再试一次"
	result_text.text = str(data["result"]).split(" @t=")[0]
	if data["paused"]:
		toast.text = "已暂停 · 回到游戏窗口后继续"
	var markers: Array = data.get("markers", [])
	while marker_labels.size() < markers.size():
		var tag := Label.new()
		tag.add_theme_font_size_override("font_size", 20)
		tag.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.04))
		tag.add_theme_constant_override("outline_size", 8)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.size = Vector2(360, 35)
		add_child(tag)
		_ignore(tag)
		marker_labels.append(tag)
	for i in range(marker_labels.size()):
		var tag := marker_labels[i]
		tag.visible = i < markers.size() and data["screen"] == "play"
		if i < markers.size():
			tag.text = markers[i]["text"]
			tag.position = markers[i]["pos"] - Vector2(180, 38)
			tag.add_theme_color_override("font_color", markers[i]["color"])
	if data["screen"] != _screen:
		_screen = data["screen"]
		if menu.visible:
			first_button.grab_focus()
		elif result_panel.visible:
			retry.grab_focus()
		else:
			var focused := get_viewport().gui_get_focus_owner()
			if focused != null:
				focused.release_focus()


func blocks_world_click(point: Vector2) -> bool:
	return menu.visible or result_panel.visible or (header_root.visible and header_root.get_global_rect().has_point(point)) or (footer_root.visible and footer_root.get_global_rect().has_point(point))
