extends Node3D
class_name CameraRig

## 第三人称轨道相机：右键/中键拖动旋转，滚轮推拉。
## 默认斜俯视角，保证 300m 尺度的波场能一眼看清。

var target: Node3D
var yaw := 0.0                 # 绕 Y
var pitch := 0.86              # 正值 = 俯视（相机在目标上方）
var distance := 215.0
var height_bias := 0.0

var _dragging := false
var _cam: Camera3D

func _ready() -> void:
	_cam = Camera3D.new()
	_cam.fov = 62.0
	_cam.near = 0.5
	_cam.far = 2400.0
	_cam.current = true
	add_child(_cam)
	_apply()

func set_target(n: Node3D) -> void:
	target = n
	_apply()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = clampf(distance * 0.88, 40.0, 420.0)
			_apply()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = clampf(distance / 0.88, 40.0, 420.0)
			_apply()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		yaw -= mm.relative.x * 0.006
		pitch = clampf(pitch + mm.relative.y * 0.005, 0.16, 1.45)
		_apply()

func update_follow(dt: float) -> void:
	if target == null:
		return
	var want := target.global_position + Vector3(0, 4.0, 0)
	global_position = global_position.lerp(want, clampf(dt * 7.0, 0.0, 1.0))
	_apply()

## 立即对准目标（切关/重置时用，避免相机从上一个位置飞过去）
func snap() -> void:
	if target == null:
		return
	global_position = target.global_position + Vector3(0, 4.0, 0)
	_apply()

func _apply() -> void:
	if _cam == null:
		return
	var dir := Vector3(
		cos(pitch) * sin(yaw),
		sin(pitch),
		cos(pitch) * cos(yaw)
	)
	_cam.position = dir * distance + Vector3(0, height_bias, 0)
	_cam.look_at(global_position, Vector3.UP)

func basis_flat() -> Basis:
	# 供玩家移动用的水平基（忽略俯仰）
	var b := Basis.IDENTITY
	b = b.rotated(Vector3.UP, yaw)
	return b

func cam() -> Camera3D:
	return _cam
