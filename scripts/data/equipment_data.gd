class_name EquipmentData
extends Resource
## 装备数据：功能 + 怪癖双行文本。trait_id / extra_traits 是战斗结算中的特性钩子键。
## 四大槽位：main 主手武装 / off 副手·防具 / core 缝合核心（畸变） / relic 信物·圣器

@export var id: String = ""
@export var name: String = ""
@export var slot: String = "main"
@export var kind_label: String = ""        # 例：近战｜全员
@export var aptitude: PackedStringArray = []   # 空 = 全员可用；否则为职业 id 列表
@export var atk: int = 0
@export var defense: int = 0
@export var agi: int = 0
@export var hp: int = 0
@export var dmg_type: String = "slash"
@export var ranged: bool = false
@export var trait_id: String = ""
@export var trait_name: String = ""
@export_multiline var trait_desc: String = ""
@export_multiline var description: String = ""
@export var grants_skill: String = ""
@export var event_only: bool = false
## 融合附加特性（forged / infused / maddened ...）
@export var extra_traits: PackedStringArray = []
@export var fusions: PackedStringArray = []      # 已完成的融合方向 F / I / M
@export var base_id: String = ""

const SLOT_CN := {"main": "主手武装", "off": "副手/防具", "core": "缝合核心", "relic": "信物/圣器"}


func stat_text() -> String:
	var parts: Array = []
	if atk != 0:
		parts.append("攻%+d" % atk)
	if defense != 0:
		parts.append("防%+d" % defense)
	if agi != 0:
		parts.append("敏%+d" % agi)
	if hp != 0:
		parts.append("HP%+d" % hp)
	return " ".join(parts)


## 克制倾向：抗实体 / 抗灵体 / 双界
func tendency() -> String:
	if slot != "main":
		return ""
	var anti_spirit := dmg_type in ["holy", "light", "warm", "dark"] or "infused" in extra_traits \
		or trait_id in ["dual_realm", "silver_arrow", "resonance", "warm_spirit"]
	var anti_entity := dmg_type in ["slash", "pierce", "blunt"]
	if anti_spirit and anti_entity:
		return "双界"
	if anti_spirit:
		return "抗灵体"
	return "抗实体"
