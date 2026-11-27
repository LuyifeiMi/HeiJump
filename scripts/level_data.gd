class_name LevelData
extends RefCounted

## 玩法常量与关卡定义（数据驱动）。
##
## 数值来源：对本地镜像的参考站第 06 章「球波传送跳」原始数据做机制反推
## （五钟真实坐标与相位、每周期一壳的壳族模型、三维 1m 触壳判据、1s 旧洞闭锁、
##   58m/200m 双角色射程、0.8s 延迟与 ±1.6m 盲开偏差、15m 通关半径）。
## 全部代码独立重写，不含参考站任何源码片段；角色/地名/IP 均为本项目自有设定。

# ---- 波场 ----
const V_WAVE := 10.0              # 球面波速 m/s（所有钟一致）
const TOL_SAFE := 1.0             # 触壳判据：与任一球壳三维距离 <= 1m 即败露
const TOL_WINDOW := 1.35          # 选点余量：落点窗口内最小间隙需 > 此值
const SHELL_MAX_R := 2200.0       # 参与判定的最大壳半径
const SHELL_VISIBLE_R := 760.0    # 参与渲染的最大壳半径
const SHELL_FADE_R := 90.0
## 近场预警：球壳与某高度平面截出的水平圆半径小于此值时，说明壳刚"触地"，
## 该圆上的水平表观波速 = V * R / r 会远超 10m/s（r→0 时趋于无穷），
## 视觉上必须与远场的正常波环区分开（橙红预警环）。
const NEAR_WARN_R := 40.0
const RESCUE_DY := 15.0        # 壳从钟体喷出时的渐显距离
const PLANE_Y := 0.0              # 潜行层平面高度（叙事上为地下 -50m 层）

# ---- 位移 ----
const BACKFILL := 1.0             # 旧洞回填耗时 s（期间被扫中即暴露）
const FLY_SPEED := 9.0            # 定速微调飞行 m/s
const VERT_SPEED := 6.0           # 微调升降 m/s
const AIRCLAMP_XZ := 720.0        # 活动边界
const AIRCLAMP_Y := Vector2(-120.0, 140.0)

# ---- 体力（小黑专属 · 瞬移距离预算制）----
## 口径直接锚定参考站小黑设定：步长（射程）58m、极速节拍 3s 一跳。
## 体力不是"跳几次"的次数条，而是"还能瞬移多少米"的距离预算：
##   上限 = 射程 58（单位即米，1 点预算 = 1m 瞬移）
##   单次消耗 = 该次实际瞬移距离（m，按 0.1m 记账）
##   回复 = 58 / 3 ≈ 19.33 点/秒 → 满射程一跳清空后正好 3s 回满
## 于是"攒满一次满射程跳 = 3s"，与参考站小黑 58m 步长 · 3s 极速节拍同构。
## 全部数值集中在此处便于校准；无限（2P）不受体力约束（不消耗、不显示）。
const STAMINA_MAX := 58.0                     # = 小黑射程，单位 m
const STAMINA_REFILL_SECONDS := 3.0           # 满射程一跳的回满时长 s（参考站 3s 节拍）
const STAMINA_REGEN := STAMINA_MAX / STAMINA_REFILL_SECONDS   # ≈19.33 m/s
const STAMINA_REGEN_FULL := STAMINA_MAX / STAMINA_REGEN       # 3.0s 回满
const STAMINA_JUMP_INTERVAL := STAMINA_MAX / STAMINA_REGEN    # 满射程跳的稳态节拍 3.0s/跳
const STAMINA_MIN_JUMP := 1.0                 # 预算低于此值视为跳不动（<1m 位移无意义）
const STAMINA_DENY_HINT := 1.2    # 体力不足提示的驻留时长 s
const STAMINA_BOT_HOP := STAMINA_MAX * 0.85   # bot 目标步长：约 49m/跳，攒足再走（实测最优）

# ---- 双人协作 ----
const ANCHOR_RADIUS := 24.0       # 遗留：锚点信标作用半径（共用控制点改造后已不参与判定）
const ANCHOR_SAVE := 0.4          # 遗留：锚点折减回填时间（同上，保留常量以免外部引用报错）
const RESCUE_RADIUS := 15.0       # 距冬冬 15m 内判定救出

# ---- 共用控制点 · 吞噬造洞 · 同质回填 ----
## 参考站原版设定：两人共用一个控制点，无限「吞噬造洞 + 1s 同质回填」掩护，
## 由搭档（空间传送者·小黑）完成唯一的位移；空洞会反射撼地钟的震动波，
## 所以旧腔必须回填，且填充物必须与所在岩带同质。
##   安全净余量 s_margin ≥ v · τ_fill + r_cavity = 10 × 1.0 + 1.0 = 11 m
const TEAM_OFFSET_MAX := 0.8      # 两人渲染位置相对共用控制点的最大错开 m（不参与判定）
const CAVITY_R := 1.0             # 一次造洞 = 半径 1m（直径 2m）球形空腔
const FILL_TAU := 1.0             # 同质回填耗时 s（回填期内被波扫中即暴露）
const SAFE_MARGIN := V_WAVE * FILL_TAU + CAVITY_R   # = 11.0m 安全净余量
const FILL_RED := "red"           # 填充物：文白岩红带
const FILL_BLUE := "blue"         # 填充物：蓝带金刚岩
const FILL_PATCH_COST := 10.0     # 小黑补填一次的体力代价 m（等值于一次短距传送）
const FILL_PATCH_LIMIT := 1       # 同一空洞只允许补填 1 次，补填失败即永久暴露
const FILL_NAMES := {"red": "文白岩红带", "blue": "蓝带金刚岩"}
const ROCK_SWITCH_Z_FALLBACK := 0.0

## 岩层切换线：取 E 钟「红/蓝岩界」所在的 Z 线（对应原版「换蓝色带子」那条线）
static func rock_switch_z() -> float:
	for b in bell_base():
		if str(b["id"]) == "E":
			return float(b["pos"].z)
	return ROCK_SWITCH_Z_FALLBACK

## 该点所在岩带：切换线以北（z 更大）= 文白岩红带，以南 = 蓝带金刚岩
static func stratum_at(p: Vector3) -> String:
	return FILL_BLUE if p.z <= rock_switch_z() + 0.0001 else FILL_RED

static func fill_name(m: String) -> String:
	return str(FILL_NAMES.get(m, m))

static func fill_color(m: String) -> Color:
	return Color(0.30, 0.72, 0.98) if m == FILL_BLUE else Color(0.92, 0.42, 0.34)

# ---- 角色 ----
## 共用控制点分工（参考站原版）：
##   无限：吞噬造洞 + 1s 同质回填，不能位移（0m 射程，不能传送）。
##   小黑：唯一的位移执行者，单步 ≤58m，受距离预算制体力约束。
static func actor_defs() -> Dictionary:
	return {
		"xiaohei": {
			"id": "xiaohei",
			"name": "小黑",
			"tag": "唯一位移 · 空间传送",
			"range": 58.0,
			"delay": 0.0,
			"blind": 0.0,
			"backfill": 1.0,
			"color": Color(0.36, 0.95, 0.76),
			"sprite": "tu",
			"anchor": false,
			"control": true,          # 持有共用控制点，唯一可位移的角色
			"teleport": true,
			# 体力：短距高频的代价，距离预算制（上限 = 射程 58m，按实际瞬移距离扣减）
			"stamina_max": STAMINA_MAX,
			"stamina_regen": STAMINA_REGEN,
		},
		"wuxian": {
			"id": "wuxian",
			"name": "无限",
			"tag": "吞噬造洞 · 同质回填",
			"range": 0.0,             # 无位移能力（原版设定）
			"delay": 0.0,
			"blind": 0.0,
			"backfill": 1.0,
			"color": Color(1.0, 0.82, 0.42),
			"sprite": "tu",
			"anchor": false,
			"control": false,         # 跟随共用控制点，不独立位移
			"teleport": false,
			# 无限无体力条：他没有瞬移，体力规则不适用
			"stamina_max": 0.0,
			"stamina_regen": 0.0,
		},
	}

# ---- 五钟 ----
## 参考站原始坐标（x, y, z 高度）与相位，按 (x, z, -y) 转到 Godot。
static func bell_base() -> Array:
	var raw := [
		{"id": "A", "name": "地底核钟", "stratum": "蓝带金刚岩", "ref": Vector3(0, 0, 0), "phase": 0.0, "color": Color(0.22, 0.74, 0.97)},
		{"id": "B", "name": "深层核钟", "stratum": "蓝带金刚岩", "ref": Vector3(-35, -195, -80), "phase": 2.1, "color": Color(0.96, 0.62, 0.04)},
		{"id": "C", "name": "东翼红带钟", "stratum": "文白岩红带", "ref": Vector3(235, 55, 40), "phase": 4.6, "color": Color(0.20, 0.83, 0.60)},
		{"id": "D", "name": "北冠顶钟", "stratum": "近地表封锁层", "ref": Vector3(-120, 150, 90), "phase": 6.3, "color": Color(0.75, 0.52, 0.99)},
		{"id": "E", "name": "岩界渡钟", "stratum": "红/蓝岩界", "ref": Vector3(95, 110, -30), "phase": 8.0, "color": Color(0.98, 0.44, 0.52)},
	]
	var out: Array = []
	for b in raw:
		var r: Vector3 = b["ref"]
		out.append({
			"id": b["id"],
			"name": b["name"],
			"stratum": b["stratum"],
			"pos": Vector3(r.x, r.z, -r.y),
			"phase": float(b["phase"]),
			"color": b["color"],
		})
	return out

static func levels() -> Array:
	var base := bell_base()

	# 第一关：五钟同高（y=0），周期 20s，波长 200m，相位均分
	var l1: Array = []
	for i in range(base.size()):
		var b: Dictionary = base[i].duplicate()
		b["pos"] = Vector3(b["pos"].x, 0.0, b["pos"].z)
		b["phase"] = float(i) * 4.0
		l1.append(b)

	# 第二关：五钟真三维错落（0/-80/+40/+90/-30），周期 10s（λ=100m），原始采样相位
	var l2: Array = []
	for b in base:
		l2.append(b.duplicate())

	var spawn := Vector3(-150.0, 0.0, 250.0)      # 切入线落在五钟壳层覆盖圈内，进场即受压
	var exit_at := Vector3(150.0, 0.0, -250.0)    # 返程撤离接应点（对侧同距）
	# λ=100 的关卡壳层更密，切入/撤出点需避开 λ 整数倍（否则开局即贴壳）
	var spawn_narrow := Vector3(-150.0, 0.0, 250.0)
	var exit_narrow := Vector3(150.0, 0.0, -250.0)

	return [
		{
			"index": 1,
			"name": "第一关 · 同高五源",
			"subtitle": "五钟同高 z=0 · 周期 20s（λ=200m）。踩着壳间空隙逐跳推进，跳到冬冬 15m 内。",
			"clocks": l1,
			"period": 20.0,
			"spawn": spawn,
			"exit": exit_at,
			"goal": Vector3.ZERO,
			"grade": {"S": [10, 42.0], "A": [13, 55.0], "B": [18, 75.0]},
		},
		{
			"index": 2,
			"name": "第二关 · 异高五源终局",
			"subtitle": "五钟真三维错落（0 / -80 / +40 / +90 / -30m）· 周期 10s（λ=100m）· 五钟相位在 10s 内错峰（0 / 2.1 / 4.6 / 6.3 / 8.0s）。壳层比第一关密一倍，高度差让水平切面半径忽大忽小，死盯脚下 1s 回填进度。",
			"clocks": l2,
			"period": 10.0,
			"spawn": spawn,
			"exit": exit_at,
			"goal": Vector3.ZERO,
			"grade": {"S": [16, 62.0], "A": [21, 82.0], "B": [28, 110.0]},
		},
	]

static func grade_of(level: Dictionary, jumps: int, seconds: float) -> String:
	var g: Dictionary = level.get("grade", {})
	for key in ["S", "A", "B"]:
		if g.has(key):
			var lim: Array = g[key]
			if jumps <= int(lim[0]) and seconds <= float(lim[1]):
				return key
	return "C"

## 把参考站坐标系 (x, y, z=高度) 转成 Godot (x, z, -y)
static func ref_to_godot(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, z, -y)
