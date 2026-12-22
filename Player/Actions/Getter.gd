extends "user://mods/BetterSkinGetter/Player/Actions/Getter.gd"
## BetterPerfectBlock：Getter（BetterSkinGetter）的技能键预拦截包装。
## 合法完美拦网时机由 BetterPerfectBlock 接管；其他时机原样调用 BetterSkinGetter 的 Getter.skill()。
func skill() -> bool:
	for hook in get_tree().get_nodes_in_group("perfect_block_skill_prehook"):
		if hook.has_method("intercept_skill") and bool(hook.call("intercept_skill", player)):
			return false
	return super.skill()
