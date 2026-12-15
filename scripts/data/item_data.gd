class_name ItemData
extends Resource
## 消耗品 / 钥匙 / 剧情信物 / 杂物（缝合素材） / 拼合造物

@export var id: String = ""
@export var name: String = ""
@export var kind: String = "material"   # heal / throw / spirit / cleanse / lore / key / token / material / gold / mashup
@export var power: int = 0
@export var dmg_type: String = ""
@export var battle_use: bool = false
@export var field_use: bool = false
@export var target: String = "none"     # ally / enemy / any / none / party / enemies
@export var effect: String = ""
@export_multiline var description: String = ""
@export var value: int = 0
## 缝合素材的“本质”：salt / metal / rot / sound / ash / clock / flesh / wax / holy / river / whisper
@export var essence: String = ""
## 拼合造物：效果钩子 / 不稳定度 / 浸染 / 持续回合
@export var effect_id: String = ""
@export var risk: float = 0.0
@export var corrupt: int = 0
@export var rounds: int = 0
