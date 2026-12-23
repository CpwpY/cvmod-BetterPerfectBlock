# BetterPerfectBlock 更新记录

## 0.2.0（2026-12-23，游戏 0.73.0 适配）

- **仅适配 0.73.0**，不与 0.72.x 兼容；0.1.0 备份在 `apk-lift/mods/_archive/BetterPerfectBlock_0.1.0_pre_0.73.0_20261223/`。
- 0.73 默认 Glow 成功效果：官方成功后置 `defend.modulate=2.6` 并淡回，同时 `_clear_perfect_outline()` 会复位 modulate。BPB 窗口描边改为“仅在 `defend.perfect_outline` 仍归自己时清理”；成功后 Glow 已接管 modulate 时只放弃所有权，不清理，完整保留官方 Glow Tween/金闪/灰闪。
- 0.73 Apocalypse AI 官方完美拦网：追踪并允许 `Player.State.AI` 的官方窗口金盾；不再在下一帧误清掉 AI 的窗口描边。AI 成功后的 Glow 同样保留。
- 0.73 后排规则：BPB 只用官方 `can_open_perfect_block()`（新 `is_block` 受 `can_block_by_rule()` 门控），不绕判定；非法后排姿态技能键照常放技能、Jump 不开窗。未改任何判定/窗口0.25s/失败扣体力/0.15s dig锁/回球/AI逻辑。
- 无新增设置/网络同步；旧版金盾/技能键开窗/Jump默认抑制与三开关不变；config/README更新为0.2.0与0.73.0口径，封面版本文字更新。
- 验证：0.73.0恢复源码逐行核对 + **官方Godot4.6在D隔离运行恢复的0.73.0项目实际headless探针**通过：默认Glow成功 modulate=2.6/Tween running并完整淡回白；Glow关闭旧金线/成功抑制生效；Apocalypse AI request_perfect_block_ai 窗口亮AI金盾且AIGlow保留；官方锁0.15s/窗口0.25s；默认Jump抑制与技能开窗正常。Steam本机仍0.72.10，**Android 0.73.0实体真机/触屏未测**；不以0.1.0的0.72实测冒充。

## 0.1.0（2026-12-22，游戏 0.72.10）

- 旧版金盾：官方0.25s窗口亮同一条PerfectLine；成功/失败/超时即收；成功后官方金/灰闪光保留。
- 默认只用技能键开完美拦网（官方can_open时消费技能键、正规Jump输入路径）；Jump默认只做普通跳，可设置回退；普通/非合法技能照常。
- 设置→操作三项开关、配置user://BetterPerfectBlock.json、与BetterControls1.1.6+技能钩子共存、Getter包装。
- 已在Steam0.72.10实际headless与LAN验证（50项核心等）。0.73.0不适用这些运行时结论，升级需真机验证。
