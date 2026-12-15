class_name Col
## BBCode 配色约定

const DMG := "#e5675a"      # 伤害
const HEAL := "#7ccf7c"     # 治疗
const WEAK := "#f0c05a"     # 克制 / 关键
const RESIST := "#7d7d7d"   # 抵抗 / 无效
const LOOT := "#6fb3ef"     # 掉落
const TALK := "#c9a0dc"     # 队友台词
const SYS := "#8fa1ab"      # 系统
const ENEMY := "#d4926a"    # 敌方
const ALLY := "#a8c8e8"     # 我方
const DARK := "#a070c0"     # 黑蜡 / 异化
const PLACE := "#d8cfa8"    # 地点


static func c(text: String, color: String) -> String:
	return "[color=%s]%s[/color]" % [color, text]
