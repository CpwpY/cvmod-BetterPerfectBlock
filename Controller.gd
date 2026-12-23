extends Node
## BetterPerfectBlock 0.2.0 — 完美拦网增强（旧版金盾特效 + 技能键开窗；仅适配游戏 0.73.0）
##
## 0.73.0 官方：窗口仍为 0.25s、Jump 按下触发；成功后默认 Glow 开启时改为 defend.modulate=2.6
## 再淡回白色（不再置 perfect_outline），且 _clear_perfect_outline() 会复位 modulate；dig 锁缩短为 0.15s；
## Apocalypse AI 会主动开完美拦网；is_block 受后排 can_block_by_rule() 门控。
## 本 mod 只改表现与输入路由，不改窗口时长/体力/判定/0.15s dig 锁/回球：
##  1) 旧版金盾（默认开）：官方完美拦网窗口活动期间提前亮起同一条金色 PerfectLine，
##     窗口关闭（成功/失败/超时）即收起；成功/失败的官方金/灰闪光保留。
##     0.73：Glow 开启时成功由官方接管 defend.modulate（2.6→白），本 mod 绝不调用 _clear_perfect_outline 破坏 Glow；
##     Glow 关闭时仍抑制官方“成功后保留 0.5s 的 PerfectLine”以还原旧版；不碰 0.15s dig 锁。
##  2) 技能键开窗（默认开）：合法空中防御拦网姿态时，技能键改为走正规 Jump 按下/抬起路径请求完美拦网；
##     非合法状态完全不拦截，角色技能照常。跳跃键默认不再开窗（官方 Jump 本身的窗口请求在信号回调里临时挡掉），
##     普通蓄力跳/松手起跳/原生自动上冲完全保留；可在设置里打开“跳跃键也可开窗”回退原版。
## 设置即改即存 user://BetterPerfectBlock.json；不写包内 config.json。

const TAG := "[BetterPerfectBlock]"
const MOD_ID := "BetterPerfectBlock"
const SAVE_PATH := "user://BetterPerfectBlock.json"
const HOOK_GROUP := "perfect_block_skill_prehook"
const BOOT_META := "ctrl_booted__BetterPerfectBlock"

const DEFAULT_LEGACY_SHIELD := true
const DEFAULT_SKILL_TRIGGERS := true
const DEFAULT_ALLOW_JUMP := false

var _mod_root := ""
var _applied := false
var _legacy_golden_shield: bool = DEFAULT_LEGACY_SHIELD
var _skill_triggers: bool = DEFAULT_SKILL_TRIGGERS
var _allow_jump: bool = DEFAULT_ALLOW_JUMP

var _inject_player = null
var _tracked: Dictionary = {}
var _settings_page = null
var _settings_nodes: Array = []
var _cb_legacy: CheckBox = null
var _cb_skill: CheckBox = null
var _cb_jump: CheckBox = null


func _ready() -> void:
	name = "BetterPerfectBlock"
	set_process(false)
	add_to_group(HOOK_GROUP)


func _enter_tree() -> void:
	if is_inside_tree():
		var r = get_tree().root
		if r != null:
			r.set_meta(BOOT_META, true)


func apply(mod_root: String) -> void:
	_mod_root = mod_root
	_legacy_golden_shield = DEFAULT_LEGACY_SHIELD
	_skill_triggers = DEFAULT_SKILL_TRIGGERS
	_allow_jump = DEFAULT_ALLOW_JUMP
	_load_settings()
	add_to_group(HOOK_GROUP)
	if is_inside_tree():
		get_tree().root.set_meta(BOOT_META, true)
	_applied = true
	set_process(true)
	_ensure_settings_ui()
	print(TAG, " active: legacy_golden_shield=", _legacy_golden_shield, " skill_triggers=", _skill_triggers, " allow_jump=", _allow_jump)


func reset() -> void:
	_applied = false
	set_process(false)
	# Restore any temporarily suppressed native defend flag and disconnect our bound signal callbacks.
	for id in _tracked.keys():
		var d: Dictionary = _tracked[id]
		var wr = d.get("ref", null)
		var p = wr.get_ref() if wr != null else null
		if p == null or not is_instance_valid(p):
			continue
		if bool(d.get("jump_suppressed", false)):
			if p.is_defend and not p.defend.on:
				p.defend.on = true
		if bool(d.get("ours", false)):
			_release_ours(p, d)
		for sig_name in ["jump_pressed", "on_perfect_block_window", "on_perfect_block_result"]:
			if not p.has_signal(sig_name):
				continue
			var method := ""
			if sig_name == "jump_pressed":
				method = "_on_jump_pressed"
			elif sig_name == "on_perfect_block_window":
				method = "_on_window_changed"
			else:
				method = "_on_result"
			var cb := Callable(self, method).bind(p)
			if p.is_connected(sig_name, cb):
				p.disconnect(sig_name, cb)
	_tracked.clear()
	_inject_player = null
	remove_from_group(HOOK_GROUP)
	_remove_settings_ui()


func uninstall(_root = "") -> void:
	reset()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


# ============================ settings ============================

func _read_bool(d: Dictionary, key: String, fallback: bool) -> bool:
	if d.has(key):
		var v = d[key]
		if v is bool:
			return v
		if v is int or v is float:
			return int(v) != 0
	return fallback


func _load_settings() -> void:
	# 1) defaults shipped in the mod's own config.json  2) user overrides in user://
	var d := {
		"legacy_golden_shield": DEFAULT_LEGACY_SHIELD,
		"skill_triggers_perfect_block": DEFAULT_SKILL_TRIGGERS,
		"allow_jump_perfect_block": DEFAULT_ALLOW_JUMP,
	}
	if not _mod_root.is_empty():
		var cfg = JSON.parse_string(FileAccess.get_file_as_string(_mod_root.path_join("config.json")))
		if cfg is Dictionary:
			for k in ["legacy_golden_shield", "skill_triggers_perfect_block", "allow_jump_perfect_block"]:
				d[k] = _read_bool(cfg, k, bool(d[k]))
	if FileAccess.file_exists(SAVE_PATH):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if saved is Dictionary:
			for k in ["legacy_golden_shield", "skill_triggers_perfect_block", "allow_jump_perfect_block"]:
				d[k] = _read_bool(saved, k, bool(d[k]))
	_legacy_golden_shield = bool(d.legacy_golden_shield)
	_skill_triggers = bool(d.skill_triggers_perfect_block)
	_allow_jump = bool(d.allow_jump_perfect_block)


func _save_settings() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning(TAG + " 无法写入 " + SAVE_PATH)
		return
	f.store_string(JSON.stringify({
		"legacy_golden_shield": _legacy_golden_shield,
		"skill_triggers_perfect_block": _skill_triggers,
		"allow_jump_perfect_block": _allow_jump,
	}, "\t"))
	f.close()


func _ensure_settings_ui() -> void:
	if is_instance_valid(_settings_page) and _settings_page.is_inside_tree() and not _settings_nodes.is_empty() and is_instance_valid(_settings_nodes[0]) and _settings_nodes[0].is_inside_tree():
		_sync_settings_ui()
		return
	if not _applied or not is_inside_tree():
		return
	if not is_instance_valid(GameCanvs):
		return
	var st = GameCanvs.get("setting")
	if st == null or not is_instance_valid(st):
		return
	var pages = st.get("setting_dic")
	if not (pages is Dictionary) or not pages.has("操作"):
		return
	var page = pages["操作"]
	if page == null or not is_instance_valid(page):
		return
	# Cleanup any node left from a previous instance (e.g. hot reload) to keep unique names.
	for old_name in ["BPB_SettingsHeader", "BPB_LegacyGoldenShield", "BPB_SkillTriggers", "BPB_AllowJump"]:
		var old = page.get_node_or_null(old_name)
		if old != null and old != self:
			old.get_parent().remove_child(old)
			old.queue_free()
	_settings_page = page
	_settings_nodes.clear()
	var title := Label.new()
	title.name = "BPB_SettingsHeader"
	title.text = "— 完美拦网增强（BetterPerfectBlock）—"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.35, 1.0))
	page.add_child(title)
	_settings_nodes.append(title)

	_cb_legacy = _make_check(page, "BPB_LegacyGoldenShield", "旧版金盾特效（完美拦网窗口期间亮金色描边）", _legacy_golden_shield, "开启：窗口一开就亮旧版金色描边，超时/失败/成功即收起；成功/失败官方金灰闪光与0.73 Glow成功发光由游戏照常播放、不被本mod清除。关闭：保持0.73.0官方默认表现。")
	_cb_legacy.toggled.connect(_on_ui_legacy)
	_cb_skill = _make_check(page, "BPB_SkillTriggers", "技能键触发完美拦网（默认开）", _skill_triggers, "开启：只有空中+拦网姿态+朝向合法时，技能键改为请求完美拦网（不再释放角色技能）；其他时候仍正常释放角色技能。")
	_cb_skill.toggled.connect(_on_ui_skill)
	_cb_jump = _make_check(page, "BPB_AllowJump", "跳跃键也可开完美拦网（回退原版，默认关）", _allow_jump, "关闭（用户选定默认）：Jump 只负责普通跳跃/蓄力/松跳，不再开完美拦网窗口，只有技能键开窗（0.73后排规则仍由官方判定）。开启：恢复 0.73.0 原版，跳跃也可开窗。")
	_cb_jump.toggled.connect(_on_ui_jump)
	print(TAG, " settings UI mounted in 设置→操作")


func _make_check(page: Node, node_name: String, text: String, value: bool, tip: String) -> CheckBox:
	var cb := CheckBox.new()
	cb.name = node_name
	cb.text = text
	cb.focus_mode = Control.FOCUS_NONE
	cb.add_theme_font_size_override("font_size", 18)
	cb.tooltip_text = tip
	cb.button_pressed = value
	page.add_child(cb)
	_settings_nodes.append(cb)
	return cb


func _sync_settings_ui() -> void:
	if is_instance_valid(_cb_legacy) and _cb_legacy.button_pressed != _legacy_golden_shield:
		_cb_legacy.set_pressed_no_signal(_legacy_golden_shield)
	if is_instance_valid(_cb_skill) and _cb_skill.button_pressed != _skill_triggers:
		_cb_skill.set_pressed_no_signal(_skill_triggers)
	if is_instance_valid(_cb_jump) and _cb_jump.button_pressed != _allow_jump:
		_cb_jump.set_pressed_no_signal(_allow_jump)


func _remove_settings_ui() -> void:
	for n in _settings_nodes:
		if is_instance_valid(n):
			if n.get_parent() != null:
				n.get_parent().remove_child(n)
			n.queue_free()
	_settings_nodes.clear()
	_settings_page = null
	_cb_legacy = null
	_cb_skill = null
	_cb_jump = null


func _on_ui_legacy(on: bool) -> void:
	_legacy_golden_shield = on
	_save_settings()
	if not on:
		_clear_all_ours()
	_sync_settings_ui()
	print(TAG, " legacy_golden_shield=", on)


func _on_ui_skill(on: bool) -> void:
	_skill_triggers = on
	_save_settings()
	_sync_settings_ui()
	print(TAG, " skill_triggers_perfect_block=", on)


func _on_ui_jump(on: bool) -> void:
	_allow_jump = on
	_save_settings()
	_sync_settings_ui()
	print(TAG, " allow_jump_perfect_block=", on)


# ============================ tracking / lifecycle ============================

func _process(_delta: float) -> void:
	if not _applied:
		return
	_ensure_settings_ui()
	if is_instance_valid(Game):
		var arr = Game.get("players")
		if arr != null:
			for p in arr:
				if p != null and is_instance_valid(p):
					_ensure_tracked(p)
		for key in ["cur_player", "cur_player_2p"]:
			var cp = Game.get(key)
			if cp != null and is_instance_valid(cp):
				_ensure_tracked(cp)
	if _inject_player != null and not is_instance_valid(_inject_player):
		_inject_player = null
	for id in _tracked.keys():
		var d: Dictionary = _tracked[id]
		var ref = d.get("ref", null)
		var p = ref.get_ref() if ref != null else null
		if p == null or not is_instance_valid(p):
			_tracked.erase(id)
			continue
		_reconcile_player(p, d)


func _ensure_tracked(p) -> void:
	var id := int(p.get_instance_id())
	if _tracked.has(id):
		return
	var d := {"ref": weakref(p), "ours": false, "opt_until": 0, "jump_suppressed": false}
	for sig_name in ["jump_pressed", "on_perfect_block_window", "on_perfect_block_result"]:
		if p.has_signal(sig_name):
			var method := ""
			if sig_name == "jump_pressed":
				method = "_on_jump_pressed"
			elif sig_name == "on_perfect_block_window":
				method = "_on_window_changed"
			else:
				method = "_on_result"
			var cb := Callable(self, method).bind(p)
			p.connect(sig_name, cb)
	_tracked[id] = d


func _is_frozen_context() -> bool:
	if not is_instance_valid(Game):
		return true
	if not bool(Game.get("is_game_started")):
		return true
	if bool(Game.get("in_replay_session")):
		return true
	if bool(Game.get("is_stop")):
		return true
	if Engine.time_scale <= 0.0:
		return true
	if is_inside_tree() and get_tree().paused:
		return true
	var rp = get_node_or_null("/root/ReplayPlayer")
	if rp != null and bool(rp.get("is_playing")):
		return true
	return false


func _clear_outline(p) -> void:
	if p == null or not is_instance_valid(p):
		return
	if p.has_method("_clear_perfect_outline"):
		p.call("_clear_perfect_outline")
	else:
		var dn = p.get("defend")
		if dn != null and is_instance_valid(dn):
			dn.perfect_outline = false


func _clear_all_ours() -> void:
	for id in _tracked.keys():
		var d: Dictionary = _tracked[id]
		if not bool(d.get("ours", false)):
			continue
		var ref = d.get("ref", null)
		var p = ref.get_ref() if ref != null else null
		_release_ours(p, d)


## Drop ownership of a window outline we set. Only call the official clear when PerfectLine is still ours
## (perfect_outline == true). In 0.73 Glow mode the official success handler clears our flag and takes over
## defend.modulate; clearing here would kill its Tween and reset modulate to white, destroying official Glow.
func _release_ours(p, d: Dictionary) -> void:
	if p != null and is_instance_valid(p):
		var dn = p.get("defend")
		if dn != null and is_instance_valid(dn) and bool(dn.perfect_outline):
			_clear_outline(p)
	d["ours"] = false


func _reconcile_player(p, d: Dictionary) -> void:
	var dn = p.get("defend")
	if dn == null or not is_instance_valid(dn):
		return
	if not _legacy_golden_shield:
		return
	if _is_frozen_context():
		if bool(d.ours):
			_release_ours(p, d)
		return
	var official := false
	if p.has_method("is_in_perfect_block_window"):
		official = bool(p.call("is_in_perfect_block_window"))
	var optimistic := Time.get_ticks_msec() < int(d.get("opt_until", 0))
	var p_state := int(p.get("state"))
	# 0.73: native Apocalypse AI can open an official window on the authority; allow its official window shield too.
	var state_ok := p_state == int(Player.State.Player) or (official and p_state == int(Player.State.AI))
	var want := state_ok and (official or optimistic)
	if want:
		if not bool(dn.perfect_outline):
			dn.perfect_outline = true
		d.ours = true
	elif bool(d.ours):
		_release_ours(p, d)


# ============================ perfect-block window visuals ============================

func _on_window_changed(active: bool, p) -> void:
	if not _applied or not _legacy_golden_shield or not active:
		return
	if p == null or not is_instance_valid(p):
		return
	if _is_frozen_context():
		return
	var d = _tracked.get(int(p.get_instance_id()))
	if d == null:
		return
	var dn = p.get("defend")
	if dn == null or not is_instance_valid(dn):
		return
	# Official _arm emits this after _clear_perfect_outline(); show old golden line now for this window.
	dn.perfect_outline = true
	d.ours = true


func _suppress_official_after_result(p) -> void:
	if not _applied or not _legacy_golden_shield:
		return
	if p == null or not is_instance_valid(p) or _is_frozen_context():
		return
	var d = _tracked.get(int(p.get_instance_id()))
	if d == null:
		return
	# Only clear if official success left a PerfectLine outline (Glow off, or failure where our window line is still set).
	# With 0.73 Glow on, perfect_outline is false and defend.modulate carries the official effect: keep it untouched.
	_release_ours(p, d)


func _on_result(_success: bool, p) -> void:
	if not _applied or not _legacy_golden_shield:
		return
	if p == null or not is_instance_valid(p):
		return
	if _is_frozen_context():
		return
	var d = _tracked.get(int(p.get_instance_id()))
	if d == null:
		return
	d.opt_until = 0
	# Official success handler will call _show_perfect_outline() after this signal; old look has no post-success bar.
	# Deferred clear runs after play_perfect_block_feedback returned, leaving the official gold/gray sprite flash intact.
	call_deferred("_suppress_official_after_result", p)


# ============================ jump suppression ============================

func _on_jump_pressed(value: bool, p) -> void:
	if not _applied or not value or _allow_jump:
		return
	if p == null or not is_instance_valid(p):
		return
	if _inject_player != null and p == _inject_player:
		return
	if _is_frozen_context():
		return
	if int(p.get("state")) != int(Player.State.Player) or bool(p.get("disabled")):
		return
	if p.has_method("is_in_perfect_block_window") and bool(p.call("is_in_perfect_block_window")):
		return
	if not p.has_method("can_open_perfect_block") or not bool(p.call("can_open_perfect_block")):
		return
	var dn = p.get("defend")
	if dn == null or not is_instance_valid(dn) or not bool(dn.on):
		return
	var d = _tracked.get(int(p.get_instance_id()))
	if d == null:
		return
	# Player.input Jump press: jump_press=true (this signal) -> _request_perfect_block().
	# Temporarily make can_open_perfect_block() false for that immediately following call only.
	dn.on = false
	d.jump_suppressed = true
	call_deferred("_restore_defend", p)


func _restore_defend(p) -> void:
	if p == null or not is_instance_valid(p):
		return
	var d = _tracked.get(int(p.get_instance_id()))
	if d == null or not bool(d.get("jump_suppressed", false)):
		return
	d.jump_suppressed = false
	if bool(p.get("is_defend")) and not bool(p.defend.on):
		p.defend.on = true


# ============================ skill-key perfect block ============================

## Called by BetterPerfectBlock / BetterControls-compatible ActionNode stubs before any role skill.
## Returns true when this Skill press was consumed as a perfect-block request (caller must NOT run original skill).
func intercept_skill(p) -> bool:
	if not _applied or not _skill_triggers:
		return false
	if p == null or not is_instance_valid(p):
		return false
	if not is_instance_valid(Game):
		return false
	if p != Game.get("cur_player") and p != Game.get("cur_player_2p"):
		return false
	if not bool(p.get("is_local")):
		return false
	if _is_frozen_context():
		return false
	if int(p.get("state")) != int(Player.State.Player) or bool(p.get("disabled")):
		return false
	if not p.has_method("can_open_perfect_block") or not bool(p.call("can_open_perfect_block")):
		return false
	# Already in a window: consume the press so the character skill does not fire mid-block; no re-arm beyond official rules.
	if p.has_method("is_in_perfect_block_window") and bool(p.call("is_in_perfect_block_window")):
		return true
	return _trigger_perfect_block_via_jump(p)


func _send_action(p, action_name: String, pressed: bool) -> void:
	if not is_instance_valid(Game) or p == null or not is_instance_valid(p):
		return
	var suffix := "1"
	var map = Game.get("map")
	if map != null and bool(map.get("is_same_screen_fight")) and int(p.get("team_dir")) == -1:
		suffix = "-1"
	var ev := InputEventAction.new()
	ev.action = action_name + suffix
	ev.pressed = pressed
	Game._input(ev)


func _trigger_perfect_block_via_jump(p) -> bool:
	var prev = _inject_player
	_inject_player = p
	# Official Jump press -> Player.input -> _request_perfect_block() (host arms official window / client sends perfectBlockRequest).
	_send_action(p, "Jump", true)
	# Release is sent right after: airborne here (can_open requires not on floor), so Player.input only resets jump_press/bar, never jumps.
	_send_action(p, "Jump", false)
	_inject_player = prev
	# On a non-authority client the official window lives on the host's copy; mirror old optimistic local golden shield for one window duration.
	if not bool(Game.get("is_host_handler")):
		var d = _tracked.get(int(p.get_instance_id()))
		if d != null:
			var win_ms := int(round(float(Player.PERFECT_BLOCK_WINDOW_TIME) * 1000.0))
			d.opt_until = Time.get_ticks_msec() + win_ms
	return true


## Hardware keyboard/gamepad path for characters whose ActionNode is not one of our stubs (e.g. Getter from BetterSkinGetter).
## OS InputEvent reaches here before Game._input; legal Skill presses are consumed, everything else is left untouched.
func _input(event: InputEvent) -> void:
	if not _applied or not _skill_triggers or event == null:
		return
	if not (event.is_action_pressed("Skill1") or event.is_action_pressed("Skill-1")):
		return
	if not is_inside_tree():
		return
	var targets: Array = []
	for key in ["cur_player", "cur_player_2p"]:
		var cp = Game.get(key) if is_instance_valid(Game) else null
		if cp != null and is_instance_valid(cp) and not targets.has(cp):
			targets.append(cp)
	for p in targets:
		if intercept_skill(p):
			get_viewport().set_input_as_handled()
			return
