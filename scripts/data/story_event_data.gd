class_name StoryEventData
extends Resource
## 剧情事件：文本与选项为数据，条件与结果由 Story 运行器按 (事件id, 选项id) 解释执行

@export var id: String = ""
@export var title: String = ""
@export_multiline var text: String = ""
## 每项 {"id": String, "label": String}
@export var choices: Array = []
