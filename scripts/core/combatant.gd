class_name Combatant
extends RefCounted
## 战斗单位运行时状态。玩家队友的实例跨战斗持久（HP / 信赖 / 创伤）。

const SLOTS := ["main", "off", "core", "relic"]

var id: String = ""
var name: String = ""
var is_player: bool = false
var member: PartyMemberData
var monster: MonsterData
var hp: int = 1
var sp: int = 0
var row: int = 0
var statuses: Dictionary = {}
var equip: Dictionary = {"main": "", "off": "", "core": "", "relic": ""}
var trust: int = 0
var strain: int = 0
var corrupted: bool = false
var idle_turns: int = 0
var acted: bool = false
var ai_counter: int = 0
var phase: int = 1
var hp_cap: int = 0
var mods: Dictionary = {"atk": 0, "def": 0, "agi": 0}
var extra_tags: Array = []
var battle_flags: Dictionary = {}


static func from_member(m: PartyMemberData) -> Combatant:
	var c := Combatant.new()
	c.id = m.id
	c.name = m.name
	c.is_player = true
	c.member = m
	for k in m.start_equip.keys():
		c.equip[k] = m.start_equip[k]
	c.hp = c.max_hp()
	c.sp = c.max_sp()
	return c


static func from_monster(m: MonsterData, suffix: String = "") -> Combatant:
	var c := Combatant.new()
	c.id = m.id
	c.name = m.name + suffix
	c.monster = m
	c.row = m.row
	c.hp_cap = m.hp
	c.hp = m.hp
	return c


func reset_battle_state() -> void:
	statuses.clear()
	mods = {"atk": 0, "def": 0, "agi": 0}
	battle_flags = {}
	idle_turns = 0
	acted = false


func alive() -> bool:
	return hp > 0


func is_hero() -> bool:
	return is_player and id == "hero"


## 时间逆转后，每位被收服的异化女性给予主角的“簇拥”加成
func _ent_bonus() -> int:
	return GS.captured_count() if (is_hero() and GS.awakened()) else 0


func _eq_sum(stat: String) -> int:
	var total := 0
	for slot in equip.keys():
		var e: EquipmentData = DB.eq(equip[slot])
		if e == null:
			continue
		match stat:
			"atk": total += e.atk
			"def": total += e.defense
			"agi": total += e.agi
			"hp": total += e.hp
	return total


func max_hp() -> int:
	if is_player:
		return member.base_hp + member.growth_hp * (GS.level - 1) + _eq_sum("hp") + 10 * _ent_bonus()
	return hp_cap


func max_sp() -> int:
	if is_player:
		return member.base_sp + int((GS.level - 1) / 2)
	return 0


func atk() -> int:
	var v := 0
	if is_player:
		v = member.atk + (GS.level - 1) + _eq_sum("atk") + 3 * _ent_bonus()
		if corrupted:
			v += 4
	else:
		v = monster.atk
	v += int(mods.atk)
	if has_status("inspire"):
		v += 3
	return maxi(v, 0)


func defense() -> int:
	var v := 0
	if is_player:
		v = member.defense + int((GS.level - 1) / 3) + _eq_sum("def") + 2 * _ent_bonus()
		if GS.oath_active():
			v += 2
	else:
		v = monster.defense
	v += int(mods.def)
	if has_status("frenzy"):
		v -= 4
	if has_status("bulwark"):
		v += 8
	return maxi(v, 0)


func agi() -> int:
	var v := 0
	if is_player:
		v = member.agi + _eq_sum("agi")
	else:
		v = monster.agi
	v += int(mods.agi)
	if has_status("bind"):
		v -= 4
	if has_status("inspire"):
		v += 2
	if has_status("haste"):
		v += 3
	return maxi(v, 1)


func tags() -> Array:
	if is_player:
		return ["flesh"]
	var t: Array = Array(monster.tags)
	t.append_array(extra_tags)
	return t


func has_tag(t: String) -> bool:
	return t in tags()


func is_spiritual() -> bool:
	return has_tag("spirit") or has_tag("resonant") or has_tag("mixed")


func weapon() -> EquipmentData:
	return DB.eq(equip.get("main", ""))


func weapon_name() -> String:
	var w := weapon()
	return w.name if w != null else "拳头"


func attack_type() -> String:
	if not is_player:
		return monster.attack_type
	var w := weapon()
	return w.dmg_type if w != null else "blunt"


func is_ranged() -> bool:
	var w := weapon()
	return is_player and w != null and w.ranged


func has_trait(t: String) -> bool:
	if not is_player:
		return false
	for slot in equip.keys():
		var e: EquipmentData = DB.eq(equip[slot])
		if e != null and (e.trait_id == t or t in e.extra_traits):
			return true
	return false


## 武器（主手）是否带某个融合特性
func weapon_has(t: String) -> bool:
	var w := weapon()
	return w != null and (w.trait_id == t or t in w.extra_traits)


func skill_list() -> Array:
	if not is_player:
		return []
	var arr: Array = Array(member.skills)
	if is_hero() and GS.awakened():
		arr.append("dissect")
		for ab in GS.captured.keys():
			arr.append("co_" + ab)
	for slot in equip.keys():
		var e: EquipmentData = DB.eq(equip[slot])
		if e != null and e.grants_skill != "" and not (e.grants_skill in arr):
			arr.append(e.grants_skill)
	return arr


func apt_classes() -> Array:
	var a: Array = Array(member.apt_classes)
	if is_hero() and GS.awakened():
		a.append("stitcher")
	return a


func can_equip(e: EquipmentData) -> bool:
	if e.slot == "core" and not (is_hero() and GS.awakened()):
		return false
	if e.aptitude.is_empty():
		return true
	for a in apt_classes():
		if a in e.aptitude:
			return true
	return false


func add_status(s: String, turns: int) -> void:
	statuses[s] = maxi(int(statuses.get(s, 0)), turns)


func has_status(s: String) -> bool:
	return int(statuses.get(s, 0)) > 0


func status_text() -> String:
	var parts: Array = []
	for k in statuses.keys():
		if int(statuses[k]) > 0:
			parts.append(DB.STATUS_CN.get(k, k))
	if parts.is_empty():
		return ""
	return "[" + "/".join(parts) + "]"


func heal(n: int) -> int:
	var before := hp
	hp = mini(max_hp(), hp + n)
	return hp - before


func serialize() -> Dictionary:
	return {"id": id, "hp": hp, "sp": sp, "equip": equip.duplicate(), "trust": trust, "strain": strain, "corrupted": corrupted}


static func deserialize(d: Dictionary) -> Combatant:
	var c := Combatant.from_member(DB.members[d.id])
	var eq: Dictionary = d.get("equip", {})
	for k in eq.keys():
		if k in SLOTS:
			c.equip[k] = str(eq[k])
	c.hp = int(d.get("hp", c.max_hp()))
	c.sp = int(d.get("sp", c.max_sp()))
	c.trust = int(d.get("trust", 0))
	c.strain = int(d.get("strain", 0))
	c.corrupted = bool(d.get("corrupted", false))
	return c
