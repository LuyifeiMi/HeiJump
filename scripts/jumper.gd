extends Node3D
class_name Jumper

## 玩家（徒弟）：定速飞行微调 + 定距传送跳 + 落地回填。
## 不做法：无重力下坠、无地面碰撞，只有"这一跳能不能站住"。

signal jumped(from: Vector3, to: Vector3, distance: float)

const SPRITES := {
	"front": "res://assets/sprites/tu_front.png",
	"side": "res://assets/sprites/tu_side.png",
	"back": "res://assets/sprites/tu_back.png",
}

var home := Vector3.ZERO
var backfill := 0.0         # >0 表示回填中，不能跳
var jumps := 0
var alive := true
var facing := Vector3.FORWARD

var _sprite: Sprite3D
var _tex: Dictionary = {}
var _anim := 0.0
var _pulse: MeshInstance3D
var _pulse_t := -1.0
var _halo: MeshInstance3D
var _base_offset := 256.0

func _ready() -> void:
	for k in SPRITES.keys():
		_tex[k] = load(SPRITES[k])

	_sprite = Sprite3D.new()
	_sprite.texture = _tex["front"]
	_sprite.pixel_size = 0.0125
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.no_depth_test = false
	_sprite.render_priority = 1
	_base_offset = float(_tex["front"].get_height()) * 0.5
	_sprite.offset = Vector2(0, _base_offset)
	add_child(_sprite)

	# 落点/危险光晕（脚下环）
	_halo = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 3.4
	tor.outer_radius = 4.4
	tor.rings = 40
	tor.ring_segments = 8
	_halo.mesh = tor
	_halo.rotation_degrees = Vector3(90, 0, 0)
	_halo.position = Vector3(0, 0.15, 0)
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.albedo_color = Color(0.55, 1.0, 0.85)
	hm.emission_enabled = true
	hm.emission = Color(0.35, 0.95, 0.75)
	hm.emission_energy_multiplier = 1.6
	_halo.material_override = hm
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halo)

	# 传送瞬间的扩散脉冲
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

func reset_to(p: Vector3) -> void:
	position = p
	home = p
	backfill = 0.0
	jumps = 0
	alive = true
	_pulse_t = -1.0
	if _pulse:
		_pulse.visible = false

func can_jump() -> bool:
	return alive and backfill <= 0.0

## 定距传送：超出射程或回填未完成则拒绝
func try_jump(target: Vector3) -> bool:
	if not can_jump():
		return false
	var d := position.distance_to(target)
	if d > LevelData.RANGE or d < 0.5:
		return false
	var from := position
	position = target
	var move_dir := (target - from)
	move_dir.y = 0.0
	if move_dir.length() > 0.01:
		facing = move_dir.normalized()
	jumps += 1
	backfill = LevelData.BACKFILL
	_kick_pulse()
	jumped.emit(from, target, d)
	return true

func _kick_pulse() -> void:
	_pulse_t = 0.0
	_pulse.visible = true
	_pulse.scale = Vector3(1, 1, 1)
	_pulse.position = Vector3.ZERO

## 返回本帧移动方向（世界空间，已归一化，供朝向判断）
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

	position.x = clampf(position.x, -420.0, 420.0)
	position.z = clampf(position.z, -420.0, 420.0)
	position.y = clampf(position.y, -160.0, 180.0)

	if backfill > 0.0:
		backfill = maxf(0.0, backfill - dt)

	_tick_visual(dt, flat, vert_axis)
	return flat

func _tick_visual(dt: float, flat: Vector3, vert_axis: float) -> void:
	_anim += dt
	# 位移时轻微上下浮动
	var bob := sin(_anim * 9.0) * (6.0 if flat.length() > 0.01 or absf(vert_axis) > 0.01 else 2.0)
	_sprite.offset = Vector2(0, _base_offset + bob)

	# 三视图切换：以相机为参照的水平朝向
	var cam := get_viewport().get_camera_3d()
	var tex_key := "front"
	if cam:
		var to_cam := cam.global_position - global_position
		to_cam.y = 0.0
		if to_cam.length() > 0.01:
			to_cam = to_cam.normalized()
			var d := facing.normalized().dot(to_cam)
			if d > 0.45:
				tex_key = "front"
			elif d < -0.45:
				tex_key = "back"
			else:
				tex_key = "side"
	if _sprite.texture != _tex[tex_key]:
		_sprite.texture = _tex[tex_key]

	# 回填中：光晕变橙并呼吸
	var hm := _halo.material_override as StandardMaterial3D
	if backfill > 0.0:
		var k := backfill / LevelData.BACKFILL
		hm.emission = Color(1.0, 0.55, 0.2).lerp(Color(1.0, 0.9, 0.3), k)
		hm.albedo_color = Color(1.0, 0.7, 0.35)
		halo_scale(1.0 + 0.25 * sin(_anim * 26.0))
	else:
		hm.emission = Color(0.35, 0.95, 0.75)
		hm.albedo_color = Color(0.55, 1.0, 0.85)
		halo_scale(1.0)

	# 传送脉冲动画
	if _pulse_t >= 0.0:
		_pulse_t += dt
		var k2 := _pulse_t / 0.35
		if k2 >= 1.0:
			_pulse.visible = false
			_pulse_t = -1.0
		else:
			var s := 1.0 + k2 * 26.0
			_pulse.scale = Vector3(s, s, s)
			var pm := _pulse.material_override as StandardMaterial3D
			pm.albedo_color.a = 0.55 * (1.0 - k2)

func halo_scale(s: float) -> void:
	_halo.scale = Vector3(s, 1.0, s)

func set_danger(t: float) -> void:
	var hm := _halo.material_override as StandardMaterial3D
	if backfill > 0.0:
		return
	if t <= 0.0:
		hm.emission = Color(0.35, 0.95, 0.75)
		hm.albedo_color = Color(0.55, 1.0, 0.85)
	else:
		hm.emission = Color(0.35, 0.95, 0.75).lerp(Color(1.0, 0.25, 0.2), t)
		hm.albedo_color = Color(0.55, 1.0, 0.85).lerp(Color(1.0, 0.35, 0.3), t)
