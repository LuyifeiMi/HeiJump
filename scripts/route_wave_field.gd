extends "res://scripts/wave_field.gd"

## Long routes use the same |distance - radius| collision model and 10 m/s waves.
## Every rendered wave is an entire analytic 3D sphere, including its lower hemisphere.
var emission_epoch := 0.0
const FULL_SPHERE := preload("res://shaders/full_sphere_wave.gdshader")
const VISIBLE_SHELL_DISTANCE := 900.0
const MAX_NEAR_SHELLS := 2

func configure(entries: Array, at: Vector3, wave_period: float = 20.0, fixed_epoch: float = 0.0) -> void:
	emission_epoch = maxf(0.0, fixed_epoch)
	focus = at
	super.setup({"clocks": entries, "period": wave_period})
	_recompute()
	_refresh_shells()
	_refresh_rings()

func _radii_of(i: int, tt: float) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	if i < 0 or i >= clocks.size():
		return result
	var age := tt + emission_epoch - float(clocks[i]["phase"])
	if age < 0.0:
		return result
	var wavelength := period * LevelData.V_WAVE
	var radius := fposmod(age, period) * LevelData.V_WAVE
	var outer := age * LevelData.V_WAVE
	while radius <= outer + 0.001:
		if radius > 0.001:
			result.append(radius)
		radius += wavelength
	return result

func next_impact(pos: Vector3) -> Dictionary:
	var best := INF
	var clock_index := -1
	for i in range(clocks.size()):
		var distance := pos.distance_to(clocks[i]["pos"])
		var phase := float(clocks[i]["phase"])
		var first_arrival := phase - emission_epoch + distance / LevelData.V_WAVE
		var cycle := maxf(0.0, ceilf((t - first_arrival) / period))
		var delta := first_arrival + cycle * period - t
		if delta < best:
			best = maxf(0.0, delta)
			clock_index = i
	return {"delta": best, "clock": clock_index}

func _build_clock_body(clock: Dictionary) -> Node3D:
	var root := super._build_clock_body(clock)
	for child in root.get_children():
		if child is Label3D:
			child.visible = false
	var core := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 3.2
	sphere.height = 6.4
	core.mesh = sphere
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = clock["color"]
	material.emission_enabled = true
	material.emission = clock["color"]
	material.emission_energy_multiplier = 2.0
	core.material_override = material
	root.add_child(core)
	return root

func _build_shell(clock: Dictionary) -> MeshInstance3D:
	var shell := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	shell.mesh = quad
	shell.position = clock["pos"]
	shell.extra_cull_margin = 50000.0
	shell.ignore_occlusion_culling = true
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = FULL_SPHERE
	material.set_shader_parameter("wave_center", clock["pos"])
	material.set_shader_parameter("wave_color", clock["color"])
	shell.material_override = material
	add_child(shell)
	return shell

func _refresh_shells() -> void:
	var candidates: Array = []
	var active_count := 0
	for i in range(clocks.size()):
		var distance := focus.distance_to(clocks[i]["pos"])
		var selected: Array[float] = []
		for radius in _radius[i]:
			if radius >= 0.6 and absf(distance - radius) <= VISIBLE_SHELL_DISTANCE:
				selected.append(radius)
		selected.sort_custom(func(a: float, b: float) -> bool: return absf(distance - a) < absf(distance - b))
		selected.resize(mini(selected.size(), MAX_NEAR_SHELLS))
		candidates.append(selected)
		active_count += selected.size()
	var count := maxf(1.0, float(active_count))
	var gain := minf(1.0 / sqrt(count), 3.0 / count)
	for i in range(clocks.size()):
		var pool: Array = _shell_pool[i]
		var selected: Array = candidates[i]
		for j in range(pool.size()):
			var shell: MeshInstance3D = pool[j]
			shell.visible = j < selected.size()
			if not shell.visible:
				continue
			var material: ShaderMaterial = shell.material_override
			material.set_shader_parameter("wave_center", clocks[i]["pos"])
			material.set_shader_parameter("wave_radius", selected[j])
			material.set_shader_parameter("wave_color", _ring_color(clocks[i]["color"]))
			var gap := absf(focus.distance_to(clocks[i]["pos"]) - float(selected[j]))
			var proximity := 1.0 - smoothstep(50.0, 220.0, gap)
			var near_strength := 0.32 if float(selected[j]) > 1500.0 else 0.85
			material.set_shader_parameter("strength", lerpf(gain * 0.25, near_strength, proximity))
			material.set_shader_parameter("viewer_position", focus)

func _refresh_rings() -> void:
	if _ring_im == null:
		return
	_ring_im.clear_surfaces()
	_update_beacons()
