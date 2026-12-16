extends Node
## 全局游戏状态（V3）：队伍、背包、位置、剧情旗标、周目/时间逆转、浸染、异类收服、存档

const SAVE_PATH := "user://sunken_chapel_save_v3.json"
## 已达成结局单独存放：与存档位无关，读旧档、重新开始都不会丢
var endings_path := "user://sunken_chapel_endings.json"
const XP_TABLE := [0, 30, 75, 135, 210, 300, 410, 540, 700, 880]
const START_POS := Vector2i(1, 6)

var party: Array = []        # Combatant，下标 = 站位（0 前 / 1 中 / 2 后）
var reserve: Array = []      # 在营地等候的队友
var inventory: Dictionary = {}
var bag: Array = []          # 未穿戴的装备 id（含融合派生 id）
var gold: int = 0
var level: int = 1
var xp: int = 0
var pos: Vector2i = START_POS
var prev_pos: Vector2i = START_POS
var facing: int = 1          # 0 北 1 东 2 南 3 西
var explored: Dictionary = {}
var flags: Dictionary = {}
var rest_charges: int = 3
var steps: int = 0
var steps_since_battle: int = 0
var light_steps: int = 0
var battles_won: int = 0
var bestiary: Dictionary = {}
var scroll_index: int = 0
## V3
var loop: int = 1                    # 1 = 一周目（普通人）；2 = 时间逆转后（畸变缝合师）
var corruption: int = 0              # 浸染度 0~100
var captured: Dictionary = {}        # 已收服的异化女性 id
var lost: Dictionary = {}            # 永远失去的异化女性 id
var codex: Dictionary = {}           # 图鉴中已见过的异化女性
var endings_seen: Dictionary = {}


func _ready() -> void:
	load_endings()


func new_game() -> void:
	party = [Combatant.from_member(DB.members["hero"])]
	reserve = []
	inventory = {"herb": 1, "bandage": 1}
	bag = []
	gold = 5
	level = 1
	xp = 0
	_reset_world()
	battles_won = 0
	bestiary = {}
	loop = 1
	corruption = 0
	captured = {}
	lost = {}
	codex = {}


func _reset_world() -> void:
	pos = START_POS
	prev_pos = START_POS
	facing = 1
	explored = {}
	flags = {}
	rest_charges = 3
	steps = 0
	steps_since_battle = 0
	light_steps = 0
	scroll_index = 0
	mark_explored(pos)


## 时间逆转：世界与队伍回到起点；主角保留等级、经历与“看见”的能力
func time_reverse() -> void:
	var kept_gold := int(gold / 2)
	_reset_world()
	loop = 2
	corruption = 10
	captured = {}
	lost = {}
	var hero := Combatant.from_member(DB.members["hero"])
	hero.equip["main"] = "scalpel"
	hero.equip["relic"] = "eye_oracle"
	hero.hp = hero.max_hp()
	hero.sp = hero.max_sp()
	party = [hero]
	reserve = []
	inventory = {"herb": 2, "bandage": 1}
	bag = ["dagger_rusty"]
	gold = kept_gold


func awakened() -> bool:
	return loop >= 2


# ---------------------------------------------------------------- 队伍
func hero() -> Combatant:
	for c in party:
		if c.id == "hero":
			return c
	return party[0]


func get_member(id: String) -> Combatant:
	for c in party:
		if c.id == id:
			return c
	return null


func in_party(id: String) -> bool:
	return get_member(id) != null


func companions() -> Array:
	return party.filter(func(c): return c.id != "hero")


func all_companions() -> Array:
	var arr: Array = companions()
	arr.append_array(reserve)
	return arr


func set_rows() -> void:
	for i in party.size():
		party[i].row = i


func oath_active() -> bool:
	if not in_party("gareth"):
		return false
	for c in party:
		if c.equip.get("main", "") == "sword_oath":
			return true
	return false


func any_trait(t: String) -> bool:
	for c in party:
		if c.has_trait(t):
			return true
	return false


func total_strain() -> int:
	var s := 0
	for c in companions():
		s += c.strain
	return s


func max_strain() -> int:
	var s := 0
	for c in companions():
		s = maxi(s, c.strain)
	return s


func change_trust(c: Combatant, d: int) -> void:
	c.trust = clampi(c.trust + d, -10, 10)


func change_strain(c: Combatant, d: int) -> void:
	c.strain = clampi(c.strain + d, 0, 10)


## 浸染度变化，返回跨越的阶段提示
func add_corruption(d: int) -> void:
	corruption = clampi(corruption + d, 0, 100)


func captured_count() -> int:
	return captured.size()


## 人类队友疏离阶段：0 无 / 1 困惑与试探 / 2 戒备与隔阂 / 3 彻底决裂
func alienation_stage() -> int:
	if not awakened():
		return 0
	var c := captured_count()
	if c >= 4 or corruption >= 75:
		return 3
	if c >= 2 or corruption >= 45:
		return 2
	if c >= 1 or corruption >= 20:
		return 1
	return 0


static func corruption_word(v: int) -> String:
	if v < 20:
		return "浅表"
	if v < 45:
		return "初显"
	if v < 75:
		return "中阶"
	return "深度浸染"


static func trust_word(t: int) -> String:
	if t <= -5:
		return "濒临决裂"
	if t < 0:
		return "猜疑"
	if t <= 2:
		return "观望"
	if t <= 5:
		return "信赖"
	return "生死相托"


static func strain_word(s: int, corrupted: bool = false) -> String:
	if corrupted:
		return "异化"
	if s <= 2:
		return "镇定"
	if s <= 4:
		return "疲惫"
	if s <= 7:
		return "动摇"
	if s <= 9:
		return "濒临崩溃"
	return "崩溃"


# ---------------------------------------------------------------- 背包
func add_item(id: String, n: int = 1) -> void:
	inventory[id] = int(inventory.get(id, 0)) + n


func remove_item(id: String, n: int = 1) -> bool:
	if count(id) < n:
		return false
	inventory[id] = count(id) - n
	if inventory[id] <= 0:
		inventory.erase(id)
	return true


func count(id: String) -> int:
	return int(inventory.get(id, 0))


func has_item(id: String) -> bool:
	return count(id) > 0


## 拥有的缝合素材：[[id, essence], ...]
func materials() -> Array:
	var arr: Array = []
	for k in inventory.keys():
		var it: ItemData = DB.items.get(k)
		if it != null and it.essence != "" and it.kind == "material":
			arr.append(k)
	return arr


func owns_equipment(id: String) -> bool:
	if id in bag:
		return true
	for c in party + reserve:
		for s in c.equip.keys():
			if c.equip[s] == id:
				return true
	return false


func take_equipment(id: String) -> bool:
	if id in bag:
		bag.erase(id)
		return true
	for c in party + reserve:
		for s in c.equip.keys():
			if c.equip[s] == id:
				c.equip[s] = ""
				return true
	return false


# ---------------------------------------------------------------- 成长
func xp_to_next() -> int:
	if level >= XP_TABLE.size():
		return 0
	return XP_TABLE[level] - xp


func add_xp(n: int) -> Array:
	var msgs: Array = []
	xp += n
	while level < XP_TABLE.size() and xp >= XP_TABLE[level]:
		var old_hp := {}
		for c in party + reserve:
			old_hp[c] = c.max_hp()
		level += 1
		for c in party + reserve:
			c.hp += c.max_hp() - int(old_hp[c])
			c.sp = mini(c.sp + 1, c.max_sp())
		msgs.append("队伍等级提升至 Lv.%d —— 生命与力量随伤疤一同增长。" % level)
	return msgs


func mark_explored(p: Vector2i) -> void:
	explored["%d,%d" % [p.x, p.y]] = true


func is_explored(p: Vector2i) -> bool:
	return explored.has("%d,%d" % [p.x, p.y])


# ---------------------------------------------------------------- 结局记录
func record_ending(id: String) -> void:
	if endings_seen.has(id):
		return
	endings_seen[id] = true
	var f := FileAccess.open(endings_path, FileAccess.WRITE)
	if f == null:
		push_warning("无法写入结局记录：%s" % endings_path)
		return
	f.store_string(JSON.stringify(endings_seen.keys()))
	f.close()


func load_endings() -> void:
	endings_seen = {}
	if not FileAccess.file_exists(endings_path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(endings_path))
	if data is Array:
		for k in data:
			endings_seen[str(k)] = true


# ---------------------------------------------------------------- 存档
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	var data := {
		"party": party.map(func(c): return c.serialize()),
		"reserve": reserve.map(func(c): return c.serialize()),
		"inventory": inventory, "bag": bag, "gold": gold, "level": level, "xp": xp,
		"pos": [pos.x, pos.y], "facing": facing, "explored": explored, "flags": flags,
		"rest_charges": rest_charges, "steps": steps, "battles_won": battles_won,
		"bestiary": bestiary, "scroll_index": scroll_index,
		"loop": loop, "corruption": corruption, "captured": captured, "lost": lost, "codex": codex,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	return true


func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if not (data is Dictionary):
		return false
	level = int(data.get("level", 1))
	loop = int(data.get("loop", 1))
	captured = data.get("captured", {})
	party = []
	for d in data.get("party", []):
		party.append(Combatant.deserialize(d))
	reserve = []
	for d in data.get("reserve", []):
		reserve.append(Combatant.deserialize(d))
	inventory = {}
	var inv: Dictionary = data.get("inventory", {})
	for k in inv.keys():
		inventory[k] = int(inv[k])
	bag = []
	for e in data.get("bag", []):
		bag.append(str(e))
	gold = int(data.get("gold", 0))
	xp = int(data.get("xp", 0))
	var p: Array = data.get("pos", [START_POS.x, START_POS.y])
	pos = Vector2i(int(p[0]), int(p[1]))
	prev_pos = pos
	facing = int(data.get("facing", 1))
	explored = data.get("explored", {})
	flags = data.get("flags", {})
	rest_charges = int(data.get("rest_charges", 0))
	steps = int(data.get("steps", 0))
	battles_won = int(data.get("battles_won", 0))
	bestiary = data.get("bestiary", {})
	scroll_index = int(data.get("scroll_index", 0))
	corruption = int(data.get("corruption", 0))
	lost = data.get("lost", {})
	codex = data.get("codex", {})
	# 兼容旧存档：其中的结局记录并入独立文件
	for k in data.get("endings_seen", {}).keys():
		record_ending(k)
	steps_since_battle = 0
	light_steps = 0
	set_rows()
	return true
