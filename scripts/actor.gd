extends Node3D
class_name Actor

## 共用控制点下的两名角色之一（参考站原版设定）。
## 两人共用同一个逻辑位置：小黑持有控制点、是唯一的位移执行者；
## 无限跟随控制点，不参与位移，只负责「吞噬造洞 + 1s 同质回填」的判定记账。
## 核心约束：无重力、无碰撞，只有"这一跳能不能站住"。

signal jumped(from: Vector3, to: Vector3, distance: float)
signal pending_started(target: Vector3, eta: float)
signal landed(pos: Vector3, blind: float)
signal stamina_denied(need: float, have: float)

const SPRITES := {
	"front": "res://assets/sprites/tu_front.png",
	"side": "res://assets/sprites/tu_side.png",
	"back": "res://assets/sprites/tu_back.png",
}

var def: Dictionary = {}
var home := Vector3.ZERO
var backfill := 0.0             # >0 表示旧洞仍在回填，不能起跳
var jumps := 0
var alive := true
var rescued := false
var extracted := false         # 已踩到接应点，脱离波场等待同伴
var facing := Vector3.FORWARD

var pending := false            # 遗留：长延迟角色起跳后的等待期（本版无长延迟角色）
var pending_left := 0.0
var pending_target := Vector3.ZERO

var anchor_on := false          # 遗留：绝对信标（共用控制点后不参与判定）
var anchor_pos := Vector3.ZERO

# 体力（仅 def 里给到 stamina_max 的角色生效，本工程为小黑）
# 距离预算制：stamina 的数值直接等于"还能瞬移多少米"，不是"还能跳几次"
var stamina := 0.0
var stamina_max := 0.0
var stamina_regen := 0.0
var stamina_denied_t := 0.0     # 体力不足提示的剩余驻留时间

## 旧空腔清单（由持有控制点的角色记账）：
## {pos, left, fill, wrong, patched, patch_count, r}
var sites: Array = []

var _peer_anchor_on := false
var _peer_anchor := Vector3.ZERO
var _sprite: Sprite3D
var _tex: Dictionary = {}
var _anim := 0.0
var _pulse: MeshInstance3D
var _pulse_t := -1.0
var _halo: MeshInstance3D
var _base_offset := 256.0
var _ring_mat: StandardMaterial3D
var _charge: MeshInstance3D
var last_cavity: Dictionary = {}   # 最近一次造洞（供 HUD 显示同质/异质）

func setup(actor_def: Dictionary) -> void:
	def = actor_def.duplicate(true)
	stamina_max = float(def.get("stamina_max", 0.0))
	stamina_regen = float(def.get("stamina_regen", 0.0))
	stamina = stamina_max
	stamina_denied_t = 0.0
	if _sprite:
		_tint()

func _ready() -> void:
	for k in SPRITES.keys():
		_tex[k] = load(SPRITES[k])

	_sprite = Sprite3D.new()
	_sprite.texture = _tex["front"]
	_sprite.pixel_size = 0.0125
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.render_priority = 1
	_base_offset = float(_tex["front"].get_height()) * 0.5
	_sprite.offset = Vector2(0, _base_offset)
	add_child(_sprite)

	_halo = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 3.2
	tor.outer_radius = 4.2
	tor.rings = 40
	tor.ring_segments = 8
	_halo.mesh = tor
	_halo.rotation_degrees = Vector3(90, 0, 0)
	_halo.position = Vector3(0, 0.15, 0)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.albedo_color = Color(0.55, 1.0, 0.85)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(0.35, 0.95, 0.75)
	_ring_mat.emission_energy_multiplier = 1.6
	_halo.material_override = _ring_mat
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halo)

	# 造洞充能环：位移执行前用它提示"空腔正在成腔"
	_charge = MeshInstance3D.new()
	var ct := TorusMesh.new()
	ct.inner_radius = 5.0
	ct.outer_radius = 5.6
	ct.rings = 36
	ct.ring_segments = 6
	_charge.mesh = ct
	_charge.rotation_degrees = Vector3(90, 0, 0)
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.albedo_color = Color(1.0, 0.85, 0.4, 0.8)
	cm.emission_enabled = true
	cm.emission = Color(1.0, 0.8, 0.3)
	cm.emission_energy_multiplier = 2.0
	_charge.material_override = cm
	_charge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_charge.visible = false
	add_child(_charge)

	_pulse = MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 24
	sp.rings = 12
	_pulse.mesh = sp
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.albedo_color = Color(0.45, 1.0, 0.85, 0.5)
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	pm.no_depth_test = true
	_pulse.material_override = pm
	_pulse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pulse.visible = false
	add_child(_pulse)

	_tint()

func _tint() -> void:
	if _sprite == null or def.is_empty():
		return
	var col: Color = def.get("color", Color.WHITE)
	_sprite.modulate = col.lerp(Color.WHITE, 0.25)
	_sprite.scale = Vector3.ONE * (1.12 if holds_control() else 1.0)
	if _ring_mat:
		_ring_mat.emission = col
		_ring_mat.albedo_color = col

# ---------------------------------------------------------------- 分工

## 是否持有共用控制点（唯一的位移执行者 = 小黑）
func holds_control() -> bool:
	return bool(def.get("control", false))

## 是否能位移/传送（无限为 false）
func is_teleporter() -> bool:
	return bool(def.get("teleport", false))

func jump_range() -> float:
	if not is_teleporter():
		return 0.0
	return float(def.get("range", 58.0))

func delay() -> float:
	return float(def.get("delay", 0.0))

func has_anchor() -> bool:
	return bool(def.get("anchor", false))

## 该角色是否受体力约束（无限为 false）
func has_stamina() -> bool:
	return stamina_max > 0.0 and stamina_regen > 0.0

func stamina_ratio() -> float:
	if not has_stamina():
		return 1.0
	return clampf(stamina / stamina_max, 0.0, 1.0)

## 当前体力预算 = 本次最多还能瞬移多少米
func stamina_budget() -> float:
	if not has_stamina():
		return jump_range()
	return maxf(0.0, stamina)

## 这点距离的传送是否付得起（距离预算制：按实际瞬移距离扣）
func can_afford(dist: float) -> bool:
	if not has_stamina():
		return true
	return stamina >= dist - 0.0001

## 体力是否还剩得下最小一跳
func stamina_ready() -> bool:
	if not has_stamina():
		return true
	return stamina >= LevelData.STAMINA_MIN_JUMP - 0.0001

func _spend_stamina(dist: float) -> void:
	if has_stamina():
		# 按 0.1m 记账：扣掉的正是这一跳的实际瞬移距离
		stamina = maxf(0.0, stamina - snappedf(maxf(0.0, dist), 0.1))

func reset_to(p: Vector3) -> void:
	position = p
	home = p
	backfill = 0.0
	jumps = 0
	alive = true
	rescued = false
	extracted = false
	pending = false
	pending_left = 0.0
	stamina = stamina_max
	stamina_denied_t = 0.0
	sites.clear()
	last_cavity = {}
	anchor_on = false
	anchor_pos = Vector3.ZERO
	_pulse_t = -1.0
	if _pulse:
		_pulse.visible = false

## 救援瞬间开通撤离窗口：清掉回填冷却，允许立刻起跳
func open_rescue_window() -> void:
	backfill = 0.0
	pending = false
	pending_left = 0.0

func can_jump() -> bool:
	return is_teleporter() and alive and not pending and backfill <= 0.0 and stamina_ready()

## 遗留接口：共用控制点后不再有同伴锚点，保留以免旧引用报错
func set_peer_anchor(on: bool, p: Vector3) -> void:
	_peer_anchor_on = on
	_peer_anchor = p

func peer_covers(p: Vector3) -> bool:
	return _peer_anchor_on and p.distance_to(_peer_anchor) <= LevelData.ANCHOR_RADIUS

func blind_radius(at: Vector3) -> float:
	if peer_covers(at):
		return 0.0
	return float(def.get("blind", 0.0))

## 旧空腔回填耗时（= 同质回填窗口 1s）
func backfill_time(at: Vector3) -> float:
	return LevelData.FILL_TAU

## 亮一次"体力不足"并广播
func _deny_stamina(need: float, have: float) -> void:
	stamina_denied_t = LevelData.STAMINA_DENY_HINT
	stamina_denied.emit(need, have)

# ---------------------------------------------------------------- 造洞 / 位移

## 一次跳波 = 无限在此吞噬造洞（2m 球形空腔）→ 小黑把两人整体传送过去。
## fill 是当前填充物类型；与出发处所在岩带不同质时，这个空腔永远填不实（需按 F 补填）。
func try_teleport(target: Vector3, fill: String) -> bool:
	if not can_jump():
		if alive and not pending and backfill <= 0.0 and not stamina_ready():
			_deny_stamina(LevelData.STAMINA_MIN_JUMP, stamina)
		return false
	var from := position
	var d := from.distance_to(target)
	if d > jump_range() or d < 0.5:
		return false
	if not can_afford(d):
		_deny_stamina(d, stamina)
		return false
	_spend_stamina(d)

	var band := LevelData.stratum_at(from)
	var same := fill == band
	var cav := {
		"pos": from,
		"left": LevelData.FILL_TAU,
		"fill": fill,
		"band": band,
		"wrong": not same,
		"patched": false,
		"patch_count": 0,
		"r": LevelData.CAVITY_R,
	}
	sites.append(cav)
	last_cavity = cav

	position = target
	jumps += 1
	backfill = LevelData.FILL_TAU
	pending = false
	pending_left = 0.0
	_charge.visible = false
	_kick_pulse()

	if has_anchor():
		anchor_on = true
		anchor_pos = target

	landed.emit(target, 0.0)
	jumped.emit(from, target, d)
	return true

## 小黑传送回未回填的空洞补填：消耗一次传送、体力按 FILL_PATCH_COST 扣，
## 同一空洞只允许补填 1 次；补填成功即换成本岩带的同质填充物并重新计时 1s。
func patch_cavity(cav: Dictionary) -> bool:
	if not is_teleporter():
		return false
	if bool(cav.get("patched", false)):
		return false
	if int(cav.get("patch_count", 0)) >= LevelData.FILL_PATCH_LIMIT:
		return false
	if has_stamina() and stamina < LevelData.FILL_PATCH_COST - 0.0001:
		_deny_stamina(LevelData.FILL_PATCH_COST, stamina)
		return false
	if has_stamina():
		stamina = maxf(0.0, stamina - LevelData.FILL_PATCH_COST)
	cav["wrong"] = false
	cav["patched"] = true
	cav["patch_count"] = int(cav.get("patch_count", 0)) + 1
	cav["fill"] = str(cav.get("band", LevelData.stratum_at(cav["pos"])))
	cav["left"] = LevelData.FILL_TAU
	_kick_pulse()
	return true

## 未回填（异质/超时）的空洞数量
func unfilled_count() -> int:
	var n := 0
	for s in sites:
		if bool(s.get("wrong", false)):
			n += 1
	return n

func first_unfilled() -> Dictionary:
	for s in sites:
		if bool(s.get("wrong", false)):
			return s
	return {}

func _kick_pulse() -> void:
	_pulse_t = 0.0
	_pulse.visible = true
	_pulse.scale = Vector3.ONE
	_pulse.position = Vector3.ZERO

## 每帧：推进回填计时、空腔计时、体力回复、视觉
func tick(dt: float) -> void:
	if backfill > 0.0:
		backfill = maxf(0.0, backfill - dt)

	# 体力：每秒回复，上限封顶；不足提示倒计时
	if has_stamina() and stamina < stamina_max:
		stamina = minf(stamina_max, stamina + stamina_regen * dt)
	if stamina_denied_t > 0.0:
		stamina_denied_t = maxf(0.0, stamina_denied_t - dt)

	if pending:
		pending_left -= dt
		if pending_left <= 0.0:
			_commit(pending_target)

	for i in range(sites.size() - 1, -1, -1):
		var s: Dictionary = sites[i]
		# 异质空腔（无限忘换填充物）不会自己填实，必须按 F 补填
		if bool(s.get("wrong", false)):
			s["left"] = 0.0
			continue
		s["left"] = float(s["left"]) - dt
		if float(s["left"]) <= 0.0:
			sites.remove_at(i)

## 遗留：仍保留即时落地分支（本版没有长延迟角色，delay()=0 永远走不到）
func _commit(target: Vector3) -> void:
	var from := position
	var move_dir := target - from
	move_dir.y = 0.0
	if move_dir.length() > 0.01:
		facing = move_dir.normalized()
	position = target
	jumps += 1
	backfill = LevelData.FILL_TAU
	pending = false
	pending_left = 0.0
	_charge.visible = false
	_kick_pulse()
	landed.emit(target, 0.0)
	jumped.emit(from, target, from.distance_to(target))

## 定速飞行微调（只对持有控制点的角色调用）
func update_motion(dt: float, camera_basis: Basis, input_vec: Vector2, vert_axis: float) -> Vector3:
	if not alive:
		return Vector3.ZERO
	var flat := (camera_basis.x * input_vec.x + camera_basis.z * input_vec.y)
	flat.y = 0.0
	if flat.length() > 0.001:
		flat = flat.normalized()
		facing = flat
	var v := flat * LevelData.FLY_SPEED
	v.y = vert_axis * LevelData.VERT_SPEED
	position += v * dt
	position.x = clampf(position.x, -LevelData.AIRCLAMP_XZ, LevelData.AIRCLAMP_XZ)
	position.z = clampf(position.z, -LevelData.AIRCLAMP_XZ, LevelData.AIRCLAMP_XZ)
	position.y = clampf(position.y, LevelData.AIRCLAMP_Y.x, LevelData.AIRCLAMP_Y.y)
	_tick_visual(dt, flat, vert_axis)
	return flat

## 跟随角色（无限）只走视觉：不移动、只把朝向与动画跟住控制点
func animate_follow(dt: float) -> void:
	_tick_visual(dt, Vector3.ZERO, 0.0)

func _tick_visual(dt: float, flat: Vector3, vert_axis: float) -> void:
	if _sprite == null:
		return
	_anim += dt
	var moving := flat.length() > 0.01 or absf(vert_axis) > 0.01
	var bob := sin(_anim * 9.0) * (6.0 if moving else 2.0)
	_sprite.offset = Vector2(0, _base_offset + bob)

	var cam := get_viewport().get_camera_3d()
	var tex_key := "front"
	if cam:
		var to_cam := cam.global_position - global_position
		to_cam.y = 0.0
		if to_cam.length() > 0.01:
			var d := facing.normalized().dot(to_cam.normalized())
			if d > 0.45:
				tex_key = "front"
			elif d < -0.45:
				tex_key = "back"
			else:
				tex_key = "side"
	if _sprite.texture != _tex[tex_key]:
		_sprite.texture = _tex[tex_key]

	if _ring_mat:
		var unfilled := unfilled_count()
		if pending:
			var k := 1.0 - clampf(pending_left / maxf(delay(), 0.001), 0.0, 1.0)
			_ring_mat.emission = Color(1.0, 0.8, 0.3).lerp(Color(1.0, 0.95, 0.7), k)
			_ring_mat.albedo_color = Color(1.0, 0.85, 0.4)
			_halo.scale = Vector3(1.0 + k * 0.9, 1.0, 1.0 + k * 0.9)
		elif backfill > 0.0:
			# 回填进行中：按填充物颜色呼吸（红带 / 蓝带）
			var fc := LevelData.fill_color(str(last_cavity.get("fill", LevelData.FILL_RED)))
			_ring_mat.emission = fc
			_ring_mat.albedo_color = fc
			_halo.scale = Vector3(1.0 + 0.22 * sin(_anim * 26.0), 1.0, 1.0 + 0.22 * sin(_anim * 26.0))
		elif unfilled > 0:
			# 有空洞没填实：常亮橙红警示
			_ring_mat.emission = Color(1.0, 0.30, 0.22)
			_ring_mat.albedo_color = Color(1.0, 0.42, 0.30)
			_halo.scale = Vector3.ONE
		else:
			_ring_mat.emission = def.get("color", Color(0.35, 0.95, 0.75))
			_ring_mat.albedo_color = def.get("color", Color(0.55, 1.0, 0.85))
			_halo.scale = Vector3.ONE

	if pending:
		_charge.visible = true
		_charge.rotation_degrees.y += 220.0 * dt
		var s := 1.0 - clampf(pending_left / maxf(delay(), 0.001), 0.0, 1.0)
		_charge.scale = Vector3.ONE * (1.0 + 0.4 * sin(_anim * 12.0))
		var cm := _charge.material_override as StandardMaterial3D
		cm.albedo_color = Color(1.0, 0.85, 0.4, 0.35 + 0.5 * s)

	if _pulse_t >= 0.0:
		_pulse_t += dt
		var k2 := _pulse_t / 0.35
		if k2 >= 1.0:
			_pulse.visible = false
			_pulse_t = -1.0
		else:
			var sc := 1.0 + k2 * 26.0
			_pulse.scale = Vector3(sc, sc, sc)
			var pm := _pulse.material_override as StandardMaterial3D
			pm.albedo_color = Color(0.45, 1.0, 0.85, 0.55 * (1.0 - k2))

func set_danger(t: float) -> void:
	if _ring_mat == null or backfill > 0.0 or pending:
		return
	var base: Color = def.get("color", Color(0.35, 0.95, 0.75))
	if t <= 0.0:
		_ring_mat.emission = base
		_ring_mat.albedo_color = base
	else:
		_ring_mat.emission = base.lerp(Color(1.0, 0.22, 0.18), t)
		_ring_mat.albedo_color = base.lerp(Color(1.0, 0.35, 0.3), t)

func anchor_marker() -> Node3D:
	return null
