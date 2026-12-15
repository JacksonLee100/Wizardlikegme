class_name PartyMemberData
extends Resource
## 队友数据：基础属性 + 心理刻度台词库

@export var id: String = ""
@export var name: String = ""
@export var class_id: String = ""
@export var class_cn: String = ""
@export var apt_classes: PackedStringArray = []   # 视为哪些职业（决定装备适性）
@export var preferred_row: int = 0
@export var base_hp: int = 20
@export var growth_hp: int = 4
@export var base_sp: int = 2
@export var atk: int = 5
@export var defense: int = 1
@export var agi: int = 5
@export var skills: PackedStringArray = []
@export var start_equip: Dictionary = {}
@export_multiline var personality: String = ""
## 台词键：join / like / dislike / front / idle / camp / leave / black
@export var lines: Dictionary = {}


func line(key: String) -> String:
	var arr = lines.get(key, [])
	if arr is Array and not arr.is_empty():
		return arr.pick_random()
	return ""
