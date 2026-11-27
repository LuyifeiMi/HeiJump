extends Node3D
class_name Hunter

## 追捕者：只看见你 0.8s 前的位置，且每 0.8s 带 ±1.6m 盲差。
## 作用不是硬追而是施压——逼你别在原地磨。

var speed := LevelData.HUNTER_SPEED
var active := false
var catch_radius := LevelData.HUNTER_CATCH

var _history: Array = []      # [{t, pos}]
var _retarget := 0.0
var _jitter := Vector3.ZERO
var _goal := Vector3.ZERO
var _spin := 0.0

var _sprite: Sprite3D
var _ring: MeshInstance3D
var _mat: StandardMaterial3D

func _ready() -> void:
	var tex: Texture2D = load("res://assets/sprites/hunter_front.png")
	_sprite = Sprite3D.new()
	_sprite.texture = tex
	_sprite.pixel_size = 0.014
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.offset = Vector2(0, float(tex.get_height()) * 0.5)
	_sprite.modulate = Color(1.0, 0.75, 0.8)
	add_child(_sprite)

	_ring = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 4.2
	tor.outer_radius = 5.4
	tor.rings = 48
	tor.ring_segments = 8
	_ring.mesh = tor
	_ring.rotation_degrees = Vector3(90, 0, 0)
	_ring.position = Vector3(0, 0.2, 0)
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.albedo_color = Color(1.0, 0.3, 0.32)
	_mat.emission_enabled = true
	_mat.emission = Color(1.0, 0.25, 0.28)
	_mat.emission_energy_multiplier = 2.2
	_ring.material_override = _mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

func reset_to(p: Vector3) -> void:
	position = p
	_goal = p
	_history.clear()
	_retarget = 0.0
	_jitter = Vector3.ZERO
	active = true
	visible = true

func update_hunt(dt: float, world_t: float, player_pos: Vector3) -> void:
	if not active:
		return

	_history.append({"t": world_t, "pos": player_pos})
	while _history.size() > 2 and world_t - float(_history[0]["t"]) > 3.0:
		_history.pop_front()

	_retarget -= dt
	if _retarget <= 0.0:
		_retarget = LevelData.HUNTER_RETARGET
		_jitter = Vector3(
			randf_range(-LevelData.HUNTER_BLIND, LevelData.HUNTER_BLIND),
			randf_range(-LevelData.HUNTER_BLIND, LevelData.HUNTER_BLIND) * 0.5,
			randf_range(-LevelData.HUNTER_BLIND, LevelData.HUNTER_BLIND)
		)
		# 取 0.8s 前的历史位置
		var delayed := player_pos
		for i in range(_history.size() - 1, -1, -1):
			if world_t - float(_history[i]["t"]) >= LevelData.HUNTER_LAG:
				delayed = _history[i]["pos"]
				break
		_goal = delayed + _jitter

	var to := _goal - position
	var dist := to.length()
	if dist > 0.5:
		var step := minf(speed * dt, dist)
		position += to.normalized() * step

	_spin += dt * 2.4
	_ring.rotation_degrees = Vector3(90, 0, rad_to_deg(_spin))
	var pulse := 1.0 + 0.12 * sin(_spin * 3.0)
	_ring.scale = Vector3(pulse, 1.0, pulse)

func caught(player_pos: Vector3) -> bool:
	return active and position.distance_to(player_pos) <= catch_radius

func threat_level(player_pos: Vector3) -> float:
	var d := position.distance_to(player_pos)
	return clampf(1.0 - (d - catch_radius) / 90.0, 0.0, 1.0)
