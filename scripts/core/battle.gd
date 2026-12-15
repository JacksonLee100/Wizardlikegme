class_name Battle
extends RefCounted
## 回合制战斗结算（V3）：实体/灵体双轨倍率 + 装备/融合特性钩子 + 怪物内斗 + 拼合造物 + 异类协同 + 队友心理刻度

var party: Array = []
var enemies: Array = []
var summons: Array = []           # 拼合召唤体 {name, power, dtype, rounds, risk}
var log_fn: Callable
var round_num: int = 0
var outcome: String = ""          # "" / win / lose / fled
var flee_allowed: bool = true
var is_elite: bool = false
var is_boss: bool = false
var boss_choice_pending: bool = false
var boss_choice_done: bool = false
var last_mult: float = 1.0
var last_killed: bool = false
var trust_gains: Dictionary = {}
var coop_used: Dictionary = {}
var madness_used: bool = false


func setup(enemy_ids: Array, p: Array, opts: Dictionary = {}) -> void:
	party = p
	var counts := {}
	for eid in enemy_ids:
		counts[eid] = int(counts.get(eid, 0)) + 1
	var seen := {}
	for eid in enemy_ids:
		var md: MonsterData = DB.monsters[eid]
		var suffix := ""
		if int(counts[eid]) > 1:
			seen[eid] = int(seen.get(eid, 0)) + 1
			suffix = "ABCDEF"[int(seen[eid]) - 1]
		var e := Combatant.from_monster(md, suffix)
		if md.is_elite:
			is_elite = true
		if md.is_boss:
			is_boss = true
			if GS.awakened():
				e.hp_cap = 460
				e.mods.atk = 4
				e.mods.def = 2
			if GS.has_item("manuscript"):
				e.hp_cap = int(e.hp_cap * 0.85)
				e.mods.def -= 2
			e.hp = e.hp_cap
		elif GS.awakened():
			# 逆转后敌压提升
			e.hp_cap = int(md.hp * 1.15)
			e.hp = e.hp_cap
			e.mods.atk = int(ceil(md.atk * 0.15))
		enemies.append(e)
	flee_allowed = not opts.get("no_flee", false) and not is_boss
	for c in party:
		c.reset_battle_state()
		if GS.flags.get("morale_low", false):
			c.mods.agi -= 2
	if GS.flags.get("morale_low", false):
		GS.flags.erase("morale_low")
		_log(Col.c("信使的哀求声还在耳边打转。队伍的脚步有些发沉（本场敏捷-2）。", Col.SYS))
	_announce_rivalry()


func _announce_rivalry() -> void:
	var f := {}
	for e in enemies:
		if e.monster.faction != "":
			f[e.monster.faction] = true
	if f.size() >= 2:
		_log(Col.c("盐蚀与腐殖的气息在同一片黑暗里相撞——它们彼此仇视。（可能爆发【怪物内斗】；【诱饵】可以挑动它）", Col.WEAK))


func _log(t: String) -> void:
	if log_fn.is_valid():
		log_fn.call(t)


func _n(c: Combatant) -> String:
	return Col.c(c.name, Col.ALLY if c.is_player else Col.ENEMY)


func alive_party() -> Array:
	return party.filter(func(c): return c.alive())


func alive_enemies() -> Array:
	return enemies.filter(func(c): return c.alive())


func front_enemies() -> Array:
	var fr := alive_enemies().filter(func(e): return e.row == 0)
	return fr if not fr.is_empty() else alive_enemies()


func valid_targets(c: Combatant, ranged: bool) -> Array:
	return alive_enemies() if ranged else front_enemies()


func can_melee(c: Combatant) -> bool:
	return c.row <= 1 or c.is_ranged()


# ---------------------------------------------------------------- 状态行
func status_line() -> String:
	var rn := ["前", "中", "后"]
	var en: Array = []
	for e in enemies:
		if not e.alive():
			continue
		var hpc := Col.DMG if e.hp * 3 < e.hp_cap else Col.ENEMY
		var r := "后排" if e.row == 1 else "前排"
		en.append("%s%s %s %s" % [Col.c(e.name, Col.ENEMY), Col.c("(" + r + ")", Col.RESIST),
			Col.c("%d/%d" % [e.hp, e.hp_cap], hpc), Col.c(e.status_text(), Col.WEAK)])
	var pl: Array = []
	for c in party:
		var hpc := Col.DMG if c.hp * 3 < c.max_hp() else Col.HEAL
		var s := "%s·%s %s 位%d/%d %s" % [rn[c.row], Col.c(c.name, Col.ALLY), Col.c("%d/%d" % [c.hp, c.max_hp()], hpc),
			c.sp, c.max_sp(), Col.c(c.status_text(), Col.WEAK)]
		if not c.alive():
			s = "%s·%s %s" % [rn[c.row], Col.c(c.name, Col.RESIST), Col.c("倒地", Col.DMG)]
		pl.append(s)
	var sm := ""
	if not summons.is_empty():
		sm = "\n造物：" + " ｜ ".join(summons.map(func(s): return Col.c("%s(%d回合)" % [s.name, s.rounds], Col.DARK)))
	return "[b]—— 第 %d 回合 ——[/b]\n敌：%s\n我：%s%s" % [round_num + 1, " ｜ ".join(en), " ｜ ".join(pl), sm]


# ---------------------------------------------------------------- 倍率
func form_mult(tgt: Combatant, dtype: String) -> float:
	if tgt.is_player:
		return 1.0
	var m := 1.0
	for t in tgt.tags():
		var row: Dictionary = DB.FORM_TABLE.get(t, {})
		m *= float(row.get(dtype, 1.0))
	return clampf(m, 0.1, 3.0)


func _attacker_mult(att: Combatant, tgt: Combatant, dtype: String, base: float, opts: Dictionary, notes: Array) -> float:
	var m := base
	if not att.is_player or tgt.is_player:
		return m
	var weapon_use: bool = opts.get("weapon", false)
	var spirit := tgt.is_spiritual()
	var hard := tgt.has_tag("flesh") or tgt.has_tag("shell")
	if weapon_use:
		if att.weapon_has("light_finish") and tgt.hp * 2 < tgt.hp_cap:
			m *= 1.3
			notes.append("轻便补刀")
		if att.weapon_has("heavy_might") and tgt.has_tag("flesh") and not tgt.acted:
			m *= 1.4
			tgt.add_status("off_balance", 1)
			notes.append("势大力沉")
		if att.weapon_has("pierce_flesh") and dtype == "pierce":
			if spirit:
				m *= 0.6
			elif tgt.has_tag("flesh") or tgt.has_tag("soft"):
				m *= 1.6
				notes.append("穿刺实躯")
		if att.weapon_has("crush") and hard:
			m *= 1.3
			notes.append("碎甲裂骨")
			if randf() < 0.3:
				tgt.mods.def -= 3
				notes.append("护甲-3")
		if att.weapon_has("oath") and hard and not spirit:
			m *= 1.3
			notes.append("兄长之誓")
		if att.weapon_has("dissect") and tgt.has_tag("flesh"):
			m *= 1.3
			notes.append("拆解")
		if att.weapon_has("dual_realm"):
			var alt := form_mult(tgt, "holy")
			if alt > m:
				m = alt
				notes.append("双界裁决")
		if att.weapon_has("infused"):
			var alt3 := form_mult(tgt, "light") * 0.85
			if alt3 > m:
				m = alt3
				notes.append("注能")
		if att.weapon_has("silver_arrow"):
			var alt2 := form_mult(tgt, "light") * 0.9
			if alt2 > m:
				m = alt2
				notes.append("破邪银簇")
			elif tgt.has_tag("flesh"):
				m *= 1.3
				notes.append("破邪银簇")
		if att.weapon_has("resonance"):
			if spirit:
				m = maxf(m, 1.2)
				notes.append("清音剑鸣")
			for k in ["inspire", "charging"]:
				tgt.statuses.erase(k)
		if att.weapon_has("shatter") and tgt.has_tag("shell") and randf() < 0.25 and not tgt.monster.is_boss:
			tgt.add_status("stun", 1)
			notes.append("钟铁粉碎·眩晕")
	if spirit and att.has_trait("oracle_eye") and dtype in ["holy", "light", "warm", "dark"]:
		m *= 1.2
		notes.append("看见")
	if dtype in ["fire", "warm"] and att.has_trait("burn_heart"):
		m *= 1.3
		notes.append("燃心换力")
	if dtype == "warm" and spirit and att.has_trait("warm_spirit"):
		m *= 1.3
		notes.append("暖焰引灵")
	if opts.get("candle", false) and att.has_trait("warm_spirit"):
		m *= 1.5
		notes.append("暖焰引灵")
	if dtype == "dark" and att.is_hero() and GS.corruption >= 50:
		m *= 1.2
		notes.append("深度浸染")
	return m


# ---------------------------------------------------------------- 核心命中/伤害
func strike(att: Combatant, tgt: Combatant, dtype: String, opts: Dictionary = {}) -> int:
	last_mult = 1.0
	last_killed = false
	if not tgt.alive():
		return -1
	var is_phys: bool = dtype in DB.PHYSICAL
	var label: String = opts.get("label", "")
	# 典狱长：杂兵挡刀
	if att.is_player and not tgt.is_player and tgt.monster.ai == "warden" and is_phys and randf() < 0.3:
		var guards := alive_enemies().filter(func(e): return e != tgt and e.row == 0)
		if not guards.is_empty():
			var g: Combatant = guards.pick_random()
			_log("%s 一声令下，%s 扑上来挡下了这一击！" % [_n(tgt), _n(g)])
			tgt = g
	# 命中
	if not opts.get("sure", false):
		var hit := 82 + (att.agi() - tgt.agi()) * 3 + int(opts.get("hit", 0))
		if opts.get("spell", false):
			hit = 95
		if att.has_status("blind") and not att.has_trait("blue_light"):
			hit -= 30
		if att.has_status("curse_hit"):
			hit -= 20
		if att.has_status("dazed_hit"):
			hit -= 25
		if is_phys and not tgt.is_player and tgt.monster.ai == "bard" and not att.has_trait("blue_light") and not att.has_trait("oracle_eye"):
			hit -= 25
		if tgt.has_status("off_balance"):
			hit += 15
		hit = clampi(hit, 20, 98)
		if randi() % 100 >= hit:
			var how := "穿过一团虚影" if (is_phys and tgt.is_spiritual()) else "落空"
			_log("%s%s——%s，%s。" % [_n(att), ("的" + label) if label != "" else "的攻击", how, _n(tgt) + "毫发无伤"])
			return -1
	# 伤害
	var power := 0
	if opts.has("fixed"):
		power = int(opts.fixed) + randi_range(0, 4)
	else:
		power = att.atk() + int(opts.get("bonus", 0)) + randi_range(0, 4)
	var defense := float(tgt.defense())
	if opts.get("spell", false) or opts.has("fixed"):
		defense *= 0.5
	if opts.get("weapon", false):
		if att.weapon_has("shatter") and tgt.has_tag("shell"):
			defense *= 0.5
		if att.weapon_has("forged"):
			defense *= 0.7
	var raw := maxi(maxi(1, int(ceil(power * 0.3))), power - int(round(defense * 0.7)))
	var notes: Array = []
	var mult := form_mult(tgt, dtype)
	mult = _attacker_mult(att, tgt, dtype, mult, opts, notes)
	last_mult = mult
	mult *= float(opts.get("mult", 1.0))
	var crit := false
	if is_phys and randi() % 100 < 5 + int(att.agi() / 2) + int(opts.get("crit", 0)):
		crit = true
		mult *= 1.5
	var dmg := maxi(1, int(round(raw * mult)))
	if is_phys and last_mult <= 0.3:
		dmg = maxi(1, mini(dmg, 4))
	dmg = _defender_mods(att, tgt, dtype, dmg, notes)
	tgt.hp = maxi(0, tgt.hp - dmg)
	# 日志
	var verb := _verb(dtype)
	var src := label if label != "" else (att.weapon_name() if att.is_player else "")
	var head := "%s%s%s %s" % [_n(att), ("以" + src) if src != "" else "", verb, _n(tgt)]
	if not att.is_player:
		head = "%s %s %s" % [_n(att), att.monster.attack_verb if label == "" else label, _n(tgt)]
	var line := "%s，造成 %s 点%s伤害" % [head, Col.c(str(dmg), Col.DMG), DB.DMG_CN.get(dtype, "")]
	if crit:
		line += Col.c("〔暴击〕", Col.WEAK)
	if att.is_player and not tgt.is_player:
		if last_mult >= 1.3:
			line += Col.c("〔克制〕", Col.WEAK)
		elif last_mult <= 0.3:
			line += Col.c("〔无效：穿体而过〕" if tgt.is_spiritual() else "〔无效：弹开〕", Col.RESIST)
		elif last_mult <= 0.6:
			line += Col.c("〔折损〕", Col.RESIST)
	for nt in notes:
		line += Col.c("【%s】" % nt, Col.WEAK)
	_log(line + "。")
	# 浸染武器：吸血 / 反噬
	if att.is_player and opts.get("weapon", false) and att.weapon_has("maddened"):
		madness_used = true
		if last_mult <= 0.3:
			att.hp = maxi(1, att.hp - 4)
			_log(Col.c("错用克制——浸染的刀刃反咬了 %s 一口（反噬 4）。" % att.name, Col.DARK))
		else:
			var h := att.heal(int(dmg * 0.2))
			if h > 0:
				_log(Col.c("刀刃上的活体纹路吮吸着伤口，%s 恢复 %d HP。" % [att.name, h], Col.DARK))
	if att.is_player and opts.get("weapon", false) and att.has_trait("tendon") and randf() < 0.1:
		att.add_status("bleed", 2)
		_log(Col.c("过载的肌腱撕裂了 %s 自己的手臂——【流血】" % att.name, Col.DARK))
	if not tgt.alive():
		last_killed = true
		tgt.statuses.clear()
		if tgt.is_player:
			_log(Col.c("%s 倒下了！" % tgt.name, Col.DMG))
		elif tgt.is_spiritual() and not tgt.has_tag("flesh"):
			_log(Col.c("%s 发出一声叹息般的尖啸，消散了。" % tgt.name, Col.WEAK))
		else:
			_log(Col.c("%s 轰然倒下。" % tgt.name, Col.WEAK))
	_on_damaged(att, tgt, dtype, dmg, opts)
	return dmg


func _verb(dtype: String) -> String:
	return {"slash": "斩中", "pierce": "射穿", "blunt": "砸中", "fire": "点燃", "warm": "以暖焰包裹",
		"holy": "以圣言震荡", "light": "以灵光灼烧", "dark": "以黑焰吞噬", "sonic": "震荡"}.get(dtype, "击中")


func _defender_mods(att: Combatant, tgt: Combatant, dtype: String, dmg: int, notes: Array) -> int:
	if not tgt.is_player:
		if tgt.has_status("bulwark") and dtype in DB.PHYSICAL:
			notes.append("盐柱壁垒")
		return dmg
	var d := float(dmg)
	if tgt.has_status("guard"):
		d *= 0.4 if tgt.has_trait("shield_deflect") else 0.5
		if tgt.has_trait("bell_shield") and not att.is_player:
			att.add_status("dazed_hit", 1)
			notes.append("钟鸣震慑")
			if att.is_spiritual():
				att.hp = maxi(0, att.hp - 6)
	if tgt.has_status("veil"):
		d *= 0.4
		notes.append("盐纱卸力")
	if tgt.has_trait("salt_heart") and dtype in DB.PHYSICAL:
		d *= 0.85
	if tgt.has_trait("anti_cut"):
		if dtype in ["slash", "pierce"]:
			d *= 0.65
			notes.append("防割护喉")
		elif dtype == "blunt":
			d *= 1.2
	return maxi(1, int(round(d)))


func _on_damaged(att: Combatant, tgt: Combatant, dtype: String, dmg: int, opts: Dictionary) -> void:
	if tgt.is_player:
		_front_line_psych(att, tgt)
		# 窃语者：加深浸染
		if not att.is_player and att.monster.ai == "whisper" and tgt.is_hero() and GS.awakened():
			GS.add_corruption(1)
			_log(Col.c("低语钻进了你的骨缝里。（浸染+1）", Col.DARK))
		return
	var ai: String = tgt.monster.ai
	if tgt.alive() and dtype in ["fire", "warm"] and tgt.has_status("ember") and not opts.get("burst", false):
		tgt.statuses.erase("ember")
		_log(Col.c("余烬爆燃！", Col.WEAK))
		strike(att, tgt, "fire", {"fixed": 14, "sure": true, "burst": true, "label": "余烬爆燃"})
	elif tgt.alive() and opts.get("ember", false):
		tgt.add_status("ember", 3)
		_log("%s 身上残留着暗红的【余烬】。" % _n(tgt))
	if ai == "shroom" and dtype in ["fire", "warm"] and not tgt.battle_flags.get("spored", false):
		tgt.battle_flags["spored"] = true
		_log(Col.c("%s 的菌伞被引燃，轰地炸开一团紫褐色孢子！" % tgt.name, Col.WEAK))
		tgt.hp = maxi(0, tgt.hp - 10)
		for c in alive_party():
			if randf() < 0.35:
				try_status(c, "poison" if randf() < 0.6 else "blind", 3)
	if ai in ["nun", "bard", "wail", "whisper"] and tgt.alive() and dtype in ["light", "holy", "warm"]:
		if not tgt.has_status("suppressed"):
			_log("%s 的低语被打断了。" % _n(tgt))
		tgt.add_status("suppressed", 2)
	if ai == "thrall" and tgt.has_status("stun") and tgt.has_status("frenzy"):
		tgt.statuses.erase("frenzy")
		_log("%s 的过载被打断了！" % _n(tgt))
	if ai == "boss" and tgt.phase == 1 and tgt.alive() and tgt.hp * 2 <= tgt.hp_cap and not boss_choice_done:
		if GS.has_item("tongue"):
			boss_choice_pending = true
		else:
			enter_phase2(tgt)


func enter_phase2(boss: Combatant) -> void:
	boss_choice_done = true
	boss.phase = 2
	boss.extra_tags.append("resonant")
	boss.ai_counter = 0
	if GS.has_item("manuscript"):
		boss.mods.atk += 2
		boss.mods.def -= 2
		_log(Col.c("仪式逆转手稿上的逆祷文在你脑中响起——看守者的共鸣被削弱了！", Col.WEAK))
	else:
		boss.mods.atk += 4
	_log(Col.c("【古钟共鸣狂暴】灰烬核心骤亮，裂纹古钟发出撕裂般的沉闷钟鸣！它的躯壳泛起灰白灵光——刀剑将难以触及它的本体。", Col.DMG))
	# 异化路线：四重协同
	if GS.awakened() and not GS.captured.is_empty():
		_log(Col.c("钟鸣里，有别的声音回应了你——", Col.DARK))
		for ab in ["violet", "selena", "margaret", "aurora"]:
			if GS.captured.has(ab):
				coop(ab, boss, true)


func try_status(tgt: Combatant, s: String, turns: int) -> bool:
	if not tgt.alive():
		return false
	if tgt.is_player:
		if s in ["silence", "fear", "curse_hit"]:
			if tgt.has_trait("quiet"):
				_log("%s 的【静谧耳塞】隔绝了低语。" % _n(tgt))
				return false
			if tgt.has_trait("calm_mind") and randf() < 0.7:
				_log("%s 默念经文，【静心守识】守住了心神。" % _n(tgt))
				return false
			if tgt.has_trait("requiem") and randf() < 0.3:
				_log("%s 身上的银铃轻响，驱散了侵蚀。" % _n(tgt))
				return false
		if s == "bind" and tgt.has_trait("supple"):
			_log("%s 的【柔韧贴身】皮甲滑脱了缠绕。" % _n(tgt))
			return false
		if s == "blind" and (tgt.has_trait("blue_light") or tgt.has_trait("oracle_eye")):
			_log("%s 在黑暗里依然看得见。" % _n(tgt))
			return false
		if s == "stun" and tgt.has_status("guard") and tgt.has_trait("shield_deflect"):
			return false
		if tgt.has_trait("sanctum") and randf() < 0.35:
			_log("%s 胸前的护符一亮——【圣印庇佑】。" % _n(tgt))
			return false
	elif s == "stun" and tgt.monster.is_boss and randf() < 0.6:
		_log("%s 晃了晃，没有倒下。" % _n(tgt))
		return false
	tgt.add_status(s, turns)
	_log("%s 陷入%s。" % [_n(tgt), Col.c("【" + DB.STATUS_CN.get(s, s) + "】", Col.WEAK)])
	return true


# ---------------------------------------------------------------- 心理刻度
func _say(c: Combatant, key: String) -> void:
	var l := c.member.line(key)
	if l != "":
		_log(Col.c("%s：“%s”" % [c.name, l], Col.TALK))


func _trust(c: Combatant, d: int, key: String) -> void:
	if d > 0:
		var g := int(trust_gains.get(c.id, 0))
		if g >= 2:
			return
		trust_gains[c.id] = g + 1
	GS.change_trust(c, d)
	_say(c, key)
	_log(Col.c("（%s的信赖%s）" % [c.name, "上升" if d > 0 else "下降"], Col.RESIST))


func _strain(c: Combatant, d: int, key: String) -> void:
	var cd_key := "strain_" + key
	if int(c.battle_flags.get(cd_key, -99)) >= round_num - 1:
		return
	c.battle_flags[cd_key] = round_num
	GS.change_strain(c, d)
	_say(c, key)
	_log(Col.c("（%s的心绪%s）" % [c.name, "更加动摇" if d > 0 else "平复了些"], Col.RESIST))


func _psych_attack(c: Combatant, tgt: Combatant, dtype: String, dmg: int) -> void:
	if not c.is_player or c.is_hero() or tgt.is_player:
		return
	var phys: bool = dtype in DB.PHYSICAL
	var spirit := tgt.is_spiritual()
	match c.id:
		"gareth":
			if phys and spirit and last_mult < 0.6:
				_strain(c, 1, "dislike")
			elif phys and dmg > 0 and not spirit and (last_killed or tgt.has_tag("shell") or tgt.monster.is_elite or tgt.monster.is_boss) and randf() < 0.6:
				_trust(c, 1, "like")
		"vera":
			if dtype == "pierce" and spirit and last_mult < 0.6:
				_strain(c, 1, "dislike")
			elif last_killed and dtype == "pierce" and (tgt.row == 1 or tgt.monster.ai in ["drifter", "shroom"]):
				_trust(c, 1, "like")
		"aileen":
			if spirit and dmg > 0 and dtype in ["warm", "holy", "light"]:
				_trust(c, 1, "like")


func _front_line_psych(att: Combatant, tgt: Combatant) -> void:
	if att.is_player or tgt.row != 0 or not tgt.alive():
		return
	if tgt.id == "vera" and not tgt.battle_flags.get("front_hit", false):
		tgt.battle_flags["front_hit"] = true
		_strain(tgt, 1, "front")
	elif tgt.id == "aileen" and att.has_tag("flesh") and not tgt.battle_flags.get("front_hit", false):
		tgt.battle_flags["front_hit"] = true
		_strain(tgt, 1, "front")


# ---------------------------------------------------------------- 回合
func try_flee() -> bool:
	var ch := flee_chance()
	if randi() % 100 < ch:
		outcome = "fled"
		_log(Col.c("你们且战且退，拐进一条岔道，甩开了追兵。（撤退成功 %d%%）" % ch, Col.SYS))
		return true
	_log(Col.c("撤退失败！（成功率 %d%%）敌人堵住了退路——" % ch, Col.DMG))
	return false


func flee_chance() -> int:
	if not flee_allowed:
		return 0
	var pa := 0.0
	var ea := 0.0
	var ap := alive_party()
	var ae := alive_enemies()
	for c in ap:
		pa += c.agi()
	for e in ae:
		ea += e.agi()
	pa /= maxf(1.0, ap.size())
	ea /= maxf(1.0, ae.size())
	var ch := 55 + int((pa - ea) * 4)
	if GS.any_trait("wayfinder"):
		ch += 30
	for c in ap:
		if c.has_status("bind"):
			ch -= 20
		if c.has_trait("supple"):
			ch += 5
	if is_elite:
		ch -= 20
	return clampi(ch, 5, 95)


## cmds: Combatant -> {type, target, skill, item}
func resolve_round(cmds: Dictionary, players_skip: bool = false) -> void:
	var order: Array = []
	for c in alive_party():
		c.acted = false
		order.append(c)
	for e in alive_enemies():
		e.acted = false
		order.append(e)
	var init := {}
	for c in order:
		init[c] = c.agi() + randi_range(0, 5) + (100 if c.has_trait("pendulum") else 0)
	order.sort_custom(func(a, b): return init[a] > init[b])
	for c in order:
		if outcome != "" or boss_choice_pending:
			break
		if not c.alive():
			continue
		if c.has_status("stun") or c.has_status("swallowed"):
			_log("%s 无法行动。" % _n(c))
			c.acted = true
			continue
		if c.has_status("fear") and randf() < 0.4:
			_log("%s 被恐惧攫住，手脚僵硬……" % _n(c))
			c.acted = true
			continue
		if c.is_player:
			if not players_skip:
				_do_player(c, cmds.get(c, {}))
		else:
			_do_enemy(c)
		c.acted = true
		_check_end()
	if outcome == "" and not boss_choice_pending:
		_summons_act()
		_end_of_round(cmds, players_skip)
	round_num += 1


func _check_end() -> void:
	if alive_enemies().is_empty():
		outcome = "win"
	elif alive_party().is_empty():
		outcome = "lose"


func _summons_act() -> void:
	for s in summons.duplicate():
		if outcome != "":
			return
		var name: String = s.name
		if randf() < float(s.risk):
			var victim: Combatant = alive_party().pick_random()
			if victim == null:
				return
			var d := int(s.power / 2) + randi_range(0, 4)
			victim.hp = maxi(0, victim.hp - d)
			_log(Col.c("【失控】%s 突然掉转方向，咬向了 %s！造成 %d 点伤害。" % [name, victim.name, d], Col.DARK))
			if not victim.alive():
				_log(Col.c("%s 倒下了！" % victim.name, Col.DMG))
		else:
			var t: Combatant = alive_enemies().pick_random() if not alive_enemies().is_empty() else null
			if t == null:
				return
			var fake := GS.hero()
			strike(fake, t, s.dtype, {"fixed": int(s.power), "sure": true, "label": name})
		s.rounds = int(s.rounds) - 1
		if int(s.rounds) <= 0:
			summons.erase(s)
			_log(Col.c("%s 的针脚崩开，散成了一堆素材。" % name, Col.RESIST))
		_check_end()


func _end_of_round(cmds: Dictionary, players_skip: bool) -> void:
	for c in party + enemies:
		if not c.alive():
			continue
		if c.has_status("bleed"):
			c.hp = maxi(0, c.hp - 6)
			_log("%s 流血不止，失去 %s 点生命。" % [_n(c), Col.c("6", Col.DMG)])
		if c.has_status("poison"):
			c.hp = maxi(0, c.hp - 4)
			_log("%s 被毒素侵蚀，失去 %s 点生命。" % [_n(c), Col.c("4", Col.DMG)])
		if c.has_trait("burn_heart") and c.hp > 2:
			c.hp -= 2
			_log("%s 指间的灰烬戒一阵刺痛（反噬 %s）。" % [_n(c), Col.c("2", Col.DMG)])
		if c.has_trait("lung") and c.alive():
			var h: int = c.heal(4)
			if h > 0:
				_log(Col.c("%s 胸腔里的暗河之肺缓缓起伏（+%d）。" % [c.name, h], Col.DARK))
		if not c.alive():
			_log(Col.c("%s 倒下了。" % c.name, Col.DMG))
		for k in c.statuses.keys():
			if k == "frenzy":
				continue
			c.statuses[k] = int(c.statuses[k]) - 1
			if int(c.statuses[k]) <= 0:
				c.statuses.erase(k)
	if not players_skip:
		for c in alive_party():
			if c.is_hero():
				continue
			var cmd: Dictionary = cmds.get(c, {})
			if cmd.is_empty() or cmd.get("type", "") == "defend":
				c.idle_turns += 1
			else:
				c.idle_turns = 0
			if c.idle_turns >= 3:
				c.idle_turns = 0
				if c.id == "aileen":
					_strain(c, 1, "idle")
				else:
					_trust(c, -1, "idle")
	_check_end()


# ---------------------------------------------------------------- 我方行动
func _retarget(c: Combatant, t, ranged: bool) -> Combatant:
	var valid := valid_targets(c, ranged)
	if t != null and t in valid:
		return t
	if valid.is_empty():
		return null
	return valid.pick_random()


func _do_player(c: Combatant, cmd: Dictionary) -> void:
	match cmd.get("type", ""):
		"attack":
			var t := _retarget(c, cmd.get("target"), c.is_ranged())
			if t == null:
				return
			# 浸染武器：偶发狂乱
			if c.weapon_has("maddened") and randf() < 0.1:
				_log(Col.c("%s 的武器在手里扭动了一下——【狂乱】，刀锋偏向了别处！" % c.name, Col.DARK))
				t = alive_enemies().pick_random()
				c.hp = maxi(1, c.hp - 4)
			var dt := c.attack_type()
			var dmg := strike(c, t, dt, {"weapon": true})
			if dmg > 0 and c.weapon_has("serrated") and t.alive() and t.has_tag("flesh"):
				t.add_status("bleed", 3)
				_log("%s 的伤口被锯齿撕开——%s" % [_n(t), Col.c("【流血】", Col.WEAK)])
			_psych_attack(c, t, dt, dmg)
		"defend":
			c.add_status("guard", 1)
			if c.row == 0:
				c.add_status("taunt", 1)
			_log("%s 压低重心，摆出防御架势。" % _n(c))
		"skill":
			_use_skill(c, cmd.get("skill", ""), cmd.get("target"))
		"item":
			_use_item(c, cmd.get("item", ""), cmd.get("target"))


func _use_skill(c: Combatant, sid: String, target) -> void:
	var sk: Dictionary = DB.skills.get(sid, {})
	if sk.is_empty():
		return
	if sid.begins_with("co_"):
		var ab := sid.substr(3)
		if coop_used.has(ab):
			_log("这一场，她已经回应过你了。")
			return
		coop(ab, target, false)
		return
	if sk.get("spell", false) and c.has_status("silence"):
		_log("%s 张开嘴，却发不出任何声音——【沉默】打断了咒文。" % _n(c))
		return
	if c.sp < int(sk.cost):
		_log("%s 已经没有余力施展%s。" % [_n(c), sk.name])
		return
	c.sp -= int(sk.cost)
	var lbl: String = sk.name
	match sid:
		"finisher":
			var t := _retarget(c, target, c.is_ranged())
			if t == null:
				return
			var m := 2.2 if t.hp * 2 < t.hp_cap else 1.3
			var dt := c.attack_type()
			var dmg := strike(c, t, dt, {"weapon": true, "mult": m, "label": lbl, "crit": 10})
			_psych_attack(c, t, dt, dmg)
		"dissect":
			var t := _retarget(c, target, false)
			if t == null:
				return
			var m2 := 1.8 if t.has_tag("flesh") else 1.1
			var dmg := strike(c, t, c.attack_type(), {"weapon": true, "mult": m2, "label": lbl, "hit": 10})
			if dmg > 0 and t.alive():
				t.mods.def -= 4
				if t.has_tag("flesh"):
					t.add_status("bleed", 3)
				_log("%s 被精准地切开了缝隙（护甲-4%s）。" % [_n(t), "，流血" if t.has_tag("flesh") else ""])
		"taunt":
			c.add_status("guard", 1)
			c.add_status("taunt", 2)
			_log("%s 用剑脊重重敲击盾面，%s" % [_n(c), Col.c("吸引了所有敌人的注意！", Col.WEAK)])
		"cleave":
			var t := _retarget(c, target, false)
			if t == null:
				return
			var dmg := strike(c, t, "blunt", {"weapon": true, "mult": 1.5, "label": lbl})
			if dmg > 0 and t.alive():
				t.mods.def -= 3
				_log("%s 的护甲被砸出裂口（护甲-3）。" % _n(t))
			_psych_attack(c, t, "blunt", dmg)
		"aimed":
			var t := _retarget(c, target, true)
			if t == null:
				return
			var dt := c.attack_type()
			var dmg := strike(c, t, dt, {"weapon": true, "mult": 1.6, "crit": 25, "hit": 15, "label": lbl})
			_psych_attack(c, t, dt, dmg)
		"warm_flame":
			var t := _retarget(c, target, true)
			if t == null:
				return
			var dmg := strike(c, t, "warm", {"spell": true, "bonus": 14, "label": lbl, "ember": c.has_trait("ember")})
			_psych_attack(c, t, "warm", dmg)
		"holy_word":
			_log("%s 高声诵念圣言，石壁间响起低沉的和声——" % _n(c))
			for e in alive_enemies():
				var dmg := strike(c, e, "holy", {"spell": true, "bonus": 8, "label": lbl, "mult": 0.9})
				_psych_attack(c, e, "holy", dmg)
		"mend":
			var t: Combatant = target if (target != null and target.alive()) else c
			var h := t.heal(24 + c.atk())
			_log("%s 的指尖亮起微光，%s 恢复了 %s 点生命。" % [_n(c), _n(t), Col.c(str(h), Col.HEAL)])
		"recite":
			var t := _retarget(c, target, true)
			if t == null:
				return
			var dmg := strike(c, t, "holy", {"spell": true, "bonus": 16, "label": lbl})
			if dmg > 0 and t.alive() and t.is_spiritual():
				t.add_status("suppressed", 3)
			_psych_attack(c, t, "holy", dmg)
		"ring_bell":
			_log("%s 摇响安魂银铃，清音如水波荡开——" % _n(c))
			for e in alive_enemies():
				for k in ["inspire", "charging", "frenzy", "bulwark"]:
					if e.has_status(k):
						e.statuses.erase(k)
						_log("%s 的%s被铃声打断。" % [_n(e), DB.STATUS_CN[k]])
				if e.is_spiritual():
					var dmg := strike(c, e, "light", {"fixed": 16, "sure": true, "label": "清音破念"})
					_psych_attack(c, e, "light", dmg)
		"black_flame":
			var t := _retarget(c, target, true)
			if t == null:
				return
			strike(c, t, "dark", {"spell": true, "bonus": 28, "label": lbl})
			if not c.is_hero():
				GS.change_strain(c, 1)
				_say(c, "black")
				_log(Col.c("（%s的异化加深了）" % c.name, Col.DARK))
			else:
				GS.add_corruption(2)
				_log(Col.c("黑蜡顺着你的指缝往手腕上爬。（浸染+2）", Col.DARK))


## 异类协同：每位每场一次；auto = Boss 狂暴阶段的自动协同
func coop(ab: String, target, auto: bool) -> void:
	coop_used[ab] = true
	var a: AberrantData = DB.aberrants[ab]
	_log(Col.c("✦ %s · %s ——" % [a.name, a.coop_name], Col.DARK))
	match ab:
		"violet":
			_log(Col.c("盐纱从虚空里垂落，覆在每个人的肩上。冰凉，却很温柔。", Col.DARK))
			for c in alive_party():
				c.add_status("veil", 2)
		"selena":
			_log(Col.c("菌丝从石缝里涌出，缠住了每一条腿、每一节关节。", Col.DARK))
			for e in alive_enemies():
				e.add_status("bind", 3)
				e.mods.agi -= 2
				strike(GS.hero(), e, "dark", {"fixed": 14, "sure": true, "label": "菌丝缠绕"})
		"margaret":
			_log(Col.c("一声女高音从所有方向同时升起——那最后一个音，终于唱完了。", Col.DARK))
			for e in alive_enemies():
				strike(GS.hero(), e, "holy", {"fixed": 34, "sure": true, "label": "挽歌共鸣"})
				for k in ["inspire", "charging", "frenzy", "bulwark"]:
					e.statuses.erase(k)
		"aurora":
			var t: Combatant = target if (target is Combatant and target.alive()) else null
			if t == null and not alive_enemies().is_empty():
				t = alive_enemies()[0]
			if t != null:
				_log(Col.c("咔。所有的钟摆在同一刻停顿。奥萝拉指向 %s 胸口的一处缝隙。" % t.name, Col.DARK))
				t.mods.def -= 6
				if auto or not t.monster.is_boss:
					t.add_status("stun", 1)
					_log("%s 陷入%s。" % [_n(t), Col.c("【眩晕】", Col.WEAK)])
				else:
					try_status(t, "stun", 1)
	_check_end()


func _use_item(c: Combatant, iid: String, target) -> void:
	var it: ItemData = DB.items.get(iid)
	if it == null or not GS.remove_item(iid):
		_log("%s 在背包里摸了个空。" % _n(c))
		return
	if it.kind == "mashup":
		_use_mashup(c, it, target)
		return
	match iid:
		"herb", "bandage":
			var t: Combatant = target if (target != null and target is Combatant and target.alive()) else c
			var h := t.heal(it.power)
			if iid == "herb":
				t.statuses.erase("bleed")
			_log("%s 为 %s 使用了%s，恢复 %s 点生命。" % [_n(c), _n(t), it.name, Col.c(str(h), Col.HEAL)])
		"oil":
			var t := _retarget(c, target, true)
			if t == null:
				return
			strike(c, t, "fire", {"fixed": it.power, "sure": true, "label": "投掷" + it.name, "ember": true})
		"holy_water":
			if target is Combatant and target.is_player:
				for s in DB.NEGATIVE_STATUS:
					target.statuses.erase(s)
				_log("%s 将圣水洒在 %s 额头，负面状态被洗去了。" % [_n(c), _n(target)])
			else:
				var t := _retarget(c, target, true)
				if t == null:
					return
				strike(c, t, "holy", {"fixed": it.power, "sure": true, "label": "投掷" + it.name})
		"candle":
			var t := _retarget(c, target, true)
			if t == null:
				return
			_log("%s 点燃橙色蜡烛举向前方，暖橙的光一下子铺满了石壁。" % _n(c))
			var dmg := strike(c, t, "light", {"fixed": it.power, "sure": true, "label": "橙色烛光", "candle": true})
			for e in alive_enemies():
				if e.is_spiritual():
					e.add_status("suppressed", 3)
			_psych_attack(c, t, "light", dmg)
			_aileen_likes(c, t)
		"holy_book":
			var t := _retarget(c, target, true)
			if t == null:
				return
			_log("%s 翻开残破圣书高声诵读，空气里响起低沉的和声——" % _n(c))
			var dmg := strike(c, t, "holy", {"fixed": it.power, "sure": true, "label": "残破圣书"})
			if dmg > 0 and t.alive() and t.is_spiritual():
				try_status(t, "stun", 1)
			for p in alive_party():
				p.statuses.erase("fear")
				p.statuses.erase("silence")
			_psych_attack(c, t, "holy", dmg)
			_aileen_likes(c, t)


func _aileen_likes(c: Combatant, t: Combatant) -> void:
	if GS.in_party("aileen") and c.id != "aileen" and t.is_spiritual():
		var a: Combatant = GS.get_member("aileen")
		if a.alive() and not a.corrupted:
			_trust(a, 1, "like")


## 拼合造物：高威力 + 不稳定
func _use_mashup(c: Combatant, it: ItemData, target) -> void:
	if it.corrupt > 0:
		GS.add_corruption(it.corrupt)
	match it.effect_id:
		"grenade":
			if randf() < it.risk:
				var d := int(it.power / 2)
				c.hp = maxi(0, c.hp - d)
				_log(Col.c("%s 在 %s 手里提前炸开了！反噬 %d 点伤害。" % [it.name, c.name, d], Col.DARK))
				if not c.alive():
					_log(Col.c("%s 倒下了！" % c.name, Col.DMG))
				return
			var t := _retarget(c, target, true)
			if t == null:
				return
			var dt := it.dmg_type
			if it.id == "unstable":
				dt = ["slash", "pierce", "blunt", "fire", "light", "dark"].pick_random()
			strike(c, t, dt, {"fixed": it.power, "sure": true, "label": "投掷" + it.name, "ember": it.id == "ash_bomb"})
		"wedge":
			var t := _retarget(c, target, true)
			if t == null:
				return
			t.mods.def -= 6
			_log("%s 把%s钉进了 %s 的关节缝里。（护甲-6）" % [_n(c), it.name, _n(t)])
		"spore_all":
			_log("%s 掷出%s——甜腻的孢子云炸开了。" % [_n(c), it.name])
			for e in alive_enemies():
				strike(c, e, "fire", {"fixed": it.power, "sure": true, "label": "孢子"})
				if e.alive() and not e.is_spiritual():
					e.add_status("poison", 3)
			if randf() < it.risk:
				var v: Combatant = alive_party().pick_random()
				try_status(v, "poison", 2)
		"lure":
			var t := _retarget(c, target, true)
			if t == null:
				return
			t.add_status("lured", 3)
			_log(Col.c("你把%s抹在 %s 身上。腥甜的气味炸开——其他怪物的头齐齐转了过来。【诱饵】" % [it.name, t.name], Col.WEAK))
		"summon":
			summons.append({"name": it.name, "power": it.power, "dtype": it.dmg_type, "rounds": it.rounds, "risk": it.risk})
			_log(Col.c("%s 撕开缝线——%s 抖了抖身子，站了起来。（%d回合）" % [c.name, it.name, it.rounds], Col.DARK))
		"party_agi":
			for p in alive_party():
				p.add_status("haste", 99)
			_log(Col.c("%s 拨动%s，全队的心跳与节拍对齐了。【节拍加速】" % [c.name, it.name], Col.WEAK))
		"spirit_all":
			_log("%s 敲响%s——" % [_n(c), it.name])
			for e in alive_enemies():
				if e.is_spiritual():
					strike(c, e, it.dmg_type, {"fixed": it.power, "sure": true, "label": it.name})
		"cleanse_all":
			for p in alive_party():
				for s in DB.NEGATIVE_STATUS:
					p.statuses.erase(s)
			_log("%s 弹响%s，全队的负面状态被洗去了。" % [_n(c), it.name])
			for e in alive_enemies():
				if e.is_spiritual():
					strike(c, e, "holy", {"fixed": it.power, "sure": true, "label": it.name})
		"party_heal":
			for p in alive_party():
				var h: int = p.heal(it.power)
				_log("%s 恢复了 %s 点生命。" % [_n(p), Col.c(str(h), Col.HEAL)])
			_log(Col.c("血蜡灯的红光很温暖。暖得有点不对劲。（浸染+%d）" % it.corrupt, Col.DARK))
	if it.corrupt > 0 and it.effect_id != "party_heal":
		_log(Col.c("（浸染+%d）" % it.corrupt, Col.DARK))


# ---------------------------------------------------------------- 敌方 AI
func _melee_target() -> Combatant:
	var ap := alive_party()
	var taunters := ap.filter(func(c): return c.has_status("taunt"))
	if not taunters.is_empty() and randf() < 0.75:
		return taunters[0]
	var total := 0
	var weights := [6, 3, 1]
	for c in ap:
		total += weights[mini(c.row, 2)]
	var r := randi() % maxi(1, total)
	for c in ap:
		r -= weights[mini(c.row, 2)]
		if r < 0:
			return c
	return ap[0]


func _any_target() -> Combatant:
	return alive_party().pick_random()


func _weakest() -> Combatant:
	var best: Combatant = null
	for c in alive_party():
		if best == null or c.hp < best.hp:
			best = c
	return best


func _caster_target() -> Combatant:
	var ap := alive_party()
	for c in ap:
		if c.id == "aileen":
			return c
	var casters := ap.filter(func(c): return c.sp > 0)
	return casters.pick_random() if not casters.is_empty() else ap.pick_random()


## 怪物内斗：派系仇恨 + 诱饵
func _try_infight(e: Combatant) -> bool:
	if e.monster.is_boss:
		return false
	var others := alive_enemies().filter(func(x): return x != e)
	if others.is_empty():
		return false
	var lured := others.filter(func(x): return x.has_status("lured"))
	var rivals := others.filter(func(x): return x.monster.faction != "" and e.monster.faction != "" and x.monster.faction != e.monster.faction)
	var target: Combatant = null
	if not lured.is_empty():
		var lt: Combatant = lured.pick_random()
		var ch := 0.6 if lt in rivals else 0.35
		if randf() < ch:
			target = lt
	if target == null and not rivals.is_empty() and randf() < 0.12:
		target = rivals.pick_random()
	if target == null:
		return false
	_log(Col.c("【怪物内斗】%s 被宿怨驱使，转身扑向了 %s！" % [e.name, target.name], Col.WEAK))
	var raw := maxi(1, e.atk() + randi_range(0, 4) - int(target.defense() / 2))
	target.hp = maxi(0, target.hp - raw)
	_log("%s 撕咬 %s，造成 %s 点伤害。" % [_n(e), _n(target), Col.c(str(raw), Col.DMG)])
	if not target.alive():
		target.statuses.clear()
		_log(Col.c("%s 被同类撕碎了。" % target.name, Col.WEAK))
	return true


func _do_enemy(e: Combatant) -> void:
	e.ai_counter += 1
	if _try_infight(e):
		return
	var m := e.monster
	match m.ai:
		"drifter":
			var t := _melee_target()
			if strike(e, t, m.attack_type) > 0 and t.alive() and randf() < 0.25:
				_log("盐霜刮进了伤口——")
				try_status(t, "bleed", 2)
		"sentinel":
			if e.ai_counter % 3 == 1:
				e.add_status("bulwark", 2)
				_log(Col.c("%s 把自己钉进地面，盐柱一层层长上它的身体——【盐柱壁垒】" % e.name, Col.WEAK))
			else:
				strike(e, _melee_target(), m.attack_type, {"mult": 1.2 if e.ai_counter % 3 == 0 else 1.0})
		"mire":
			var t := _melee_target()
			if strike(e, t, m.attack_type) > 0 and t.alive() and randf() < 0.35:
				_log("黑水渗进了伤口——")
				try_status(t, "bleed", 3)
		"wail":
			if not e.has_status("suppressed") and randf() < 0.55:
				_log("%s 发出一声被困了三百年的哀嚎——" % _n(e))
				if randf() < 0.5:
					try_status(_any_target(), "fear", 2)
				else:
					try_status(_caster_target(), "silence", 2)
			else:
				strike(e, _any_target(), m.attack_type)
		"nun":
			if not e.has_status("suppressed") and randf() < 0.5:
				if randf() < 0.55:
					var t := _caster_target()
					_log("%s 将灰白蜡烛举到唇边，轻轻一吹——" % _n(e))
					try_status(t, "silence", 2)
				else:
					_log("%s 无声地张开嘴，你看见她喉咙里是另一张脸。" % _n(e))
					try_status(_any_target(), "fear", 2)
			else:
				strike(e, _any_target(), m.attack_type)
		"bard":
			var mates := alive_enemies().filter(func(x): return not x.has_status("inspire"))
			if not e.has_status("suppressed") and not mates.is_empty() and randf() < 0.45:
				_log("%s 拨动断弦，奏出一段狂乱的进行曲——敌方全体" % _n(e) + Col.c("【鼓舞】", Col.WEAK) + "！")
				for x in alive_enemies():
					x.add_status("inspire", 3)
			elif not e.has_status("suppressed") and randf() < 0.5:
				_log("%s 的弦音像指甲刮过石碑——" % _n(e))
				for c in alive_party():
					if randf() < 0.5:
						try_status(c, "curse_hit", 2)
			else:
				strike(e, _any_target(), m.attack_type)
		"thrall":
			if e.has_status("frenzy"):
				e.statuses.erase("frenzy")
				var t := _melee_target()
				_log(Col.c("%s 的发条在过载中尖叫——" % e.name, Col.DMG))
				strike(e, t, m.attack_type, {"mult": 2.0, "label": "过载连捶"})
			elif e.ai_counter % 3 == 0:
				e.add_status("frenzy", 99)
				_log(Col.c("%s 的发条拧到了极限，瓷脸上裂开一道缝——【过载】！下一击将倍增！（防御或眩晕可应对）" % e.name, Col.WEAK))
			else:
				strike(e, _melee_target(), m.attack_type)
		"shroom":
			strike(e, _any_target() if randf() < 0.4 else _melee_target(), m.attack_type, {"hit": 10})
		"golem":
			var beat := e.ai_counter % 3
			if beat == 2:
				e.add_status("charging", 2)
				_log(Col.c("%s 胸口的裂纹小钟开始摆动——咚……咚……【蓄力】" % e.name, Col.WEAK))
			elif beat == 0 and e.has_status("charging"):
				e.statuses.erase("charging")
				strike(e, _melee_target(), "blunt", {"mult": 2.2, "label": "敲响钟鸣重击"})
			else:
				strike(e, _melee_target(), m.attack_type)
		"husk", "mimic":
			var t := _melee_target()
			if strike(e, t, m.attack_type) > 0 and t.alive() and randf() < 0.35:
				_log("%s 被%s！" % [_n(t), "粗线缝在了尸傀身上" if m.ai == "husk" else "整个吞进了箱口"])
				try_status(t, "swallowed", 1)
				if m.ai == "husk":
					t.add_status("bleed", 2)
		"penitent":
			var t := _melee_target()
			if randf() < 0.4:
				_log("%s 抓住 %s 的脚踝，往积水里拖——" % [_n(e), _n(t)])
				try_status(t, "bind", 3)
			else:
				strike(e, t, m.attack_type)
		"whisper":
			if not e.has_status("suppressed") and randf() < 0.45:
				_log(Col.c("%s 的低语里有一个词。你的手开始照着它做——" % e.name, Col.DARK))
				var t := _any_target()
				if randf() < 0.5:
					try_status(t, "fear", 2)
				else:
					try_status(t, "curse_hit", 2)
				if GS.awakened():
					GS.add_corruption(1)
			else:
				strike(e, _any_target(), m.attack_type)
		"warden":
			var low := alive_party().filter(func(c): return c.hp * 5 < c.max_hp() * 2)
			if not low.is_empty() and randf() < 0.7:
				var t: Combatant = low.pick_random()
				_log(Col.c("%s 用斧刃指向 %s：“你。下一个。”——【点名处决】" % [e.name, t.name], Col.DMG))
				strike(e, t, m.attack_type, {"mult": 1.8, "label": "行刑劈砍", "hit": 10})
			else:
				strike(e, _melee_target(), m.attack_type)
		"boss":
			_boss_act(e)
		_:
			strike(e, _melee_target(), m.attack_type)


func _boss_act(e: Combatant) -> void:
	if e.phase == 1:
		if e.ai_counter % 3 == 0:
			_log(Col.c("%s 抡圆断剑横扫——气浪掀起地上的盐尘！" % e.name, Col.DMG))
			for c in alive_party():
				if c.row <= 1:
					strike(e, c, "slash", {"mult": 1.0, "label": "断剑横扫"})
		elif e.ai_counter % 3 == 2:
			_log(Col.c("胸口的灰烬核心微光一闪——震荡扩散开来。", Col.WEAK))
			for c in alive_party():
				strike(e, c, "blunt", {"mult": 0.5, "label": "核心震荡", "sure": true})
		else:
			strike(e, _melee_target(), "slash", {"mult": 1.36, "label": "断剑重击"})
	else:
		if e.ai_counter % 3 == 0:
			_log(Col.c("裂纹古钟发出一声丧钟长鸣——整个礼拜堂都在震！", Col.DMG))
			for c in alive_party():
				var d := 18 if not c.has_trait("quiet") else 7
				if c.has_status("veil"):
					d = int(d * 0.4)
				c.hp = maxi(0, c.hp - d)
				_log("%s 承受 %s 点震荡。" % [_n(c), Col.c(str(d), Col.DMG)])
				if not c.alive():
					_log(Col.c("%s 倒下了！" % c.name, Col.DMG))
				elif randf() < 0.4:
					try_status(c, "fear", 1)
		else:
			strike(e, _melee_target(), "slash", {"mult": 1.38, "label": "共鸣狂暴重击"})
		# 狂暴阶段：古钟余震追加一击（被眩晕/束缚时不触发）
		if e.alive() and not e.has_status("bind") and not alive_party().is_empty():
			strike(e, _any_target(), "blunt", {"mult": 0.7, "label": "钟鸣余震"})


# ---------------------------------------------------------------- 战利品
func roll_loot() -> Dictionary:
	var items: Array = []
	var gold := 0
	var xp := 0
	var dissect := GS.any_trait("dissect")
	for e in enemies:
		var m: MonsterData = e.monster
		xp += m.xp
		gold += randi_range(m.gold_min, m.gold_max)
		for entry in m.common_drops:
			var parts := str(entry).split(":")
			if randf() < float(parts[1]):
				items.append(parts[0])
		if dissect and not m.is_boss:
			var mats: Array = []
			for entry in m.common_drops:
				var id2: String = str(entry).split(":")[0]
				var it: ItemData = DB.items.get(id2)
				if it != null and it.kind == "material":
					mats.append(id2)
			if not mats.is_empty():
				items.append(mats.pick_random())
		if m.is_boss:
			items.append(["shield_bell", "staff_amber", "ring_ash"].pick_random())
		else:
			for entry in m.rare_drops:
				var parts := str(entry).split(":")
				if randf() < float(parts[1]):
					items.append(parts[0])
	return {"items": items, "gold": gold, "xp": xp}
