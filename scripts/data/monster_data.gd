class_name MonsterData
extends Resource
## 怪物数据。形体标签决定双轨克制倍率：flesh 实体 / shell 硬壳 / soft 软体 / spirit 灵体 / undead 不死(圣水加成)

@export var id: String = ""
@export var name: String = ""
@export var tags: PackedStringArray = []
@export var tag_label: String = ""
@export var row: int = 0                 # 0 前排 / 1 后排
@export var hp: int = 10
@export var atk: int = 5
@export var defense: int = 0
@export var agi: int = 5
@export var attack_type: String = "slash"
@export var attack_verb: String = "攻击"
@export var ai: String = "basic"
@export_multiline var description: String = ""
@export_multiline var mechanic: String = ""
## 形如 "herb:0.4" 的掉落条目（物品/装备 id : 概率）
@export var common_drops: PackedStringArray = []
@export var rare_drops: PackedStringArray = []
@export var gold_min: int = 0
@export var gold_max: int = 0
@export var xp: int = 0
## 派系：salt（盐蚀/构装守卫） 与 rot（腐殖/怨念造物） 互斥，可触发怪物内斗；"" 为无派系
@export var faction: String = ""
@export var is_elite: bool = false
@export var is_boss: bool = false
