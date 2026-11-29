---
AIGC:
    Label: "1"
    ContentProducer: 001191440300708461136T1XGW3
    ProduceID: a56f9206a4d0ca36c9be567d4febd43b_e3fa1804e91011f1b13a525400de85a5
    ReservedCode1: OE8h7Fc9n84KSlP2R/8XAOh+PoNxvB7xqxjh728/n5P0q2oaG88O0VhG1nK6Jy8SByFXIzNZXgxvS3UvZQOTN9vyVew2C8yljTMQ7YU8XjABO4Aa3ARw/GR6HnOZreqYSjRq0xc+Bme2GpfmwGmQ0YG2djfjfd/N5MB/s19LntP1CQ5o3VvkdUTFmMs=
    ContentPropagator: 001191440300708461136T1XGW3
    PropagateID: a56f9206a4d0ca36c9be567d4febd43b_e3fa1804e91011f1b13a525400de85a5
    ReservedCode2: OE8h7Fc9n84KSlP2R/8XAOh+PoNxvB7xqxjh728/n5P0q2oaG88O0VhG1nK6Jy8SByFXIzNZXgxvS3UvZQOTN9vyVew2C8yljTMQ7YU8XjABO4Aa3ARw/GR6HnOZreqYSjRq0xc+Bme2GpfmwGmQ0YG2djfjfd/N5MB/s19LntP1CQ5o3VvkdUTFmMs=
---

﻿---
AIGC:
    Label: "1"
    ContentProducer: 001191440300708461136T1XGW3
    ProduceID: a56f9206a4d0ca36c9be567d4febd43b_4094940fe90c11f1b13a525400de85a5
    ReservedCode1: gFia/pD1JCe1desdn2rX3dKjSRpoWFjXOPRa+SKKpw1vwgee65iTWpXJRvfJVmPUe6VsmKtZ0llJIFj0qPPRMfwQo2KwNXLt7kdcQLMf5h9IEAlgH53OSMDlqVl5D5ODkC7AUnwkex/95vDJOvBgGwLNcNTm0zs64K0SJkp1rzrW8UrohgsajiEgNq4=
    ContentPropagator: 001191440300708461136T1XGW3
    PropagateID: a56f9206a4d0ca36c9be567d4febd43b_4094940fe90c11f1b13a525400de85a5
    ReservedCode2: gFia/pD1JCe1desdn2rX3dKjSRpoWFjXOPRa+SKKpw1vwgee65iTWpXJRvfJVmPUe6VsmKtZ0llJIFj0qPPRMfwQo2KwNXLt7kdcQLMf5h9IEAlgH53OSMDlqVl5D5ODkC7AUnwkex/95vDJOvBgGwLNcNTm0zs64K0SJkp1rzrW8UrohgsajiEgNq4=
---





# 和师父一起跳！· 线间读数版

**[▶ 在浏览器里试玩「和师父一起跳！」](https://beeswaxcrazylover-design.github.io/HeiJump/)**

用电脑浏览器打开即可玩，推荐使用鼠标和键盘。按 **H** 看高差讲解，按 **1** 进入分步训练。

在球波扫到空洞之前选好落点、瞬移并完成回填。主菜单提供分步训练、单钟穿越、五钟穿越和 16 公里长线营救。第一次玩可以先按 **H** 打开「不同高度怎么看波」，再进入分步训练练习瞄准和换料。

## 启动修订版

用 Godot 4.7.2 打开仓库根目录的 `project.godot`，等待资源导入完成后按 **F5** 运行项目。也可以在仓库根目录执行以下命令。

```sh
godot --headless --path . --import
godot --path .
```

## 操作

| 操作 | 效果 |
| --- | --- |
| 鼠标移动、左键单击 | 瞄准落点并瞬移，单跳上限 50 米 |
| 滚轮上滚 / 下滚 | 瞄准高度每格升 / 降 1 米，细分滚动累计满一格后生效 |
| Tab | 切换立体视角与俯视雷达 |
| B | 按出发点岩层切换回填材料 |
| 空格 | 在穿越和营救关定格或恢复波场，在波形讲解中播放或暂停 |
| H | 打开或离开波形讲解 |

讲解默认停在发波后 5 秒。依次点选 0 米、+30 米和 −30 米，可以在同一时刻对照左侧球壳截面和右侧雷达波圈。点击雷达选取落点，拖动时间轴可查看波何时扫到该点。

## 验证

资源导入后，以下命令会检查分步训练、高差判断、滚轮刻度和波形截面，并用输入回放验证三条正式路线可以通关。

```sh
godot --headless --path . --script res://checks/verify.gd
```

## 发布网页版

上面的试玩链接由贡献者的 fork 托管。要在自己的仓库发布同一版本，在 **Settings → Pages → Source** 选择 **GitHub Actions**，然后在 **Actions → 发布网页版 → Run workflow** 运行一次。以后推送到 `main` 时会自动重新构建和部署，运行记录的 `github-pages` 环境会给出本站地址。

本地构建时安装 Godot 4.7.2 的导出模板，创建 `build/web` 目录，在仓库根目录依次执行 `godot --headless --import` 和 `godot --headless --export-release Web`。用 HTTP 静态服务器打开 `build/web/index.html`。Web 版使用单线程 WebAssembly、WebGL 2 和工程内的[中文字体](assets/fonts/OFL.txt)，引擎授权见 [Godot License](https://godotengine.org/license/)。

## 历史版本

原训练入口是 `main.tscn`，原双关原型入口是 `legacy.tscn`。原训练的操作见[训练与闯关说明](docs/training-course.md)。下文保留双关原型的玩法和历史验证记录。

3D 传送跳波原型，Godot 4.7 + GL Compatibility。两关均已可玩并自动化验证通过；功能与机制已与参考站第 06 章「球波传送跳」对齐（双关卡周期差异 / 近场预警环 / 双主题 / 程序化音效 / 跨关记录），代码与素材全部自研，不含参考站源码与音频。

## 运行

```
Godot_v4.7.2-stable_win64.exe --path E:\Iridescently\labs\hefu-jump-godot
```

## 操作

| 按键 | 作用 |
| --- | --- |
| 鼠标左键 | 朝准星落点传送（小黑射程 58m，按本次实际瞬移距离扣体力） |
| W / A / S / D | 水平飞行 |
| Space / Ctrl | 上升 / 下降 |
| `B` | 换填充物：文白岩红带 → 蓝带金刚岩（过岩层切换线后必须换） |
| `F` | 小黑折返回填上一个空洞（忘填 / 填错时的补救，消耗一次传送） |
| 2P（无限） | **不再有独立按键**：无限没有位移能力，全程钉在共点控制点上随小黑走 |
| `Tab` | 天眼（显示全部球壳与旧洞） |
| `Shift` | 慢放（波速 ×0.5） |
| `T` | 主题切换：深空雷达 ⇄ 工程蓝图 |
| `V` | 波场可见厚度两端快切：薄球带（6m）⇄ 全球面（4000m）（只改画面，判定不变；底部滑块可连续调） |
| `G` | 音效开 / 关（默认开） |
| `M` | 单人 / 双人切换 |
| `R` | 重开本关（关卡记录不丢） |
| `N` | 切换关卡（下一关 / 循环） |
| `Enter` | 开始 / 通关后重来 |

## 核心机制

### 双人共用一个控制点（本版新增，覆盖旧的"两人各自跳波"玩法）

- **一个控制点，两个人**：`game.gd` 的 `team_pos()` 就是全队唯一的位置。执行位移的只有小黑（`level_data.gd` 的 `actor_defs()` 里 `teleport = true`、射程 58m）；无限 `teleport = false`、`range = 0`，**没有任何位移能力**，位置由 `_sync_team()` 钉在控制点旁 ≤ `TEAM_OFFSET_MAX = 0.8m` 的站位微错开上——这 0.8m 只是渲染上不让人叠在一起，**判定、触壳、救出、撤离全部按 `team_pos()` 算**。
- **打的是配合，不是各跳各的**：无限负责"吞噬土、造洞、回填"，负责让两人有地方站；小黑负责"空间传送"，唯一能移动的人。所以任何一个人暴露都按**全员暴露**处理（`_drop()` 一次清全场），一人掉链子整队重来。

### 吞噬造洞 + 1 秒同质回填（安全净余量 11m 的来历）

- **一跳三步**：`try_teleport()` 里先把出发位置记成一个**球形空腔**（`CAVITY_R = 1.0m`，即 2m 直径），小黑再传送过去，旧空腔进入 `FILL_TAU = 1.0s` 回填倒数。
- **不填就是洞，洞会反射撼地钟震动波**：空腔在回填期内被球壳扫中即暴露；填错材质（填充物岩带 ≠ 该处岩带）时这回填**直接无效**，空腔变成"空洞未填"，一直挂在这个洞上，直到被补填或把人送走。
- **为什么是 11m**：`SAFE_MARGIN = V_WAVE × FILL_TAU + CAVITY_R = 10 × 1.0 + 1.0 = 11m`（`level_data.gd`）。含义是——落点离最近球壳至少 11m，才能在"造洞 1s 回填 + 2m 球腔边界"这两件事都做完之后仍不擦到任何一层壳。HUD 卡片里直接把这行公式写出来了。
- **两种岩石，一条切换线**：场景在地底，前段是**文白岩红带**（`FILL_RED`），过线后是**蓝带金刚岩**（`FILL_BLUE`）。切换线取 E 钟（红/蓝岩界）所在的 Z 线（`LevelData.rock_switch_z()`，兜底中段 `ROCK_SWITCH_Z_FALLBACK`），`stratum_at()` 按 Z 判岩带；开局填充物默认红带（`level_data.gd` 里 `fill_mat = stratum_at(spawn)`）。过了线 HUD 立刻提示「过线了，换蓝色带子」，按 `B` 换填充物；忘了换 → 造出的就是**异质空洞**。
- **忘了填，小黑自己折回去补**：`F`（或 bot 的 `_patch_first()`）让小黑回到第一个未填空洞上补填——`FILL_PATCH_COST = 10m` 体力、**同一个洞只允许补 1 次**（`FILL_PATCH_LIMIT`）；补成功则空腔转为实心、清除"未填"标记；补不成功或超过次数就**永久暴露**。HUD 常显「空洞未填 ×N / 空洞全部填实」+「F 补填（耗 10m 体力 · 每洞限 1 次）」。

### 波场可见厚度：连续滑块 + `V` 两端快切（判定不变）

- **一套判定，任意厚度**：`wave_field.gd` 用一个连续量 `slice_half`（相对玩家高度的半厚，单位米）描述可见范围；滑块 / 按键只改喂给球壳 shader 的 `slice_y` / `slice_half`，判定链（`gap_at()` / `window_gap()` / `next_impact()`）**一行未改**，`game.gd` 的触壳、造洞、救出、撤离全部照旧走三维球面距离 `abs(d - r)`。
- **薄端 `SLICE_HALF_MIN = 6m`**：只留玩家高度 ±6m 的一条薄球带，俯视就是一圈圈同心波环——踏脚石视角，不遮视野。
- **厚端 `SLICE_HALF_MAX = 4000m`**（大于 `SHELL_VISIBLE_R = 760m`，等于完全不做高度裁剪）：整颗球壳连穹顶都看得见，波是真正从钟体向外胀开的球面。
- **中间连续可调**：滑块比例与厚度用对数映射 `slice_ratio_to_half()` / `slice_half_to_ratio()`（6m → 4000m），默认 `SLICE_HALF_DEFAULT = 24m`；比例越过 `SLICE_GAIN_FROM = 0.55` 后由 `_slice_gain()` 把叠加亮度从 1.0 平滑压到 `GLOBAL_INTENSITY = 0.42`，避免几十层球面叠成一片白。比例 ≥ `SLICE_GLOBAL_AT = 0.96` 记为「全球面」。
- **HUD 可见滑块**：底部面板常显一条「波场可见厚度」轨道（6m / 100m / 500m 参考刻度 + 旋钮 + 实时读数「±24m 球带」「4000m 全球面」），轨道命中用 `hud.slice_slider_hit()` / `slice_slider_ratio()` 判定。
- **拖滑块不会误传送**：`_unhandled_input` 的左键分支先判 `hud.slice_slider_hit(p)`，命中则只置 `_slice_drag` 并取值、吞掉随后的 `InputEventMouseMotion`，松手才写盘；只有未命中轨道的点击才走原来的「朝准星落点传送」。
- **`V` 两端快切**：`toggle_wave_render()` 在当前 ≥ `SLICE_TOGGLE_SPLIT = 120m`（或已是全球面）时切薄端 6m，否则切厚端 4000m；切换后 2.5s 高亮提示，并同样写盘。
- **跨关 / 重开 / 重启动都保持**：`load_level()` 在 `wave.setup()` 重建壳池后 `_apply_wave_render()` 重压当前厚度；数值持久化在 `user://wave_slice.cfg`（`[wave] slice_half`，由 `_save_settings()` / `_load_settings()` 读写），`_ready()` 里先读盘再进关。
- **`--slice=` 启动参数**：`global` / `max` / `full` → 4000m，`slice` / `min` / `thin` → 6m，其余按米数解析；只影响本次运行、**不覆盖存档**。旧 `--render=slice/global` 仍兼容（等价于默认 24m / 全球面）。
- **同一高度切面的同心环**：全球面（`slice_is_global()`）时同高度远场环（`r > NEAR_WARN_R`）不再绘制，只保留近场橙红预警圈；薄带时行为不变。
- **回归证据**：`--slice=6` 与 `--slice=4000` 各跑一次 `--chain --bot`，两关结果逐字节一致（第一关 17 跳 / 30.4s / B，第二关 24 跳 / 38.2s / B），证明厚度只动画面、不动玩法。

### 其余世界规则

- 五座钟按圆环半径 140m 布置，各自周期性发射全球面波，球壳以 10 m/s 匀速扩张。
- 判定只看**三维球面距离**：`gap_at()` 取玩家到钟体的距离 `d` 与各壳半径 `r` 之差的绝对值 `|d − r|`，`≤ TOL_SAFE = 1m` 即暴露（回填期内容差放宽到 `TOL_WINDOW = 2.5m`），与当前可见厚度（滑块值）无关。
- **五钟错峰发射**：`phase` 表示"该钟首次发射时刻"，`t < phase` 时球壳尚未诞生、不参与判定与渲染。因此开局不会出现玩家一进场就被扫死的情况（此前 `fposmod(t-phase)` 会让开局继承 8s 相位，玩家 1.5s 内必死，已修正）。
- 第二关钟体异高（0 / -80 / 40 / 90 / -30m），玩家需靠升降在钟体高度间穿梭，落点必须与钟面同高才吃判定。
- **两关周期不同（关键差异）**：第一关 `period = 20s`（λ = 20×10 = **200m**），第二关 `period = 10s`（λ = **100m**）——第二关壳层密度翻倍、安全窗口减半。周期定义在 `level_data.gd` 的 `levels()` 里逐关给出，`wave_field.gd` 只读 `level["period"]`。
- **五钟相位错峰**：两关都按 `T/5` 均分错峰，保证 ≥5 个彼此独立的安全窗口：第一关相位 0 / 4 / 8 / 12 / 16s（T=20），第二关相位 0 / 2.1 / 4.6 / 6.3 / 8.0s（T=10，`bell_base()` 原始采样值）。
- **近场小半径壳预警环**：球壳与某高度平面截出的水平圆半径 r ≤ 40m（`LevelData.NEAR_WARN_R`）时，该处"刚触地"的水平表观波速 = V·R/r 会远超 10 m/s（r→0 时趋于无穷），这种瞬间扫过脚下的环画成**橙红呼吸环**并加粗；远离地面的正常波环保持钟色/主题色。潜行层地面另有一套 ≤40m 的橙红落点圈，玩家飞多高都能看到"该处壳已贴地"。
- **主题切换（T）**：两套配色 `深空雷达` / `工程蓝图`，同步改写环境背景色、环境光、雾色、太阳光色、地面网格 shader 的底色/细线/主线、球壳与波环基调；橙红预警环属安全提示，两套主题下都保持橙红。只改视觉，不影响任何判定。
- **音效（G 开关，默认开）**：`scripts/sfx.gd` 在运行时用正弦+谐波+噪声现场算出 PCM 再包成 `AudioStreamWAV`，共三声——起跳（520→980Hz 上滑啁啾）、暴露（240→70Hz 下滑方波+噪声）、通关（C5-E5-G5 三连琶音）。**工程内不含任何音频文件、不引用参考站 bgm、不下载外链音频**；静音只停播放不销毁流。
- **关卡记录跨关保留**：每关记录（跳数 / 用时 / 评级）写进 `game.gd` 的 `records` 字典，只在内存中、**换关与 R 重开都保留**；取更优评级，同评级取更少跳数。通关第二关时面板会额外显示第一关记录（`show_first_record`）。
- **体力条（仅小黑 / 1P）· 瞬移距离预算制**：为原本没有资源约束的小黑补一条体力条，无限（2P）不受影响、卡片照旧。**该条为新增机制**，口径直接锚定参考站小黑设定（步长 58m、极速节拍 3s 一跳）。
  - 体力数值不是"还能跳几次"，而是"**还能瞬移多少米**"：上限 = 射程 58（1 点预算 = 1m），单次消耗 = 该次实际瞬移距离（按 0.1m 记账），回复 = 58 / 3 ≈ **19.33 点/秒**，因此**满射程一跳清空后正好 3s 回满**，"攒满一次满射程跳 = 3s"与参考站同构。
  - 预算不足本次目标距离时**拒绝起跳**（`can_afford(dist)` 为假）：落点环仍然显示但转红，并给出当前最大可跳距离；HUD 玩家卡片顶部亮出"体力不足 · 最多可跳 Nm"约 1.2s，卡片底部体力条给出"体力 N/58 m · 回体中，不足 1m"。
  - HUD 体力条读数形如「体力 43/58 m · 本次最多 43m」，右侧标注「3.0s 回满」；条上的红色刻度是**当前准星这一跳要扣掉的米数**，刻度越过预算右端即变红、点下去会被拒。
  - 只有真正起跳（含长延迟角色的等待期进入）才扣体力，因射程/回填被拒的无效点击不扣。
  - 数值全部集中在 `scripts/level_data.gd` 顶部：`STAMINA_MAX`（=58，与射程同源）/ `STAMINA_REFILL_SECONDS`（=3.0）/ `STAMINA_REGEN`（=MAX/REFILL≈19.33），`STAMINA_REGEN_FULL`、`STAMINA_JUMP_INTERVAL` 由前三者推导；`STAMINA_MIN_JUMP`（=1.0）是"预算低于此值视为跳不动"的下限，`STAMINA_BOT_HOP`（=MAX×0.85）是自检 bot 的目标步长。角色侧开关在 `actor_defs()` 的 `stamina_max / stamina_regen`（无限两项均为 0，即完全不受体力约束）。

## 调试参数（`--` 之后）

| 参数 | 说明 |
| --- | --- |
| `--shot=<png 路径>` | 渲染若干帧后截图并退出 |
| `--frames=<n>` | 截图前的帧数 |
| `--level=<0/1>` | 起始关卡 |
| `--play` | 跳过标题直接进入游戏 |
| `--py=<米>` | 把玩家放到指定高度 |
| `--bot` | 自检 bot 自动游玩（固定 1/30s 步长），用于回归验证两关是否可通关 |
| `--chain` | bot 通关第一关后自动进第二关，用于验证"记录跨关保留" |
| `--theme=<0/1>` | 启动时指定主题（0 深空雷达 / 1 工程蓝图） |
| `--sfx=<0/1>` | 启动时指定音效开关 |
| `--slice=<米 / global / thin>` | 本次运行的可见半厚（`global`=4000m 全球面，`thin`=6m 薄带，其余按米数），只改画面、不动存档 |
| `--render=<slice/global>` | 旧参数，等价于 `--slice=24` / `--slice=global` |
| `--forget` | 自检用：bot 过岩层线后**故意不换填充物**，造一个异质空洞，验证"小黑折返补填"链路 |

示例（无窗口回归两关）：

```
Godot_v4.7.2-stable_win64.exe --path . -- --shot=out.png --frames=1800 --level=0 --bot --play
Godot_v4.7.2-stable_win64.exe --path . -- --shot=out.png --frames=2400 --level=1 --bot --play
Godot_v4.7.2-stable_win64.exe --path . -- --chain --play --level=0 --frames=40000
```

## 自检 bot 策略

0. **共点自检**：`_bot_tick()` 只驱动 `leader()`（小黑），`can_jump()` 为假就直接原地等（回填没走完 / 体力不够 / 落点未定），不再各角色各自跳；岩带与填充物不一致时自动 `_swap_fill()`，出现未填空洞时 `_patch_first()` 先补再走。
0.5 **两条硬门槛（防止把队伍丢进壳里）**：①出发位置（也就是回填期内的暴露点）撑不过 1s 回填窗口就**不跳**，原地等这一波浪过去；②所有候选落点、包括"逃逸搜索"兜底找出的落点，必须满足 `gap ≥ TOL_SAFE + 0.4`，宁可站着等也不跳进半安全的点——加这条之前第二关必死在 26.5s 附近。
1. 在当前高度及上下两层生成候选落点，按 `gap + min(delta,6)*V` 打分（落点离波壳的间隙 + 波到达前的安全余量）。
2. 硬性剔除 `gap < 8m` 的落点——贴壳落点回填期必被捉。
3. 全候选余量都不够时不跳，朝"最安全候选"方向微调飞行，等波过去。
4. **距离预算纳入策略**（不纳入会卡死）：`_bot_tick` 只有 `can_jump()` 为真才出手；`can_afford(距离)` 为假时原地等回体而不是空点。
   - 目标步长 `hop = min(step, STAMINA_BOT_HOP = 58×0.85 ≈ 49m)`：候选落点扫描按当前预算撒点，超出"预算 - 0.5m"的落点直接丢弃，保证不会选出跳不动的目标。
   - 攒够再走 vs 用现有预算撤：若预算够不到目标步长，先算等待代价 `wait_need = (hop - 预算) / 19.33`，能等就等回体再走一大步；等不起（波要到了）时改用 `hop = max(预算 - 0.5, 1.0)` 的"现有预算内最大步"立刻撤。
   - 落点后还要再跳一次时，安全窗口按 `hop ≤ (预算 + 19.33 × 1.0s) / 2` 收紧，确保在回填那 1s 里攒回的那点预算也够下一跳。

## 自动化验证结果（2026-11-26 · 参考站对等补齐后）

| 关卡 | 周期 | 结果 | 跳数 | 用时 | 评级 |
| --- | --- | --- | --- | --- | --- |
| 第一关 · 同高五源 | 20s（λ=200m） | win | 17 | 30.4s | B |
| 第二关 · 异高五源终局 | **10s（λ=100m）** | win | 24 | 38.2s | B |

（`--bot --play` 无窗口跑，两关均通关、无 SCRIPT ERROR。哨兵日志：`DBG records={ 0: { "jumps": 17, "seconds": 30.37, "grade": "B" } }` / `{ 1: { "jumps": 24, "seconds": 38.23, "grade": "B" } }`。跳数比共点改造前少，是因为"一跳带两人"：不再需要替 2P 单独跑一遍路线，但每跳之后要多等 1s 回填。）

**忘填 → 折返补填链路回归（`--forget`）**：`DBG bot forget fill @t=22.30 band=blue` → 造出异质空洞（`hollow=1`）→
`DBG patch cav=(66.997, 12.0, -145.734) t=25.80 hollow_left=0 stamina=10.5` → 该洞补实、扣 10m 体力 → 本关仍通关（17 跳 / 30.9s / B）。终局 `hollow_total=0 expose_count=0`。

**第二关 10s 周期下的 bot 回归**：把周期从 20s 改成 10s 时，安全窗口整体减半，`--bot` 未改任何策略仍能通关（27 跳 / 37.7s / B），说明候选打分里的 `gap + min(delta,5)*V` 与 `hole` 惩罚对新密度自适应；只是用时比 20s 周期版本（34.3s）多 3.4s——壳更密导致需要更多次侧向绕行。

**记录跨关保留回归（`--chain`）**：第一关通关后自动进第二关，日志依次打印
`DBG chain level0 done, records={ 0: { "jumps": 17, "seconds": 30.366…, "grade": "B" } }` →
`DBG chain enter level1, records_kept={ 0: { ... } }` →
第二关通关后 `DBG records={ 0: { 17 / 30.367 / B }, 1: { 24 / 38.233 / B } }`，确认**换关不清空**。`R` 重开走同一个 `load_level()`，而 `records` 只在 `_win()` 里写入、`load_level()` 从不重置，因此重开同样保留；面板在第二关（`show_first_record`）额外显示第一关记录。

**波场可见厚度核验（滑块 / `V` / `--slice=`）**：
- **与判定无关**：`--slice=6` 与 `--slice=4000` 各跑一次 `--headless --path . -- --play --chain --bot --frames=3000`，两次 `DBG records` 逐字节相同（0: 17 跳 / 30.367s / B，1: 24 跳 / 38.233s / B），终局 `hollow_total=0 expose_count=0`、`team_pos` 一致；除 `wave_slice` 行外逐行比对 IDENTICAL。
- **跨关保持**：同一次 chain 跑到第二关时日志仍打印 `DBG clocks=5 period=10.0 t=69.57 wave_slice=6m(薄带 ±6m)`（4000m 时 `wave_slice=4000m(全球面)`），说明换关后厚度未丢失。
- **滑块取值实测**：轨道 `x∈[130, 1092]`、`y≈646`；`(130,648)`→比例 0.000 / 6m，`(611,648)`→0.500 / 155m，`(1092,648)`→1.000 / 4000m；轨道外 `(800,300)` 判定未命中（点击照常传送，不被滑块吞掉）。
- **存档实测**：写入 777m 后 `user://wave_slice.cfg` 内容为 `[wave]` + `slice_half=777.0`；无参启动读回 `wave_slice=777m(球带 ±777m)`；再以 `--slice=42` 启动得到 `wave_slice=42m(球带 ±42m)` 且存档仍为 `777.0`（启动参数不写盘）。
- **截图**：6 / 24 / 120 / 4000m 四档各出一张 1600×900，薄端是贴着玩家水位的水平薄带、厚端是完整球面穹顶；底部面板滑块轨道、旋钮与三行提示均未被边框裁切。
- `--headless --path . --quit` 无任何 `ERROR / SCRIPT ERROR`。

**主题与音效核验（截图比对）**：`--theme=0` 与 `--theme=1` 各出一张 1600×900 截图——深空雷达为深蓝黑底 + 蓝绿网格线，工程蓝图为中亮蓝底 + 浅蓝/白网格线，两者差异明显；两张图中橙红近场预警小环均可见。`--sfx=0` 启动日志打印 `DBG sfx=false`，切换主题打印 `DBG theme=工程蓝图`，无报错。

**评级与节拍的关系（重要）**：改预算制后第一关掉到 C，不是 bot 退化，而是速度上限被机制改写。58m / 3s ≈ **19.33 m/s 的稳态位移上限**，而第一关小黑从切入点到冬冬再到撤离点合计约 580m，理论最短用时 ≈ 30s —— 也就是 bot 已经跑在理论极限的 ~99%（30.5s）。旧评级阈值（S≤10 跳/42s、A≤13 跳/55s、B≤18 跳/75s）是按"固定次数制下可 1.25s 连跳、瞬时位移近 46 m/s"标定的，现已不可达。若希望评级恢复区分度，只需把 `level_data.gd` 里第一关的 `grade` 阈值按新节拍重标定（例如 S[14,40] / A[18,50] / B[26,70]），本次未擅自改动平衡数值。

视觉核验（本次两关截图）：小黑卡片底部体力条读数为「体力 56/58 m · 本次最多 56m」「体力 8/58 m · 本次最多 8m」（第一关）、「体力 44/58 m · 本次最多 44m」（第二关），右侧均标注「3.0s 回满」，随传送距离实时扣减；无限卡片无此条；红字提示与红环在原体力不足路径上保留。

## 已知待办

- 评级阈值待按预算制重标定（见上，第一关现为 C）。
- 难度曲线：第二关已改为 10s 周期（壳层密度翻倍），第一关仍为 20s；如需更陡的进阶，可把第一关也压到 15s 或缩短 `SHELL_FADE_R`。
- 体力手感：58m 上限 / 按距离扣 / 19.33 m/s 回复，连续两次满射程跳之间必等约 3s；嫌松或紧只改 `level_data.gd` 里 `STAMINA_MAX` 与 `STAMINA_REFILL_SECONDS` 两个常量。
- 钟体、角色、波环均为白模占位，待替换正式美术资产。
- 音效为单声道 22.05kHz 短合成音（三声），暂无步进/落地/界面音；需要时在 `sfx.gd` 的 `_build()` 里加分支即可。
- 记录只在内存中（换关、R 重开保留，退出进程即清空）；如需持久化需自行接入写盘（注意 Web 导出下 `res://` 不可写）。
- 联机已复用西木会馆 LAB V2（`lab/jump.py` + `scripts/net.gd`：房间/座位/断线重连/位置中继/事件中继）。体力为小黑端本地权威推演，经 `jump_pose` 只同步位置、不同步体力——同伴端看不到小黑的体力余量，若需要可后续在 `jump_pose` 里附带 `stamina` 字段。

## 改动前的备份

- `E:\Iridescently\labs\hefu-jump-godot\.bak_20261125_stamina\`（含 `scripts\level_data.gd`、`scripts\actor.gd`、`scripts\hud.gd`、`scripts\game.gd`、`README.md` 的固定次数制原版）。
- `E:\Iridescently\labs\hefu-jump-godot\.bak_20261126_parity\`（22 个文件：参考站对等补齐前的整包快照，含 wave_field / level_data / game / hud / actor 等）。

两个目录**均不得删除**，需要回退时整目录覆盖回去即可。

*（内容由AI生成，仅供参考）*
*（内容由AI生成，仅供参考）*




