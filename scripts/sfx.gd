extends Node
class_name Sfx

## 程序化合成音效（跳 / 暴露 / 通关）。
##
## 全部波形在运行时用正弦 + 谐波 + 噪声现场算出 PCM 再包成 AudioStreamWAV：
## 工程内不加载任何音频文件、不引用参考站 plan5_bgm.mp3、不下载外链音频。
## 一键静音只停播放，不销毁流，恢复后立刻可用。

const MIX_RATE := 22050

var enabled := true

var _players: Dictionary = {}
var _streams: Dictionary = {}

func _ready() -> void:
	_streams["jump"] = _build("jump")
	_streams["caught"] = _build("caught")
	_streams["win"] = _build("win")
	for k in _streams.keys():
		var p := AudioStreamPlayer.new()
		p.name = "Sfx_" + str(k)
		p.stream = _streams[k]
		p.bus = "Master"
		p.volume_db = -7.0
		add_child(p)
		_players[k] = p

func set_enabled(on: bool) -> void:
	enabled = on
	if not on:
		for k in _players.keys():
			var p := _players[k] as AudioStreamPlayer
			if p != null and p.playing:
				p.stop()

func is_enabled() -> bool:
	return enabled

func play_sfx(kind: String) -> void:
	if not enabled:
		return
	var p := _players.get(kind, null) as AudioStreamPlayer
	if p == null:
		return
	p.stop()
	p.play()

# ---------------------------------------------------------------- 波形合成

func _build(kind: String) -> AudioStreamWAV:
	var dur := 0.16
	if kind == "caught":
		dur = 0.55
	elif kind == "win":
		dur = 0.80
	var n := int(MIX_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261126

	for i in range(n):
		var tt := float(i) / float(MIX_RATE)
		var u := float(i) / float(n)
		var v := 0.0
		if kind == "jump":
			# 起跳：520→980Hz 上滑短啁啾，指数衰减 + 二次谐波，听感是"轻快拔起"
			var f := lerpf(520.0, 980.0, u)
			var env := exp(-7.0 * u) * minf(1.0, u * 40.0)
			v = sin(TAU * f * tt) * 0.72 + sin(TAU * f * 2.0 * tt) * 0.18
			v *= env
		elif kind == "caught":
			# 暴露：240→70Hz 下滑方波 + 半频低音 + 噪点，撕裂感提示"被壳扫中"
			var f2 := lerpf(240.0, 70.0, u)
			var ph := TAU * f2 * tt
			var sq := signf(sin(ph))
			var env2 := exp(-3.2 * u) * minf(1.0, u * 25.0)
			v = (sq * 0.42 + sin(ph * 0.5) * 0.34 + rng.randf_range(-0.12, 0.12)) * env2
		else:
			# 通关：C5-E5-G5 三连琶音，每音自带衰减包络
			var notes := [523.25, 659.25, 783.99]
			var span := 0.22
			for j in range(notes.size()):
				var st0 := span * float(j)
				if tt < st0:
					continue
				var lu := (tt - st0) / span
				if lu > 2.6:
					continue
				var f3: float = notes[j]
				var env3 := exp(-3.0 * lu) * minf(1.0, lu * 30.0)
				v += (sin(TAU * f3 * tt) * 0.52 + sin(TAU * f3 * 2.0 * tt) * 0.16) * env3
		buf[i] = clampf(v, -1.0, 1.0)

	# 首尾 3ms 淡入淡出，避免起止爆音
	var fade := int(MIX_RATE * 0.003)
	for i in range(mini(fade, n)):
		var k := float(i) / float(maxi(fade, 1))
		buf[i] *= k
		buf[n - 1 - i] *= k

	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		data.encode_s16(i * 2, int(round(buf[i] * 32000.0)))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav
