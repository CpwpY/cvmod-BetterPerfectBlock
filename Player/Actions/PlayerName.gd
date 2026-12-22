extends "res://Unit/Player/Actions/PlayerName.gd"
## BetterPerfectBlock：技能键预拦截 + 与 BetterControls 1.1.6+ 兼容的共用控制器引导。
## skill()：先询问 perfect_block_skill_prehook 组；返回 true 表示本次 Skill 已转为完美拦网，不执行原角色技能。
## 非合法时机所有 hook 返回 false，照常 super.skill()（含 BetterSkinGetter 的 Getter 等角色技能）。
const CONTROLLER_FILE := "Controller.gd"
const TAG := "[ModLoader]"
const BPB_HOOK_GROUP := "perfect_block_skill_prehook"


func skill() -> bool:
	for hook in get_tree().get_nodes_in_group(BPB_HOOK_GROUP):
		if hook.has_method("intercept_skill") and bool(hook.call("intercept_skill", player)):
			return false
	return super.skill()


func _ready() -> void:
	super()
	_boot_controllers()


func _boot_controllers() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var root := tree.root
	if root == null:
		return
	var dir := DirAccess.open("user://mods")
	if dir == null:
		return
	for mod_name in dir.get_directories():
		if mod_name.begins_with("_") or mod_name == "BetterPerfectBlock":
			continue
		var path: String = "user://mods/" + mod_name + "/" + CONTROLLER_FILE
		if not ResourceLoader.exists(path):
			continue
		var key: String = "ctrl_booted__" + mod_name
		if root.has_meta(key):
			continue
		var script = load(path)
		if script == null:
			push_warning(TAG + " 控制器加载失败: " + path)
			continue
		root.set_meta(key, true)
		var node := Node.new()
		node.name = mod_name + "_Controller"
		node.set_script(script)
		root.add_child.call_deferred(node)
