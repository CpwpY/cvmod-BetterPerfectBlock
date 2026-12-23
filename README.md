# 完美拦网增强（BetterPerfectBlock 0.2.0）

把《赛博排球》**0.73.0** 的完美拦网改成旧版窗口反馈，并默认用技能键开窗。

作者：CPY。版本 **0.2.0**。**只适配游戏 0.73.0（不做 0.72.x 旧版兼容）**；已用恢复的 0.73.0 源码在官方 Godot 4.6 实际 headless 运行验证核心逻辑（见文末），**Android 0.73.0 APK 实体真机/触屏仍待测**（本机 Steam 仍 0.72.10）。

---

## 0.2.0 相对 0.1.0 改了什么（0.73.0 适配）

1. **保护 0.73 官方 Glow 成功效果**：0.73 默认开启 Glow 时，完美拦网成功后不再置 `defend.perfect_outline` / 显示 `PerfectLine`，而是由官方 `_show_perfect_outline()` 把 `defend.modulate` 设为 `2.6`、0.5s 后 0.25s 淡回白色；并且 0.73 的 `_clear_perfect_outline()` 会把 `defend.modulate` 复位为白色。
   - 0.2.0 修正了描边归属：窗口期间本 mod 只持有自己设置的 `defend.perfect_outline=true`；窗口结束/成功/失败时，只有在 `perfect_outline` 仍为真时才调用官方清理复位。
   - 默认 Glow 成功后，官方已清掉窗口描边并接管 `defend.modulate`；本 mod 只放弃自己的所有权，**不再调用会杀 Tween、把 modulate 清白的清理**，因此官方 2.6 发光与 0.5s→淡出0.25s完整保留。
   - 官方失败灰闪、成功金闪、成功慢动作/冷却恢复/体力等不变。
2. **Apocalypse AI 完美拦网窗口可见**：0.73 炼狱 AI 会通过官方 `request_perfect_block_ai()` 在权威端真正开窗；本 mod 追踪 `state=AI` 的官方窗口（0.1.0 只允许 Player 状态，会误清除 AI 窗口描边）。窗口期间给 AI 同样亮金色 `PerfectLine`，到期/成功/失败由官方 Glow/灰闪接管或清除。
3. **0.15s 垫球锁**：0.73 `PERFECT_BLOCK_DIG_LOCK_TIME` 0.6s→**0.15s**。本 mod 不读写/覆盖该常量或锁计时，完全沿用官方 0.15s；只改变窗口期金色描边与技能键路由。
4. **0.73 后排规则/新 `is_block` 语义**：`is_block` 现在先受 `can_block_by_rule()` 门控（后排球员为 false，即使 `is_block_pose=true`）；`can_open_perfect_block()` 仍由官方 `state/is_on_floor/is_defend/defend.on/refresh_rotation/is_block` 判定。本 mod 只用官方 `can_open_perfect_block()`，**没有绕过后排规则/直接改 `is_block`/直接 arm**。后排球员不满足官方合法姿态时：技能键照常放原角色技能、Jump 不开窗，和游戏规则一致；合法前排/默认无后排限制时功能照旧。
5. 版本/文档：0.2.0，只声明 0.73.0；旧 0.1.0（0.72.10）备份保留。**未加入此前中止的联机他人窗口同步**。

> 0.1.0 的旧版金盾本体、技能键开窗、默认 Jump 不开窗的功能设计全部保留；Glow 关闭时官方仍走成功的 `PerfectLine` 0.5s 新表现，本 mod 旧版金盾开启时仍会按旧习惯在成功时收掉这条“成功后才有”的线（保留官方身体金/灰闪光），这是 0.1.0 既有旧观感；默认 Glow 开启时不会清除任何官方发光。

---

## 功能

### 旧版金盾特效（默认开）

- 官方完美拦网窗口活动期间，提前点亮同一条官方金色 `%PerfectLine`（0.72.5 旧版“金盾”就是这条线；0.73 场景未废除该节点，仍由 `defend.perfect_outline` 控制，非 Glow 模式仍使用）。
- 窗口结束（成功/失败/超时/取消）本 mod 的窗口描边即收起；暂停、退出/换人/卸载无残留。
- 默认 Glow 模式：成功后官方 `defend.modulate=2.6` 及淡出效果完整保留（见上）。
- 关闭本开关：不点亮窗口金线、不管理描边，完全按 0.73 官方（默认仅成功后 Glow；Glow 关闭则官方成功后 PerfectLine 0.5s）。
- 仍**不改窗口时长 0.25s**，不改失败扣 0.3 体力，不改 0.15s dig 锁，不改判定/回球。

### 技能键触发完美拦网（默认开；Jump 默认不再开窗）

- 合法条件仍完全是官方 `Player.can_open_perfect_block()`：本地受控 Player、空中、防御开着、朝向满足（0.73 中 `is_block` 还包含后排可拦网规则）。技能键（PC 默认 R；触屏/多指技能按钮）在合法时经角色 `ActionNode.skill()` 预拦截钩子被消费，合成一次 Jump 按下/抬起走官方 `Game._input → Player.input → _request_perfect_block()`，主机正式 arm / 客机发正规 `perfectBlockRequest`；**没有直接调用 `_arm_perfect_block_window()` 或 `request_perfect_block_ai()`**。
- 不在合法条件（含后排规则不允许拦网）时自动放行原角色技能；已开窗时再按技能键不会重复开窗/放技能。
- **Jump 默认只负责普通跳跃**：在 `jump_pressed(true)` 回调里临时压住 `defend.on` 让紧随的官方 `_request` 自检拒绝，并 deferred 恢复；普通蓄力/松跳/原地跳/空中跳和原生自动上冲不变。设置里打开“跳跃键也可开完美拦网”则恢复 0.73 官方 Jump 开窗（同样受后排规则/官方窗口约束）。
- 触控联动：与 **BetterControls 1.2.0** 配合；BC 的 12 个引导脚本 `skill()` 先询问 `perfect_block_skill_prehook` 组，合法时 BPB 接管，不合法返回原角色技能。

### 设置（设置 → 操作 → 底部“完美拦网增强（BetterPerfectBlock）”）

| 开关 | 默认 | 说明 |
|---|---|---|
| 旧版金盾特效（完美拦网窗口期间亮金色描边） | 开 | 窗口期亮旧版金线，关闭即收；保留官方 Glow/金灰闪光。关闭＝0.73官方表现。 |
| 技能键触发完美拦网 | 开 | 合法拦网姿态时技能键开窗，否则正常技能。 |
| 跳跃键也可开完美拦网（回退原版） | 关 | 关：Jump只跳不开窗（用户选定默认）；开：Jump也可按官方规则开窗。 |

三项即改即存 `user://BetterPerfectBlock.json`；包内 config 是默认值。删除该用户文件恢复默认。0.1.0 旧用户配置的三项仍沿用。

### 可见范围（0.73.0 未做联机他人窗口同步）

- 本地玩家：自己窗口金线（主机/离线官方窗口；客机合法输入时本地乐观旧金盾约0.25s，结果/到期清）。
- 主机权威端若能看到某玩家官方窗口：同一进程官方信号亮该角色。**但注意 0.73 托管房权威主机是服务器 AgentHost，不能加载本 mod；普通玩家客户端只权威模拟自己的操作，不会收到别人的窗口事件**。因此“其他玩家窗口金盾”在托管房/一般联机对端不会显示，只有官方成功/失败反馈；用户已决定暂不做窗口同步。LAN自建房开房玩家为权威端时，主机只可直接看到自己官方窗口；不承诺远端敌方窗口显示。
- Apocalypse AI：在离线/本地权威进程中 AI 官方开窗 visible；联机若 AI 由不能装 mod 的托管服务器模拟，客户端同样看不到其窗口事件，只能看到官方反馈。
- 回放中不接管描边（交给游戏/BR），不伪造窗口。

---

## 0.73.0 静态核对依据

对照恢复源码 `D:/dsh-data/apk-lift/cybervolley0730` 与基线 `cybervolley07210`：

- `Unit/Player/player.gd:1156-1164` `_arm_perfect_block_window` 仍 `_clear_perfect_outline(); perfect_block_window=0.25; emit on_perfect_block_window(true)`；`:1119-1135 can_open_perfect_block_ai/request_perfect_block_ai`（state AI、Apocalypse、host handler、姿态×规则）→ 可发官方窗口信号。
- `player.gd:1190-1210 _show_perfect_outline`：Glow开（默认）设 `defend.modulate=2.6`、Tween interval0.5→property modulate白0.25并返回，不置 perfect_outline；Glow关才置 perfect_outline=true+Tween0.5。`_clear_perfect_outline` `:1167-1174` 同时复位 modulate 白。`play_perfect_block_feedback` `:1350-1375` 顺序未变：emit result →(success)_show → body金/灰flash。
- `player.gd:1042-1055 can_open_perfect_block/_can_open` 仍由 state/is_on_floor/defend/refresh_rotation/is_block；`player_state.gd:838-853` `can_block_by_rule`/`is_block_pose_getter`/`is_block_getter` 新的门控。BPB 只调用官方 can_open，所以自然遵守。
- `ball.gd:45` dig锁常量 **0.15s**；BPB不引用。
- `player.gd:703-733 atk_rpc/atk` 后排检查不影响 BPB 的开窗路径；BPB 不改 atk_rpc、伤害、冷却。

## 验证状态（如实）

- **已完成——0.73.0 恢复项目实际运行**：把 0.2.0 与 BetterControls 1.2.0 装入 D 盘隔离 `user://mods`，用官方 Godot 4.6-stable（headless，D 隔离 userdir）运行恢复的 `cybervolley0730` 项目，`runs` 日志 `_mod_legacy_07210/bpb0730_probe.log`。输出 `runtime_version=0.73.0`、`glow_default=true`、`lock_const=0.15`、`wall_const=0.25`；BPB Controller `applied=true`，BC Controller 与 BC ActionNode stub 真实加载；无 SCRIPT/Parse/Invalid 错误。探针结果：
  - 默认 Jump 在合法空中防御姿态：`win=false,outline=false,jump_press=true,bar=true,defend_on=true`（默认 Jump 只跳不开窗，仍蓄力）。
  - 默认 Glow/Legacy开：技能键打开官方窗（win=true，余约0.217s，outline/line visible true，modulate白1.0）；官方 `try_perfect_block(true,敌方)` 接受后立即 `ball.perfect_block_dig_lock=0.15`；`complete_perfect_block_success()` 后2帧与再8帧均 `outline_flag=false,line_vis=false,defend.modulate=(2.6,2.6,2.6,1.0)` 且官方 `_perfect_outline_tween` 仍valid/running，身体金闪正常；随后观察到中间淡出值并最终回 `(1.0,1.0,1.0,1.0),outline_flag=false`（约34帧后结算，含慢动作影响）。**Glow 未被 BPB 清掉**。
  - Glow关闭：窗口期旧金线亮 outline/visible true；成功后1帧 BPB 已抑制官方成功后 PerfectLine（outline/line false，modulate白），5帧身体金闪仍保留（旧版观感分支）。
  - 0.73 Apocalypse AI：`state=AI(0),difficult=Apocalypse(5),can_open_perfect_block_ai()=true`；调用官方 `request_perfect_block_ai()` 后 `win=true`，BPB 画面 `outline=true,line_vis=true,defend.modulate=1.0` 持续显示（不再被 state_ok 误清）；官方 AI `try_perfect_block` 成功后 `outline=false,line=false,modulate=(2.6,2.6,2.6,1.0)`、官方金闪保留。**AI窗口金盾+Glow均正常**。
  - 0.73官方后排拦截状态实测：置 `_back_row_jump_front_zone=1` 后 `p.is_back_row_attack_blocked()==true`；BetterControls 1.2.0 右滑扣球被守护（无动画），清除该状态后同一滑动正常起手（见BC1.2.0档案）。后排规则完整对局/移动/多指布局未逐一实测。
- **没有做/仍待测**：没有 Android 0.73.0 APK 实体真机、触屏布局、实际移动端渲染/听感；没有 Steam 0.73 运行时（本机仍0.72.10）；恢复项目不等同官方Android客户端。旧0.1.0在Steam0.72.10上的50项实测是旧版历史，不代表0.73。若真机发现差异以真机日志再修。

## 兼容与限制

- **只支持0.73.0**；不承诺0.72.10（旧0.1.0包仍留档/旧版本可回退）。需要 Android 0.73.0 实际客户端；PC Steam 等更新到0.73.0后再用。
- 官方后排规则/Glow/0.15锁/AI完美拦网均不绕过、不修改；设置无新增同步项。不联机同步他人窗口。
- 旧0.1.0的0.72.10实测见 `archive`；包内 `CHANGELOG.md` 列出版本历史。

## 实测历史（0.1.0 / 0.72.10；仅作旧版记录，不代表0.73已实跑）

0.1.0曾在Steam 0.72.10 Windows headless通过：核心50、Getter13、回放/暂停10、生命周期15、真实LAN主客机窗口亮灭；该包已备份为 `_archive/BetterPerfectBlock_0.1.0_pre_0.73.0_20261223`。0.2.0的0.73适配为源码级，待真机验证。
