class_name Story
extends RefCounted
## 剧情事件运行器：按 (事件id, 选项id) 解释 StoryEventData 的条件与结果

var main   # Main 控制器（ui/main.gd）


func _init(m) -> void:
	main = m


func f(key: String) -> bool:
	return bool(GS.flags.get(key, false))


func setf(key: String, v = true) -> void:
	GS.flags[key] = v


# ---------------------------------------------------------------- 入格检测
## 当前格的可触发事件 id（无则返回 ""）
func cell_event(p: Vector2i) -> String:
	var ch: String = main.dungeon.char_at(p)
	if DungeonMap.LORE_EVENTS.has(p):
		var ev: String = DungeonMap.LORE_EVENTS[p]
		return "" if f("read_%d_%d" % [p.x, p.y]) else ev
	match ch:
		"G": return "" if f("gareth_done") else "gareth"
		"V": return "" if f("vera_done") else "vera"
		"A": return "" if f("aileen_done") else "aileen"
		"C": return "" if f("chest_done") else "chest"
		"M": return "" if f("mimic_done") else "mimic"
		"E": return "" if f("warden_done") else "warden"
		"K": return "" if f("vault_done") else "vault"
		"H": return "" if f("confessional_done") else "confessional"
		"W": return "" if f("stele_done") else "stele"
		"B": return "black_altar" if (not f("altar_done") and GS.max_strain() >= 5) else ""
		"X": return "" if f("boss_dead") else "boss"
		"P", "F", "Q", "R":
			if not GS.awakened():
				return ""
			var ab: String = DungeonMap.ENTITY_AT[ch]
			return "" if (GS.captured.has(ab) or GS.lost.has(ab)) else "ent_" + ab
		"T":
			if GS.awakened() and GS.alienation_stage() >= 3 and not f("parted") and not GS.all_companions().is_empty():
				return "parting"
	return ""


## 进入格子时调用：返回 true 表示事件接管了流程
func on_enter(p: Vector2i) -> bool:
	_passive_discovery(p)
	var ch: String = main.dungeon.char_at(p)
	if ch == "B" and cell_event(p) == "":
		main.write(Col.c("回廊漆黑。墙面光滑得不正常，像是刚被什么东西擦拭过。", Col.RESIST))
	if ch == "W" and f("stele_done"):
		main.write(Col.c("石碑前只剩一道空空的剑痕。", Col.RESIST))
	var ev := cell_event(p)
	if ev != "":
		run(ev)
		return true
	return false


func _passive_discovery(p: Vector2i) -> void:
	# 忏悔室暗门：提灯 / 浸染之瞳 / 薇拉信赖>=2 / 暖光
	if p == Vector2i(7, 8) and not f("confessional_found"):
		var by := ""
		if GS.any_trait("blue_light"):
			by = "熄灯提灯的青火在东侧墙面上照出一道细缝——墙后是空的。"
		elif GS.any_trait("oracle_eye"):
			by = "浸染之瞳在你的视野边缘睁开：东侧墙面上的钟形浮雕，是一扇门的形状。"
		elif GS.in_party("vera") and GS.get_member("vera").trust >= 2:
			by = "薇拉用指节敲了敲东面的墙：“空的。后面有间屋子。”"
		elif GS.light_steps > 0:
			by = "暖橙的烛光下，东侧墙面的砖缝里透出一丝冷风。"
		if by != "":
			setf("confessional_found")
			main.write(Col.c("[?] " + by + " 你推开了钟壁暗门。", Col.WEAK))
		elif not f("confessional_hint"):
			setf("confessional_hint")
			main.write(Col.c("东面的墙壁上刻着一口巨钟的浮雕。钟壁冰凉，你却隐约听见墙后有回声……也许需要更亮的光，或者更锐利的眼睛。", Col.RESIST))
	# 宝箱怪识破
	if p == Vector2i(6, 1) and not f("mimic_done") and GS.in_party("vera") and not f("vera_mimic_warn"):
		setf("vera_mimic_warn")
		main.write(Col.c("薇拉按住你的肩膀，下巴朝东边一扬：“那只箱子在呼吸。”", Col.TALK))


## 移动后的突发事件
func random_event(p: Vector2i) -> bool:
	var z: String = main.dungeon.zone(p)
	var ch: String = main.dungeon.char_at(p)
	if ch != ".":
		return false
	if z == "mid" and not f("messenger_done") and GS.steps >= 10 and randf() < 0.12:
		run("messenger")
		return true
	if z == "mid" and not f("hallucination_done") and GS.in_party("gareth") and GS.total_strain() >= 3 and randf() < 0.25:
		run("hallucination")
		return true
	if z == "west" and not f("merchant_done") and f("hard_fight") and GS.gold >= 30:
		setf("hard_fight", false)
		run("merchant")
		return true
	return false


# ---------------------------------------------------------------- 运行
func run(id: String) -> void:
	if id.begins_with("ent_"):
		run_entity(id.substr(4))
		return
	var ev: StoryEventData = DB.events[id]
	main.mode = "event"
	main.write_title(ev.title)
	main.write(_text_for(id, ev))
	var opts: Array = []
	for ch in ev.choices:
		var cid: String = ch.id
		var reason := _blocked(id, cid)
		if reason == "hide":
			continue
		var label: String = ch.label
		if reason != "":
			label += "（%s）" % reason
		opts.append({"label": label, "disabled": reason != "", "cb": func(): _choose(id, cid)})
	main.show_menu("【%s】做出选择：" % ev.title, opts)
	main.refresh()


func _text_for(id: String, ev: StoryEventData) -> String:
	var t := ev.text
	match id:
		"mimic":
			if GS.has_item("mimic_note"):
				t += "\n" + Col.c("你想起信使的纸条：‘北边死胡同的箱子——会咬人。’", Col.WEAK)
			elif GS.in_party("vera"):
				t += "\n" + Col.c("薇拉压低声音：“别碰。它在呼吸。”", Col.TALK)
			elif GS.any_trait("blue_light"):
				t += "\n" + Col.c("青火提灯照过去，箱盖缝里有什么湿漉漉的东西反了一下光。", Col.WEAK)
		"stele":
			if GS.in_party("gareth"):
				var g: Combatant = GS.get_member("gareth")
				t += "\n" + Col.c("加雷斯停住了。他盯着那柄剑，很久没有说话。", Col.TALK)
				if g.trust < 3:
					t += "\n" + Col.c("（他看你的眼神里还有戒备。也许需要更多并肩作战的信赖。）", Col.RESIST)
				elif g.strain > 2:
					t += "\n" + Col.c("（他握剑的手在抖。他的心绪太乱了。）", Col.RESIST)
			if GS.any_trait("sanctum"):
				t += "\n" + Col.c("你胸前的护符贴着皮肤发烫——碑文的底部浮现出一行新的字：‘持圣印者，可代誓。’", Col.WEAK)
		"boss":
			if GS.has_item("tongue"):
				t += "\n" + Col.c("你怀中的钟舌在发烫，像是认出了什么。", Col.WEAK)
			if GS.has_item("manuscript"):
				t += "\n" + Col.c("手稿上的逆祷文在你脑中回响——你知道它的共鸣在哪里最薄弱。", Col.WEAK)
			if GS.awakened():
				t += "\n" + Col.c("它认得你。上一次你从这里拿走了它的眼睛。这一次，它的铁甲更厚，断剑更沉。（逆转强化：HP460 攻26 防14）", Col.DMG)
				if GS.captured_count() > 0:
					t += "\n" + Col.c("你身后的阴影里，有%d个不属于人类的呼吸。她们在等钟声变调的那一刻。" % GS.captured_count(), Col.DARK)
		"black_altar":
			var who := ""
			for c in GS.companions():
				if c.strain >= 5:
					who = c.name
			if who != "":
				t += "\n" + Col.c("%s 盯着那些字，嘴唇无声地跟着念。" % who, Col.DARK)
		"aileen":
			if GS.party.size() >= 3:
				t += "\n" + Col.c("（队伍已满三人。若她入队，需要有人回营地等候。）", Col.RESIST)
		"gareth", "vera":
			if GS.party.size() >= 3:
				t += "\n" + Col.c("（队伍已满三人。若其入队，需要有人回营地等候。）", Col.RESIST)
	return t


## 返回 "" = 可选；"hide" = 隐藏；其它 = 不可选原因
func _blocked(id: String, cid: String) -> String:
	match id + ":" + cid:
		"gareth:heal":
			return "" if (GS.has_item("bandage") or GS.has_item("herb")) else "需要草药或绷带"
		"vera:share":
			return "" if (GS.has_item("herb") or GS.has_item("oil")) else "需要草药或火油瓶"
		"aileen:candle":
			return "" if GS.has_item("candle") else "需要橙色蜡烛"
		"aileen:book":
			return "" if GS.has_item("holy_book") else "需要残破圣书"
		"chest:key":
			return "" if GS.has_item("key_brass") else "需要古旧黄铜钥匙"
		"mimic:strike":
			return "" if (GS.has_item("mimic_note") or GS.in_party("vera") or GS.any_trait("blue_light")) else "hide"
		"confessional:aileen":
			if not GS.in_party("aileen"):
				return "艾琳不在队中"
			var a: Combatant = GS.get_member("aileen")
			if a.strain >= 4 or a.corrupted:
				return "艾琳心绪不宁，无法主持仪式"
			return "" if GS.has_item("candle") else "需要橙色蜡烛"
		"stele:encourage":
			if not GS.in_party("gareth"):
				return "hide"
			var g: Combatant = GS.get_member("gareth")
			if g.trust >= 3 and g.strain <= 2:
				return ""
			if GS.any_trait("sanctum") and g.strain <= 4:
				return ""
			return "需要加雷斯信赖更深、心绪更稳"
		"black_altar:offer":
			return "" if (GS.has_item("candle") or GS.has_item("holy_book") or GS.owns_equipment("lantern")) else "没有可献上的光"
		"black_altar:burn":
			return "" if (GS.has_item("holy_water") or GS.has_item("candle") or GS.any_trait("sanctum")) else "需要圣水或橙色蜡烛"
		"messenger:help":
			return "" if (GS.has_item("herb") or GS.has_item("bandage")) else "没有药品"
		"merchant:hammer", "merchant:book":
			if f("merchant_" + cid):
				return "已售出"
			return "" if GS.gold >= 30 else "金币不足"
		"merchant:trade":
			return "" if not GS.bag.is_empty() else "没有闲置装备"
		"merchant:sell":
			return "" if _material_value() > 0 else "没有杂物"
		"hallucination:light":
			return "" if (GS.has_item("candle") or GS.any_trait("requiem")) else "需要橙色蜡烛或安魂银铃"
		"boss_after:crown":
			if not GS.awakened():
				return "hide"
			if GS.captured_count() < 4:
				return "她们还没有全部来到你身边（%d/4）" % GS.captured_count()
			return "" if f("parted") else "人类同伴仍在你身边"
		"boss_after:ash":
			return "" if GS.has_item("brand") else "hide"
		"boss_after:ash_aileen":
			var a2: Combatant = GS.get_member("aileen")
			return "" if (a2 != null and a2.corrupted) else "hide"
		"boss_after:oath":
			return "" if (GS.has_item("pendant") and GS.in_party("gareth")) else "hide"
	return ""


func _material_value() -> int:
	var v := 0
	for k in GS.inventory.keys():
		var it: ItemData = DB.items.get(k)
		if it != null and it.kind == "material":
			v += it.value * GS.count(k)
	return v


func _use_one(ids: Array) -> String:
	for i in ids:
		if GS.remove_item(i):
			return i
	return ""


func _done(key: String) -> void:
	setf(key)
	main.resume_explore()


func _back_off() -> void:
	main.step_back()
	main.resume_explore()


# ---------------------------------------------------------------- 结果
func _choose(id: String, cid: String) -> void:
	main.write(Col.c("› " + _label_of(id, cid), Col.SYS))
	match id:
		"intro":
			main.resume_explore()
		"reversal":
			run("awaken")
		"awaken":
			GS.codex["_awakened"] = true
			main.write(Col.c("你听见了她们。四个方向，四种声音：盐的叹息、菌丝的呼吸、断弦的尾音、钟摆的咔哒。", Col.DARK))
			main.resume_explore()
		"parting":
			_parting()
		"gareth":
			_gareth(cid)
		"vera":
			_vera(cid)
		"aileen":
			_aileen(cid)
		"corpse":
			if cid == "search":
				main.write("他手里攥着的是一把齿口磨圆的铜钥匙，柄上铸着一口小钟。你在他的口袋里还找到了一些别的东西。")
				main.gain_item("key_brass")
				main.gain_item("scroll")
				main.gain_item("candle")
				main.gain_gold(10)
				setf("read_6_1")
				main.resume_explore()
			else:
				_back_off()
		"lore_w", "lore_m", "lore_e":
			var p: Vector2i = GS.pos
			setf("read_%d_%d" % [p.x, p.y])
			main.gain_item({"lore_w": "herb", "lore_m": "oil", "lore_e": "holy_water"}[id])
			main.resume_explore()
		"chest":
			_chest(cid)
		"mimic":
			_mimic(cid)
		"warden":
			if cid == "fight":
				var on_win := func():
					setf("warden_done")
					GS.rest_charges += 1
					main.write(Col.c("你从典狱长的腰间扯下了那串钥匙。火盆余烬+1。", Col.LOOT))
					run("collapse")
				main.start_battle(["warden", ["drifter", "thrall"].pick_random()], {}, on_win, Callable())
			else:
				_back_off()
		"collapse":
			if cid == "chest":
				main.write("你抱着铁皮箱滚到一边，石梁在你脚后砸碎。箱子里是一柄磨成锯齿的重斧。")
				main.gain_item("axe_saw")
			else:
				main.write("你把皮面手札死死按在胸口。石梁擦着你的后背砸下。翻开第一页——是净灵仪式的逆祷文。")
				main.gain_item("manuscript")
				var a: Combatant = _find_companion("aileen")
				if a != null:
					GS.change_trust(a, 3)
					main.write(Col.c("艾琳：“这是……原本的经文！有了它，那口钟就不会再狂暴下去了。”（艾琳的信赖大幅上升）", Col.TALK))
			main.resume_explore()
		"vault":
			main.gain_item("earplugs")
			main.gain_item("bell_silver")
			main.gain_item("candle", 2)
			main.gain_item("holy_book")
			main.gain_gold(20)
			_done("vault_done")
		"confessional":
			_confessional(cid)
		"stele":
			_stele(cid)
		"black_altar":
			_black_altar(cid)
		"messenger":
			_messenger(cid)
		"merchant":
			_merchant(cid)
		"hallucination":
			_hallucination(cid)
		"boss":
			if cid == "fight":
				main.start_battle(["boss"], {"no_flee": true}, func(): run("boss_after"), Callable())
			else:
				_back_off()
		"boss_after":
			_boss_after(cid)


func _label_of(id: String, cid: String) -> String:
	var ev: StoryEventData = DB.events[id]
	for ch in ev.choices:
		if ch.id == cid:
			return ch.label
	return cid


func _find_companion(mid: String) -> Combatant:
	for c in GS.all_companions():
		if c.id == mid:
			return c
	return null


func _gareth(cid: String) -> void:
	match cid:
		"heal":
			var used := _use_one(["herb", "bandage"])
			main.write("你用%s压住他肩上的伤口。他咬着皮带一声不吭，你们一起把石梁顶开了一道缝——他挣了出来。" % DB.items[used].name)
			main.write(Col.c("就在这时，门口的骸骨咔哒一声抬起了头。", Col.DMG))
			setf("gareth_done")
			var then_fight := func(): main.start_battle(["drifter"], {}, Callable(), Callable())
			main.recruit("gareth", 1, then_fight)
		"fight":
			var on_win := func():
				setf("gareth_done")
				main.write("游荡者碎成一地盐渣。你和铁栅栏后的男人一起，把石梁撬开了。")
				main.write(Col.c("加雷斯：“你替我挡了刀。这份情，我记着。”", Col.TALK))
				main.recruit("gareth", 2, Callable())
			main.start_battle(["drifter"], {}, on_win, Callable())
		_:
			_back_off()


func _vera(cid: String) -> void:
	match cid:
		"share":
			var used := _use_one(["herb", "oil"])
			main.write("你把%s递过去。她掂了掂，挑起一边眉毛。" % DB.items[used].name)
			main.write(Col.c("薇拉：“……你倒是真舍得。行，我跟你走。”", Col.TALK))
			setf("vera_done")
			main.recruit("vera", 2, Callable())
		"promise":
			main.write(Col.c("薇拉：“平分。我会记账的，每一枚铜子都会。”", Col.TALK))
			setf("vera_done")
			setf("vera_split")
			main.recruit("vera", 0, Callable())
		_:
			_back_off()
	if cid != "leave" and not GS.has_item("key_brass") and not f("gate_open"):
		main.write(Col.c("薇拉：“东边铁闸门的钥匙？北边死胡同里有个倒霉的巡夜人，他身上该有。”", Col.TALK))


func _aileen(cid: String) -> void:
	match cid:
		"candle":
			GS.remove_item("candle")
			main.write("你划亮火石，把新的橙色蜡烛凑到她将熄的烛芯上。暖光一下子涨满了偏殿。两道修女灵影发出细长的尖啸，像被烫到一样退进了墙里。")
			main.write(Col.c("艾琳：“……暖的。”她用手背擦掉眼泪，“我叫艾琳。我会把它们的真名，一个一个念出来。”", Col.TALK))
			setf("aileen_done")
			main.recruit("aileen", 2, Callable())
		"book":
			GS.remove_item("holy_book")
			main.write("她接过圣书，翻到你看不懂的一页，开始念。声音起初发抖，然后越来越稳。修女灵影停下了脚步，低下头，消散了。")
			setf("aileen_done")
			main.recruit("aileen", 1, Callable())
		"fight":
			var on_win := func():
				setf("aileen_done")
				main.write(Col.c("艾琳：“你……真的挡在我前面了。”她把残烛小心地收进袖子，“带上我吧。”", Col.TALK))
				main.recruit("aileen", 1, Callable())
			main.start_battle(["nun", "nun"], {}, on_win, Callable())
		_:
			_back_off()


func _chest(cid: String) -> void:
	match cid:
		"key":
			_chest_loot()
		"pry":
			var chance := 35 + GS.hero().agi() * 3 + (20 if GS.in_party("vera") else 0)
			if randi() % 100 < chance:
				main.write("锁舌咔哒一声弹开了。（成功率 %d%%）" % chance)
				_chest_loot()
			else:
				var h: Combatant = GS.hero()
				h.hp = maxi(1, h.hp - 6)
				main.write(Col.c("一根毒针从锁孔里弹出，扎进了你的指尖！失去6点生命。（成功率 %d%%）" % chance, Col.DMG))
				main.resume_explore()
		_:
			_back_off()


func _chest_loot() -> void:
	main.write("箱子里铺着干燥的稻草，鲸油味扑面而来。")
	main.gain_item("lantern")
	main.gain_item("bandage")
	main.gain_item("oil", 2)
	main.gain_gold(12)
	_done("chest_done")


func _mimic(cid: String) -> void:
	var win := func():
		setf("mimic_done")
		main.write("宝箱怪的牙齿间卡着不少前人的遗物。")
	match cid:
		"open":
			main.write(Col.c("你的手指刚碰到铁扣——箱盖猛然掀开，两排密密麻麻的牙齿咬了下来！", Col.DMG))
			main.start_battle(["mimic"], {"ambush": true}, win, Callable())
		"strike":
			main.write("你没给它装下去的机会。")
			main.start_battle(["mimic"], {}, win, Callable())
		_:
			_back_off()


func _confessional(cid: String) -> void:
	match cid:
		"aileen":
			GS.remove_item("candle")
			var a: Combatant = GS.get_member("aileen")
			main.write("艾琳跪在枯骨面前，点燃橙色蜡烛，用很轻的声音念出了一个名字——主教的真名。")
			main.write("暖光里，枯骨的十指一根一根松开了。钟舌落进艾琳的掌心，发出一声极轻、极干净的“叮”。")
			main.write(Col.c("艾琳：“他一直在等有人替他把钟舌送回去……他说，对不起。”", Col.TALK))
			GS.change_trust(a, 2)
			main.gain_item("tongue")
			_done("confessional_done")
		"force":
			main.write("你攥住枯骨的手指用力一掰——咔嚓。指骨断了。")
			main.write(Col.c("忏悔室里所有的蜡泪同时亮起了灰白的火。两道修女灵影从帘幕后浮了出来。", Col.DMG))
			var on_win := func():
				setf("confessional_done")
				main.write("修女灵消散后，你在枯骨的法衣里摸到一柄银匕，刀身嵌着圣盐。钟舌却已在打斗中碎成了铜粉。")
				main.gain_item("dagger_silver")
				for c in GS.companions():
					GS.change_strain(c, 1)
				main.write(Col.c("队友们看你的眼神有些异样。（全队创伤+1）", Col.RESIST))
			main.start_battle(["nun", "nun"], {"ambush": true}, on_win, Callable())
		_:
			_back_off()


func _stele(cid: String) -> void:
	match cid:
		"encourage":
			var g: Combatant = GS.get_member("gareth")
			main.write("你把手放在加雷斯肩上，什么也没说。")
			main.write("他涉水走到碑前，握住剑柄。积水里的盐粒一颗颗浮起来，像是被唤醒的星星。剑出水的声音很轻。")
			main.write(Col.c("加雷斯：“……兄长。我拿到了。我会守到最后一个人。”", Col.TALK))
			main.write("绶带上系着一枚吊坠，被盐蚀出细孔，背面刻着两个名字。")
			GS.change_trust(g, 2)
			main.gain_item("sword_oath")
			main.gain_item("pendant")
			_done("stele_done")
		"pull":
			main.write("你握住剑柄用力一拔。剑纹丝不动，冰冷得像在拒绝你。")
			main.resume_explore()
		_:
			_back_off()


func _black_altar(cid: String) -> void:
	match cid:
		"offer":
			var what := ""
			if GS.remove_item("candle"):
				what = "橙色蜡烛"
			elif GS.remove_item("holy_book"):
				what = "残破圣书"
			elif GS.take_equipment("lantern"):
				what = "熄灯提灯"
			main.write(Col.c("你把%s放上石台。光被黑蜡一点一点吞了进去，没有声音。" % what, Col.DARK))
			main.write(Col.c("法典的封皮温热起来。你的掌心传来一阵灼痛——一枚灰烬色的烙印浮现在那里。", Col.DARK))
			main.gain_item("codex_black")
			main.gain_item("brand")
			for c in GS.companions():
				if c.id == "aileen":
					GS.change_strain(c, 2)
					main.write(Col.c("艾琳盯着那本法典，眼神发直：“……它在叫我。”（艾琳的异化加深）", Col.DARK))
			_done("altar_done")
		"burn":
			var used := _use_one(["holy_water", "candle"])
			if used == "":
				main.write("你握紧护符按在黑蜡上——圣印亮起，黑蜡发出尖叫般的嘶嘶声！")
			else:
				main.write("你把%s泼向墙面。黑蜡发出尖叫般的嘶嘶声，翻滚着、沸腾着——" % DB.items[used].name)
			main.write(Col.c("黑蜡里爬出了它的守护者！", Col.DMG))
			var on_win := func():
				setf("altar_done")
				main.write("最后一缕黑烟散尽。墙面上只剩一枚铜片，表面残存着干净的余温。")
				for c in GS.companions():
					GS.change_strain(c, -3)
				main.write(Col.c("压在每个人胸口的东西松开了。（全队创伤-3）", Col.HEAL))
				main.gain_item("amulet_fire")
			main.start_battle(["whisperer", "nun", "shade"], {"no_flee": true}, on_win, Callable())
		_:
			main.resume_explore()


func _messenger(cid: String) -> void:
	setf("messenger_done")
	if cid == "help":
		var used := _use_one(["herb", "bandage"])
		main.write("你用%s替他包扎，把水囊凑到他嘴边。他喝了两口，喘着气把背上的长弓推给你。" % DB.items[used].name)
		main.write(Col.c("信使：“这把弓……能射穿鬼魂。还有……北边死胡同的箱子，会咬人。”", Col.TALK))
		main.write("他的手垂了下去，但脸上是平静的。")
		main.gain_item("bow_silver")
		main.gain_item("mimic_note")
	else:
		main.write("你踢开他的手。身后的哀求声追了你很久。")
		setf("morale_low")
	main.resume_explore()


func _merchant(cid: String) -> void:
	match cid:
		"hammer", "book":
			GS.gold -= 30
			setf("merchant_" + cid)
			main.gain_item("hammer" if cid == "hammer" else "prayer_book")
			main.write(Col.c("黑商：“好眼光。下次苦战之后，我还会在这儿。”", Col.TALK))
			setf("merchant_done")
			main.resume_explore()
		"trade":
			var opts: Array = []
			for eid in GS.bag:
				var e: EquipmentData = DB.eq(eid)
				var id_copy: String = eid
				opts.append({"label": "交出 " + e.name, "cb": func(): _merchant_trade(id_copy)})
			opts.append({"label": "算了", "cb": func(): run("merchant")})
			main.show_menu("用哪件装备交换？", opts)
		"sell":
			var v := _material_value()
			for k in GS.inventory.keys():
				var it: ItemData = DB.items.get(k)
				if it != null and it.kind == "material":
					GS.inventory.erase(k)
			main.gain_gold(v)
			main.write(Col.c("黑商把杂物一件件对着提灯照过，扔进口袋：“破烂也是钱。”", Col.TALK))
			run("merchant")
		"threat":
			main.write(Col.c("你拔刀的瞬间，提灯的影子拉长、变形——影子里站起来的是一个戴黑铁面具的巨汉。黑商的笑声从很远的地方传来。", Col.DMG))
			setf("merchant_done")
			main.start_battle(["warden"], {"ambush": true}, Callable(), Callable())
		_:
			main.resume_explore()


func _merchant_trade(eid: String) -> void:
	var opts: Array = []
	for pair in [["hammer", "破甲战锤"], ["prayer_book", "圣言祷告书"]]:
		var key: String = "merchant_hammer" if pair[0] == "hammer" else "merchant_book"
		if f(key):
			continue
		var target: String = pair[0]
		opts.append({"label": "换取 " + pair[1], "cb": _merchant_trade_do.bind(eid, target, key)})
	opts.append({"label": "算了", "cb": func(): run("merchant")})
	main.show_menu("换哪一件？", opts)


func _merchant_trade_do(eid: String, target: String, key: String) -> void:
	GS.bag.erase(eid)
	setf(key)
	setf("merchant_done")
	main.write("你把%s推过去。黑商连看都没看就收下了。" % DB.eq(eid).name)
	main.gain_item(target)
	main.resume_explore()


func _hallucination(cid: String) -> void:
	setf("hallucination_done")
	var g: Combatant = GS.get_member("gareth")
	match cid:
		"light":
			if GS.has_item("candle"):
				GS.remove_item("candle")
				main.write("你点燃橙色蜡烛。暖光扫过前方的“加雷斯”——它的影子是反的。")
			else:
				main.write("你摇响安魂银铃。清音扫过前方的“加雷斯”——它的轮廓像水面一样碎开了。")
			main.write("幻象碎裂，叮当一声，一柄长剑落在石板上。剑身里仿佛还封着那声铃响。")
			main.write(Col.c("加雷斯（真的那个）：“……我刚才差点就信了。谢了。”", Col.TALK))
			GS.change_trust(g, 1)
			main.gain_item("sword_reso")
		"front", "back":
			main.write(Col.c("你的刀刃切进了肉里——是温热的。真正的加雷斯闷哼一声，捂着肋下跪倒。另一个“加雷斯”笑着化成了黑烟。", Col.DMG))
			g.hp = maxi(1, g.hp - 10)
			GS.change_trust(g, -2)
			GS.change_strain(g, 1)
			main.write(Col.c("加雷斯：“……你他妈的看清楚再砍！”（加雷斯的信赖下降，心绪动摇）", Col.TALK))
		_:
			main.write("你闭上眼睛，一步步后退。再睁眼时，走廊里只剩下真正的加雷斯，正疑惑地看着你。")
			for c in GS.companions():
				GS.change_strain(c, 1)
	main.check_breakdowns()
	main.resume_explore()


func _boss_after(cid: String) -> void:
	setf("boss_dead")
	if not GS.has_item("key_holy"):
		GS.add_item("key_holy")
	match cid:
		"crown":
			main.show_ending("crown")
		"ash":
			main.show_ending("ash")
		"ash_aileen":
			main.show_ending("ash_aileen")
		"oath":
			main.show_ending("oath")
		_:
			main.write("你把圣徽钥匙攥在手心。它在微弱地跳动，像一颗缩小的心。")
			main.write(Col.c("回到西侧的火盆营地，用圣徽钥匙打开井口闸门，就能离开这里。", Col.WEAK))
			main.resume_explore()


# ---------------------------------------------------------------- V3：异化女性收服线
func run_entity(ab: String) -> void:
	var a: AberrantData = DB.aberrants[ab]
	main.mode = "event"
	if not GS.codex.has(ab):
		GS.codex[ab] = "seen"
	main.write_title("%s · %s" % [a.title, a.name])
	main.write(Col.c(a.revealed, Col.PLACE))
	main.write(Col.c("[i]%s[/i]" % a.backstory, Col.RESIST))
	var opts: Array = []
	var reason := ""
	if not GS.has_item(a.offering):
		reason = "需要【%s】" % DB.items[a.offering].name
	elif a.need_trait != "" and not GS.any_trait(a.need_trait):
		reason = "需要装备【安魂银铃】"
	opts.append({"label": a.offer_label + ("" if reason == "" else "（%s）" % reason), "disabled": reason != "",
		"cb": _entity_offer.bind(ab)})
	var vr := ""
	if a.violent_item != "" and not GS.has_item(a.violent_item):
		vr = "（需要%s）" % DB.items[a.violent_item].name
	opts.append({"label": a.violent_label + vr, "disabled": vr != "", "cb": _entity_violent.bind(ab),
		"hint": "粗暴的手段——她将永远消失"})
	opts.append({"label": "打开浸染图鉴", "cb": main.open_codex_entry.bind(ab, Callable(self, "run_entity").bind(ab))})
	opts.append({"label": "移开视线，离开", "cb": _back_off})
	main.show_menu("✦ %s 在看着你" % a.name, opts)
	main.refresh()


func _entity_offer(ab: String) -> void:
	var a: AberrantData = DB.aberrants[ab]
	main.write(Col.c("› " + a.offer_label, Col.SYS))
	main.write(Col.c("她安静下来，等你开口。你只有一次说对的机会——至少这一次是。", Col.RESIST))
	var replies: Array = [a.right_reply]
	replies.append_array(Array(a.wrong_replies))
	replies.shuffle()
	var opts: Array = []
	for r in replies:
		opts.append({"label": r, "cb": _entity_reply.bind(ab, r == a.right_reply, r)})
	main.show_menu("对%s说：" % a.name, opts)


func _entity_reply(ab: String, right: bool, text: String) -> void:
	var a: AberrantData = DB.aberrants[ab]
	main.write(Col.c("你：" + text, Col.ALLY))
	if right:
		GS.remove_item(a.offering)
		GS.captured[ab] = true
		GS.codex[ab] = "captured"
		GS.add_corruption(12)
		main.write(a.capture_text)
		main.write(Col.c("【%s · %s 来到了你身边】获得异类协同【%s】：%s（浸染+12）" % [a.title, a.name, a.coop_name, a.coop_desc], Col.DARK))
		main.write(Col.c("她们的存在让你的身体也在改变：生命+10 攻+3 防+2。", Col.DARK))
		main.check_alienation()
		main.resume_explore()
	else:
		main.write(Col.c("她的神情一下子冷了下去。三百年的委屈化成了别的东西——", Col.DMG))
		main.start_battle(Array(a.grief_monsters), {}, Callable(), Callable())


func _entity_violent(ab: String) -> void:
	var a: AberrantData = DB.aberrants[ab]
	main.write(Col.c("› " + a.violent_label, Col.SYS))
	GS.lost[ab] = true
	GS.codex[ab] = "lost"
	main.write(Col.c(a.lost_text, Col.DMG))
	if a.violent_item != "":
		GS.remove_item(a.violent_item)
	if ab == "aurora":
		main.gain_item("core_clock")
		GS.add_corruption(10)
		for c in GS.all_companions():
			GS.change_strain(c, 2)
		main.write(Col.c("你把还在摆动的钟芯收进怀里。人类同伴没有看你。（浸染+10，全队创伤+2）", Col.DARK))
		main.resume_explore()
		return
	main.start_battle(Array(a.grief_monsters), {}, Callable(), Callable())


## 沉没祭坛门前：人类同伴彻底决裂
func _parting() -> void:
	var lines: Array = []
	for c in GS.all_companions():
		lines.append(c)
	for c in lines:
		var act: String = {"gareth": "退后一步，把剑收回了鞘里。", "vera": "背起弓，转身没入了黑暗。",
			"aileen": "低声说了一句什么，像是祷词，又像是告别。"}.get(c.id, "离开了。")
		main.write(Col.c("%s：“%s”" % [c.name, c.member.line("alien3")], Col.TALK))
		main.write(Col.c("%s%s" % [c.name, act], Col.RESIST))
	for c in lines:
		GS.party.erase(c)
		GS.reserve.erase(c)
	GS.set_rows()
	setf("parted")
	setf("humans_left")
	main.write("")
	main.write(Col.c("死寂里，盐纱、菌丝、骨弦与钟摆的微响悄然围拢到你身侧。\n有人替你推开了祭坛之门。", Col.DARK))
	main.refresh()
	main.resume_explore()
