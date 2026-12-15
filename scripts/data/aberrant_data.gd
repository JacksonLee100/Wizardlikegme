class_name AberrantData
extends Resource
## 异化女性：时间逆转后才能“看见”的存在。收服线、协同技与隐藏图鉴（彩色油画肖像）数据。

@export var id: String = ""
@export var name: String = ""
@export var title: String = ""
@export var cell: Vector2i = Vector2i.ZERO
## 油画肖像程序化笔触使用的色板（若存在 res://art/portraits/<id>.png 则优先显示图片）
@export var palette: PackedColorArray = []
@export_multiline var visual: String = ""      # 图鉴【立绘】描述，与 art/portraits/<id>.png 的画面对应
@export_multiline var backstory: String = ""
@export_multiline var revealed: String = ""    # 逆转后显影文本
@export var offering: String = ""              # 所需信物 item id
@export var need_trait: String = ""            # 额外需要的装备特性（如安魂银铃 requiem）
@export var offer_label: String = ""
@export var right_reply: String = ""
@export var wrong_replies: PackedStringArray = []
@export var violent_label: String = ""
@export var violent_item: String = ""          # 粗暴选项需要的物品（如火油）
@export var grief_monsters: PackedStringArray = []   # 说错话时引来的战斗
@export var coop_name: String = ""
@export var coop_desc: String = ""
@export_multiline var capture_text: String = ""
@export_multiline var lost_text: String = ""
