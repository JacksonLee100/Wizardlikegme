extends Control
## 表现层 + 流程控制：RichTextLabel 主日志、状态栏、线框小地图、指令按钮组

var log_box: RichTextLabel
var status_box: RichTextLabel
var info_box: RichTextLabel
var minimap: Minimap
var main_area: HBoxContainer
var codex_area: HBoxContainer
var portrait: PortraitCanvas
var codex_text: RichTextLabel
var prompt_label: Label
var btn_grid: GridContainer
var current_buttons: Array = []

var mode: String = "title"
var dungeon: DungeonMap
var story: Story
var battle: Battle
var battle_on_win: Callable
var battle_on_flee: Callable
var battle_queue: Array = []
var battle_cmds: Dictionary = {}
var planned_items: Dictionary = {}
var cmd_index: int = 0

var smoke_mode: bool = false
var menu_serial: int = 0


func _ready() -> void:
	randomize()
	dungeon = DungeonMap.new()
	story = Story.new(self)
	_build_ui()
	minimap.dungeon = dungeon
	if "--sim" in OS.get_cmdline_user_args():
		_run_sim.call_deferred()
		return
	if "--smoke" in OS.get_cmdline_user_args():
		smoke_mode = true
		_run_smoke.call_deferred()
		return
	show_title()
	if "--shot" in OS.get_cmdline_user_args():
		_run_shots.call_deferred()


## 截图验证（--shot）：探索界面与战斗界面
func _run_shots() -> void:
	var dir: String = OS.get_cmdline_user_args()[-1]
	new_game()
	current_buttons[0].pressed.emit()
	for d in [1, 1, 1]:
		try_move(d)
		if mode != "explore":
			current_buttons[current_buttons.size() - 1].pressed.emit()
	await get_tree().create_timer(0.5).timeout
	get_viewport().get_texture().get_image().save_png(dir + "/shot_explore.png")
	GS.party.append(Combatant.from_member(DB.members["gareth"]))
	GS.party.append(Combatant.from_member(DB.members["aileen"]))
	GS.set_rows()
	start_battle(["drifter", "nun", "shade"], {}, Callable(), Callable())
	current_buttons[0].pressed.emit()
	await get_tree().create_timer(0.5).timeout
	get_viewport().get_texture().get_image().save_png(dir + "/shot_battle.png")
	battle = null
	GS.time_reverse()
	for ab in ["violet", "selena", "margaret", "aurora"]:
		GS.codex[ab] = "captured" if ab != "aurora" else "seen"
	GS.captured["violet"] = true
	clear_log()
	story.run_entity("selena")
	await get_tree().create_timer(0.4).timeout
	get_viewport().get_texture().get_image().save_png(dir + "/shot_entity.png")
	for ab in ["violet", "selena", "margaret", "aurora"]:
		open_codex_entry(ab, Callable(self, "resume_explore"))
		await get_tree().create_timer(0.4).timeout
		get_viewport().get_texture().get_image().save_png(dir + "/shot_codex_%s.png" % ab)
	_close_codex(Callable(self, "resume_explore"))
	get_tree().quit()


# ================================================================ UI 构建
func _build_ui() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "Source Han Sans SC",
		"PingFang SC", "SimHei", "sans-serif"])
	var bold := SystemFont.new()
	bold.font_names = font.font_names
	bold.font_weight = 700
	var italic := SystemFont.new()
	italic.font_names = font.font_names
	italic.font_italic = true
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 16
	th.set_stylebox("normal", "Button", _box(Color("1b1a20"), Color("4a4336")))
	th.set_stylebox("hover", "Button", _box(Color("262430"), Color("b89a5a")))
	th.set_stylebox("pressed", "Button", _box(Color("332f26"), Color("f0c05a")))
	th.set_stylebox("disabled", "Button", _box(Color("141317"), Color("2a2730")))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", Color("d8cfb8"))
	th.set_color("font_hover_color", "Button", Color("f5e6c0"))
	th.set_color("font_disabled_color", "Button", Color("5a5560"))
	th.set_color("font_color", "Label", Color("b8ab8a"))
	th.set_color("default_color", "RichTextLabel", Color("cfc8bb"))
	th.set_font("bold_font", "RichTextLabel", bold)
	th.set_font("italics_font", "RichTextLabel", italic)
	theme = th

	var bg := ColorRect.new()
	bg.color = Color("0c0b0e")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	margin.add_child(vb)

	status_box = _rich()
	status_box.custom_minimum_size = Vector2(0, 92)
	vb.add_child(_panel(status_box))

	var hb := HBoxContainer.new()
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 8)
	vb.add_child(hb)
	main_area = hb
	codex_area = HBoxContainer.new()
	codex_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	codex_area.add_theme_constant_override("separation", 12)
	codex_area.visible = false
	vb.add_child(codex_area)
	portrait = PortraitCanvas.new()
	portrait.custom_minimum_size = Vector2(360, 470)
	codex_area.add_child(_panel(portrait))
	codex_text = _rich()
	var cp := _panel(codex_text)
	cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_area.add_child(cp)
	log_box = _rich()
	log_box.scroll_following = true
	var lp := _panel(log_box)
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(lp)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(304, 0)
	right.add_theme_constant_override("separation", 8)
	hb.add_child(right)
	minimap = Minimap.new()
	minimap.custom_minimum_size = Vector2(288, 288)
	right.add_child(_panel(minimap))
	info_box = _rich()
	info_box.add_theme_font_size_override("normal_font_size", 14)
	var ip := _panel(info_box)
	ip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(ip)

	var cmd := VBoxContainer.new()
	prompt_label = Label.new()
	cmd.add_child(prompt_label)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 124)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	btn_grid = GridContainer.new()
	btn_grid.columns = 4
	btn_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_grid.add_theme_constant_override("h_separation", 6)
	btn_grid.add_theme_constant_override("v_separation", 6)
	sc.add_child(btn_grid)
	cmd.add_child(sc)
	vb.add_child(_panel(cmd))


func _box(bgc: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bgc
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb


func _rich() -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.selection_enabled = false
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r


func _panel(child: Control) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("131217")
	sb.border_color = Color("38332b")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(child)
	return p


# ================================================================ 文本输出
func write(t: String) -> void:
	log_box.append_text(t + "\n")


func write_title(t: String) -> void:
	log_box.append_text("\n" + Col.c("[b]◆ %s[/b]" % t, Col.PLACE) + "\n")


func clear_log() -> void:
	log_box.clear()


func refresh() -> void:
	if battle != null and mode == "battle":
		status_box.text = battle.status_line()
	else:
		status_box.text = _party_summary()
	info_box.text = _info_text()
	minimap.queue_redraw()


func _party_summary() -> String:
	if GS.party.is_empty():
		return ""
	var rn := ["前排", "中排", "后排"]
	var lines: Array = []
	for c in GS.party:
		var hpc := Col.DMG if c.hp * 3 < c.max_hp() else Col.HEAL
		var s := "%s %s〔%s〕 HP %s  法术位/体力 %d/%d  攻%d 防%d 敏%d" % [Col.c(rn[c.row], Col.RESIST), Col.c(c.name, Col.ALLY),
			c.member.class_cn, Col.c("%d/%d" % [c.hp, c.max_hp()], hpc), c.sp, c.max_sp(), c.atk(), c.defense(), c.agi()]
		if c.id != "hero":
			s += "  " + Col.c("信赖:%s 心绪:%s" % [GS.trust_word(c.trust), GS.strain_word(c.strain, c.corrupted)],
				Col.DARK if c.corrupted else Col.TALK)
		elif GS.awakened():
			s += "  " + Col.c("〔畸变缝合师〕浸染 %d（%s）" % [GS.corruption, GS.corruption_word(GS.corruption)], Col.DARK)
		lines.append(s)
	return "\n".join(lines)


func _info_text() -> String:
	if GS.party.is_empty():
		return ""
	var p: Vector2i = GS.pos
	var t := Col.c("[b]%s[/b]" % dungeon.cell_name(p), Col.PLACE) + "\n"
	t += "%s  (%d,%d)  面朝%s\n" % [dungeon.zone_cn(p), p.x, p.y, DungeonMap.DIR_CN[GS.facing]]
	t += "Lv.%d  经验 %d（距升级 %d）\n" % [GS.level, GS.xp, GS.xp_to_next()]
	t += "金币 %s  火盆余烬 %s\n" % [Col.c(str(GS.gold), Col.WEAK), Col.c(str(GS.rest_charges), Col.WEAK)]
	if GS.awakened():
		t += Col.c("时间逆转后 · 浸染 %d · 异类 %d/4 · 疏离阶段 %d\n" % [GS.corruption, GS.captured_count(), GS.alienation_stage()], Col.DARK)
	else:
		t += Col.c("一周目 · 普通人\n", Col.RESIST)
	if GS.light_steps > 0:
		t += Col.c("暖橙烛光：剩余 %d 步\n" % GS.light_steps, Col.WEAK)
	var keys: Array = []
	for k in GS.inventory.keys():
		var it: ItemData = DB.items.get(k)
		if it != null and it.kind in ["key", "token"]:
			keys.append(Col.c(it.name, Col.LOOT if it.kind == "key" else Col.WEAK))
	if not keys.is_empty():
		t += "关键物：" + "、".join(keys) + "\n"
	if not GS.reserve.is_empty():
		t += Col.c("营地等候：" + "、".join(GS.reserve.map(func(c): return c.name)), Col.RESIST) + "\n"
	t += Col.c("\n图例：● 营地  ! 事件  ? 可疑点  X 首领%s\n橙线 = 上锁的门" % ("  ✦ 异类" if GS.awakened() else ""), Col.RESIST)
	return t


# ================================================================ 菜单
## option: {label, cb: Callable, disabled: bool, hint: String}
func show_menu(prompt: String, options: Array) -> void:
	prompt_label.text = prompt
	for ch in btn_grid.get_children():
		btn_grid.remove_child(ch)
		ch.queue_free()
	current_buttons.clear()
	var n := 0
	for o in options:
		var b := Button.new()
		var label: String = o.get("label", "?")
		var disabled: bool = o.get("disabled", false)
		if not disabled and n < 9:
			n += 1
			label = "%d. %s" % [n, label]
		b.text = label
		b.disabled = disabled
		b.tooltip_text = o.get("hint", "")
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 34)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var cb: Callable = o.get("cb", Callable())
		if cb.is_valid():
			b.pressed.connect(cb)
		btn_grid.add_child(b)
		if not disabled:
			current_buttons.append(b)
	menu_serial += 1


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: int = event.keycode
	if mode == "explore":
		var dir := -1
		match k:
			KEY_W, KEY_UP: dir = 0
			KEY_D, KEY_RIGHT: dir = 1
			KEY_S, KEY_DOWN: dir = 2
			KEY_A, KEY_LEFT: dir = 3
		if dir >= 0:
			try_move(dir)
			get_viewport().set_input_as_handled()
			return
	if k >= KEY_1 and k <= KEY_9:
		var idx := k - KEY_1
		if idx < current_buttons.size():
			current_buttons[idx].pressed.emit()
			get_viewport().set_input_as_handled()


# ================================================================ 标题 / 新游戏
func show_title() -> void:
	mode = "title"
	battle = null
	clear_log()
	status_box.text = ""
	info_box.text = ""
	write("\n\n" + Col.c("[b]沉 没 礼 拜 堂 地 下 室[/b]", Col.PLACE))
	write(Col.c("—— 盐蚀钟声与未熄之火 ——", Col.RESIST))
	write("\n三百年前，灰烬礼拜堂在一次“净灵仪式”中失控。地下室的古钟没有敲响黎明，反而把整座礼拜堂拖入潮湿的盐层与低语回响之中。")
	write("如今，地下室深处仍回荡着礼拜堂看守者的守卫指令。\n")
	write(Col.c("操作：方向键 / WASD 移动；数字键 1-9 选择指令；鼠标悬停按钮查看说明。", Col.SYS))
	write(Col.c("提示：灵体会让刀剑与箭矢“穿体而过”——留意暖光、圣言与银铃。硬壳惧怕钝器。队友会记住你的每一个命令。", Col.SYS))
	show_menu("沉没礼拜堂地下室", [
		{"label": "新的巡夜（开始游戏）", "cb": new_game},
		{"label": "读取存档", "disabled": not GS.has_save(), "cb": load_game},
	])
	minimap.queue_redraw()


func new_game() -> void:
	GS.new_game()
	battle = null
	clear_log()
	refresh()
	story.run("intro")


func load_game() -> void:
	if GS.load_game():
		battle = null
		clear_log()
		write(Col.c("存档已读取。火盆的余温还在。", Col.SYS))
		resume_explore()
	else:
		write(Col.c("读取存档失败。", Col.DMG))


# ================================================================ 探索
func resume_explore() -> void:
	mode = "explore"
	refresh()
	write(dungeon.exits_text(GS.pos))
	show_explore_menu()


func show_explore_menu() -> void:
	mode = "explore"
	var opts: Array = []
	for d in [0, 3, 1, 2]:
		opts.append({"label": "%s %s" % [DungeonMap.ARROW[d], DungeonMap.DIR_CN[d]], "disabled": not dungeon.is_open(GS.pos, d),
			"cb": try_move.bind(d), "hint": dungeon.exit_label(GS.pos, d)})
	var ev := story.cell_event(GS.pos)
	if ev != "":
		opts.append({"label": "调查此处 [!]", "cb": func(): story.run(ev)})
	opts.append({"label": "背包", "cb": open_bag.bind(Callable(self, "resume_explore"))})
	opts.append({"label": "队伍详情", "cb": show_party_detail})
	if GS.awakened():
		opts.append({"label": "缝合（畸变缝合师）", "cb": open_stitch.bind(Callable(self, "show_explore_menu"))})
		opts.append({"label": "浸染图鉴", "cb": open_codex.bind(Callable(self, "show_explore_menu"))})
	if dungeon.char_at(GS.pos) == "S":
		opts.append({"label": "营地（火盆）", "cb": open_camp})
	show_menu("探索 —— 方向键 / WASD 移动，数字键选择", opts)
	refresh()


func try_move(d: int) -> void:
	if mode != "explore":
		return
	GS.facing = d
	var res: Dictionary = dungeon.try_enter(GS.pos, d)
	if res.msg != "":
		write(res.msg)
	if not res.ok:
		refresh()
		return
	GS.prev_pos = GS.pos
	GS.pos = GS.pos + DungeonMap.DIRS[d]
	GS.steps += 1
	GS.steps_since_battle += 1
	if GS.light_steps > 0:
		GS.light_steps -= 1
		if GS.light_steps == 0:
			write(Col.c("橙色蜡烛燃尽了，暖光缩回黑暗里。", Col.RESIST))
	GS.mark_explored(GS.pos)
	describe_cell()
	refresh()
	if story.on_enter(GS.pos):
		return
	if story.random_event(GS.pos):
		return
	if _roll_encounter():
		return
	show_explore_menu()


func step_back() -> void:
	if GS.prev_pos != GS.pos:
		GS.pos = GS.prev_pos
		write(Col.c("你退回了%s。" % dungeon.cell_name(GS.pos), Col.RESIST))


func describe_cell() -> void:
	var p: Vector2i = GS.pos
	write("\n" + Col.c("[b]%s[/b]" % dungeon.cell_name(p), Col.PLACE) + Col.c("  · %s · 面朝%s" % [dungeon.zone_cn(p), DungeonMap.DIR_CN[GS.facing]], Col.RESIST))
	var vision := dungeon.vision_text(p)
	if vision != "":
		write(vision)
	else:
		write(Col.c("[i]" + dungeon.ambience(p) + "[/i]", Col.RESIST))
	write(dungeon.exits_text(p))


func _roll_encounter() -> bool:
	var z := dungeon.zone(GS.pos)
	if z == "west" or GS.steps_since_battle < 4 or dungeon.char_at(GS.pos) != ".":
		return false
	var chance := 0.11 if z == "mid" else 0.15
	if randf() >= chance:
		return false
	var table := "east"
	if z == "mid":
		table = "mid_easy" if (GS.party.size() == 1 or GS.level < 2) else "mid"
	var group: Array = DB.ENCOUNTERS[table].pick_random()
	write(Col.c("黑暗里有什么动了——", Col.DMG))
	start_battle(group.duplicate(), {}, Callable(), Callable())
	return true


# ================================================================ 物品 / 装备文本
func gain_gold(n: int) -> void:
	if n <= 0:
		return
	GS.gold += n
	write(Col.c("获得 %d 枚金币。" % n, Col.LOOT))


func gain_item(id: String, n: int = 1) -> void:
	if id == "goldbag":
		var g := 0
		for i in n:
			g += randi_range(8, 15)
		gain_gold(g)
		return
	if DB.eq(id) != null:
		for i in n:
			GS.bag.append(id)
		write(Col.c("获得装备 ", Col.LOOT) + equip_text(DB.eq(id)))
		return
	var it: ItemData = DB.items.get(id)
	if it == null:
		return
	GS.add_item(id, n)
	write(Col.c("获得【%s】×%d" % [it.name, n], Col.LOOT) + Col.c("  " + it.effect, Col.RESIST))


func equip_text(e: EquipmentData) -> String:
	var tend := e.tendency()
	var t := Col.c("【%s】" % e.name, Col.LOOT) + Col.c("%s  %s" % [e.kind_label, e.stat_text()], Col.RESIST)
	if tend != "":
		t += Col.c("  倾向：" + tend, Col.WEAK if tend != "抗实体" else Col.SYS)
	if e.trait_name != "":
		t += "\n    特性" + Col.c("【%s】" % e.trait_name, Col.WEAK) + e.trait_desc
	for x in e.extra_traits:
		t += "\n    融合" + Col.c(DB.fusion_desc(x), Col.DARK if x == "maddened" else Col.WEAK)
	t += "\n    " + Col.c("[i]%s[/i]" % e.description, Col.RESIST)
	return t


func open_bag(back: Callable) -> void:
	write_title("背包")
	var opts: Array = []
	if GS.inventory.is_empty():
		write(Col.c("背包里空空荡荡。", Col.RESIST))
	for k in GS.inventory.keys():
		var it: ItemData = DB.items.get(k)
		if it == null or it.kind == "material":
			continue
		write("%s ×%d  %s\n    %s" % [Col.c(it.name, Col.LOOT), GS.count(k), Col.c(it.effect, Col.SYS), Col.c("[i]" + it.description + "[/i]", Col.RESIST)])
		if k in ["herb", "bandage", "candle", "scroll", "mimic_note", "manuscript", "lute"]:
			opts.append({"label": "使用 %s ×%d" % [it.name, GS.count(k)], "cb": _field_use.bind(k, back), "hint": it.effect})
	var mats := GS.materials()
	if not mats.is_empty():
		write(Col.c("缝合素材：" + "、".join(mats.map(func(m): return "%s〔%s〕×%d" % [DB.items[m].name, DB.ESSENCE_CN[DB.items[m].essence], GS.count(m)])), Col.RESIST))
	if not GS.bag.is_empty():
		write(Col.c("—— 闲置装备 %d 件（在营地火盆处可整理装备）——" % GS.bag.size(), Col.SYS))
		var seen := {}
		for eid in GS.bag:
			if seen.has(eid):
				continue
			seen[eid] = true
			var cnt := GS.bag.count(eid)
			write(equip_text(DB.eq(eid)) + (" ×%d" % cnt if cnt > 1 else ""))
	opts.append({"label": "返回", "cb": back})
	show_menu("背包 —— 选择要使用的物品", opts)


func _field_use(id: String, back: Callable) -> void:
	var it: ItemData = DB.items[id]
	match id:
		"herb", "bandage":
			var opts: Array = []
			for c in GS.party:
				opts.append({"label": "%s  HP %d/%d" % [c.name, c.hp, c.max_hp()], "disabled": c.hp >= c.max_hp(),
					"cb": _field_heal.bind(id, c, back)})
			opts.append({"label": "取消", "cb": open_bag.bind(back)})
			show_menu("对谁使用%s？" % it.name, opts)
			return
		"candle":
			GS.remove_item("candle")
			GS.light_steps = 15
			write(Col.c("你点燃一支橙色蜡烛。火苗稳重不摇晃，甜香驱散了腥气。暖光照亮了周围的砖缝。（15步）", Col.WEAK))
			story._passive_discovery(GS.pos)
			if GS.in_party("aileen"):
				write(Col.c("艾琳的肩膀明显放松了下来。", Col.TALK))
		"scroll":
			GS.remove_item("scroll")
			var hint: String = DB.SCROLL_HINTS[GS.scroll_index % DB.SCROLL_HINTS.size()]
			GS.scroll_index += 1
			write("你展开褪色的羊皮纸，就着微光辨认断续的字迹：\n" + Col.c("[i]" + hint + "[/i]", Col.WEAK))
		_:
			write(Col.c("[i]" + it.description + "[/i]", Col.WEAK))
	refresh()
	open_bag(back)


func _field_heal(id: String, c: Combatant, back: Callable) -> void:
	if not GS.remove_item(id):
		return
	var it: ItemData = DB.items[id]
	var h := c.heal(it.power)
	write("你为 %s 使用了%s，恢复 %s 点生命。" % [c.name, it.name, Col.c(str(h), Col.HEAL)])
	refresh()
	open_bag(back)


func show_party_detail() -> void:
	write_title("队伍详情")
	var rn := ["前排", "中排", "后排"]
	for c in GS.party:
		_write_member(c, rn[c.row])
	for c in GS.reserve:
		_write_member(c, "营地等候")
	write(Col.c("近战只能打击敌方前排（前排全灭后可攻击后排）；远程与咒文可跨排。我方后排无法近战。", Col.SYS))
	show_explore_menu()


func _write_member(c: Combatant, where: String) -> void:
	var t := "%s %s〔%s〕 HP %d/%d  法术位/体力 %d/%d  攻%d 防%d 敏%d" % [Col.c(where, Col.RESIST), Col.c("[b]" + c.name + "[/b]", Col.ALLY),
		c.member.class_cn, c.hp, c.max_hp(), c.sp, c.max_sp(), c.atk(), c.defense(), c.agi()]
	if c.id != "hero":
		t += "\n    " + Col.c("信赖：%s  心绪：%s  —— %s" % [GS.trust_word(c.trust), GS.strain_word(c.strain, c.corrupted), c.member.personality], Col.TALK)
	write(t)
	for slot in Combatant.SLOTS:
		var e: EquipmentData = DB.eq(c.equip[slot])
		if e != null:
			write("    %s：%s %s %s" % [EquipmentData.SLOT_CN[slot], Col.c(e.name, Col.LOOT), Col.c(e.stat_text(), Col.RESIST),
				Col.c("【%s】" % e.trait_name, Col.WEAK)])
	var sk: Array = c.skill_list().map(func(s): return DB.skills[s].name)
	if not sk.is_empty():
		write("    技能：" + "、".join(sk))


# ================================================================ 营地
func open_camp() -> void:
	mode = "camp"
	write_title("残破圣坛与火盆")
	write(Col.c("[i]火盆里的炭被你拨亮。壁龛上那行字在火光里忽明忽暗：“别信钟声，别碰黑蜡，找到活人就拉上他们。”[/i]", Col.RESIST))
	for c in GS.reserve:
		var sulk: bool = GS.flags.get(c.id + "_sulk", false)
		write(Col.c("%s 坐在火盆另一侧%s。" % [c.name, "，背对着你" if sulk else "，在等你"], Col.TALK))
	_camp_menu()


func _camp_menu() -> void:
	mode = "camp"
	var opts: Array = [
		{"label": "休整（余烬 %d）" % GS.rest_charges, "disabled": GS.rest_charges <= 0, "cb": _camp_rest,
			"hint": "消耗1份火盆余烬：全员恢复HP/法术位，创伤-1"},
		{"label": "整理装备", "cb": _camp_equip},
		{"label": "调整队形", "cb": _camp_formation, "disabled": GS.party.size() < 2},
		{"label": "安抚队友", "cb": _camp_soothe, "disabled": GS.all_companions().is_empty()},
		{"label": "队伍调整（等候 %d）" % GS.reserve.size(), "cb": _camp_reserve, "disabled": GS.reserve.is_empty() and GS.companions().is_empty()},
		{"label": "背包", "cb": open_bag.bind(Callable(self, "_camp_menu"))},
		{"label": "手动存档", "cb": _camp_save},
		{"label": "读取存档", "cb": load_game, "disabled": not GS.has_save()},
		{"label": "用圣徽钥匙打开井口闸门" if GS.has_item("key_holy") else "井口闸门（需要圣徽钥匙）",
			"disabled": not GS.has_item("key_holy"), "cb": func(): show_ending("normal")},
		{"label": "离开火盆", "cb": resume_explore},
	]
	show_menu("营地 —— 火盆的余温", opts)
	refresh()


func _camp_rest() -> void:
	GS.rest_charges -= 1
	for c in GS.party + GS.reserve:
		c.hp = c.max_hp()
		c.sp = c.max_sp()
		c.statuses.clear()
		if c.id != "hero" and not c.corrupted:
			GS.change_strain(c, -1)
	for k in GS.flags.keys():
		if str(k).begins_with("soothed_"):
			GS.flags.erase(k)
	write(Col.c("你们围着火盆睡了一觉。梦里没有钟声。（全员恢复，创伤-1）", Col.HEAL))
	var comps := GS.companions()
	var stage := GS.alienation_stage()
	if not comps.is_empty():
		var c: Combatant = comps.pick_random()
		var key := "camp" if stage == 0 else "alien%d" % mini(stage, 2)
		var l := c.member.line(key)
		if l != "":
			write(Col.c("%s：“%s”" % [c.name, l], Col.TALK))
	if stage >= 2:
		for c in GS.all_companions():
			GS.change_trust(c, -1)
		write(Col.c("【戒备与隔阂】火盆被分成了两边。你这一边，只有你——和他们看不见的东西。（人类同伴信赖-1）", Col.DARK))
	_camp_menu()


func _camp_save() -> void:
	if GS.save_game():
		write(Col.c("你在壁龛上刻下一道新的划痕。（已存档）", Col.SYS))
	else:
		write(Col.c("存档失败。", Col.DMG))
	_camp_menu()


func _camp_soothe() -> void:
	var opts: Array = []
	for c in GS.all_companions():
		var done: bool = GS.flags.get("soothed_" + c.id, false)
		opts.append({"label": "与%s谈心（%s / %s）" % [c.name, GS.trust_word(c.trust), GS.strain_word(c.strain, c.corrupted)],
			"disabled": done, "cb": _do_soothe.bind(c)})
	opts.append({"label": "返回", "cb": _camp_menu})
	show_menu("安抚谁？（每次休整后各一次）", opts)


func _do_soothe(c: Combatant) -> void:
	GS.flags["soothed_" + c.id] = true
	var sulk: bool = GS.flags.get(c.id + "_sulk", false)
	if sulk:
		c.trust = maxi(c.trust, -1)
		GS.change_trust(c, 2)
		GS.change_strain(c, -3)
		GS.flags.erase(c.id + "_sulk")
		write(Col.c("你在%s身边坐了很久，没有辩解。最后，%s接过了你递去的水囊。（不再赌气，可重新入队）" % [c.name, c.name], Col.TALK))
	elif c.corrupted:
		write(Col.c("你对艾琳说话。她看着你，微笑，点头。你不确定她听见的是不是你的声音。", Col.DARK))
	elif GS.alienation_stage() >= 2:
		write(Col.c("%s：“%s”" % [c.name, c.member.line("alien2")], Col.TALK))
		write(Col.c("（你们之间隔着的东西，聊天已经填不平了。）", Col.RESIST))
	else:
		GS.change_trust(c, 1)
		GS.change_strain(c, -1)
		var l := c.member.line("camp")
		write(Col.c("你们就着火光聊了一会儿。%s：“%s”（信赖↑ 心绪平复）" % [c.name, l], Col.TALK))
	refresh()
	_camp_soothe()


func _camp_formation() -> void:
	var rn := ["前", "中", "后"]
	var opts: Array = []
	for i in GS.party.size():
		for j in range(i + 1, GS.party.size()):
			opts.append({"label": "交换 %s·%s ↔ %s·%s" % [rn[i], GS.party[i].name, rn[j], GS.party[j].name],
				"cb": _swap_rows.bind(i, j)})
	opts.append({"label": "返回", "cb": _camp_menu})
	show_menu("调整队形（前排承受多数近战攻击；后排无法近战）", opts)


func _swap_rows(i: int, j: int) -> void:
	var t = GS.party[i]
	GS.party[i] = GS.party[j]
	GS.party[j] = t
	GS.set_rows()
	write("队形调整：" + "  ".join(GS.party.map(func(c): return ["前", "中", "后"][c.row] + "·" + c.name)))
	refresh()
	_camp_formation()


func _camp_reserve() -> void:
	var opts: Array = []
	for r in GS.reserve:
		var sulk: bool = GS.flags.get(r.id + "_sulk", false)
		if GS.party.size() < 3:
			opts.append({"label": "让%s入队" % r.name, "disabled": sulk, "cb": _reserve_join.bind(r, null)})
		else:
			for c in GS.companions():
				opts.append({"label": "让%s替换%s" % [r.name, c.name], "disabled": sulk, "cb": _reserve_join.bind(r, c)})
	for c in GS.companions():
		opts.append({"label": "让%s留在营地" % c.name, "cb": _reserve_leave.bind(c)})
	opts.append({"label": "返回", "cb": _camp_menu})
	show_menu("队伍调整（最多3人；赌气的队友需要先安抚）", opts)


func _reserve_join(r: Combatant, out) -> void:
	if out != null:
		var idx := GS.party.find(out)
		GS.party[idx] = r
		GS.reserve.erase(r)
		GS.reserve.append(out)
	else:
		GS.reserve.erase(r)
		GS.party.append(r)
	GS.set_rows()
	write(Col.c("%s 回到了队伍里。" % r.name, Col.ALLY))
	_camp_reserve()


func _reserve_leave(c: Combatant) -> void:
	GS.party.erase(c)
	GS.reserve.append(c)
	GS.set_rows()
	write(Col.c("%s 留在火盆边等候。" % c.name, Col.RESIST))
	_camp_reserve()


func _camp_equip() -> void:
	var opts: Array = []
	for c in GS.party + GS.reserve:
		opts.append({"label": "%s〔%s〕" % [c.name, c.member.class_cn], "cb": _equip_member.bind(c)})
	opts.append({"label": "返回", "cb": _camp_menu})
	show_menu("为谁整理装备？", opts)


func _equip_member(c: Combatant) -> void:
	_write_member(c, "整理")
	var opts: Array = []
	for slot in Combatant.SLOTS:
		var e: EquipmentData = DB.eq(c.equip[slot])
		var locked: bool = slot == "core" and not (c.is_hero() and GS.awakened())
		opts.append({"label": "%s：%s" % [EquipmentData.SLOT_CN[slot], ("未开放" if locked else (e.name if e != null else "—"))],
			"disabled": locked, "cb": _equip_slot.bind(c, slot), "hint": "觉醒【畸变缝合师】后开放" if locked else ""})
	opts.append({"label": "返回", "cb": _camp_equip})
	show_menu("%s 的装备" % c.name, opts)


func _equip_slot(c: Combatant, slot: String) -> void:
	var opts: Array = []
	var seen := {}
	for eid in GS.bag:
		var e: EquipmentData = DB.eq(eid)
		if e.slot != slot or seen.has(eid):
			continue
		seen[eid] = true
		var ok := c.can_equip(e)
		write(equip_text(e) + ("" if ok else Col.c("  （%s适性不符）" % c.name, Col.DMG)))
		opts.append({"label": "%s %s" % [e.name, e.stat_text()], "disabled": not ok, "hint": "【%s】%s" % [e.trait_name, e.trait_desc],
			"cb": _do_equip.bind(c, slot, eid)})
	if c.equip[slot] != "":
		opts.append({"label": "卸下", "cb": _do_equip.bind(c, slot, "")})
	if opts.is_empty():
		write(Col.c("背包里没有可用于该槽位的装备。", Col.RESIST))
	opts.append({"label": "返回", "cb": _equip_member.bind(c)})
	show_menu("%s · %s" % [c.name, EquipmentData.SLOT_CN[slot]], opts)


func _do_equip(c: Combatant, slot: String, eid: String) -> void:
	var cur: String = c.equip[slot]
	if cur != "":
		GS.bag.append(cur)
	if eid != "":
		GS.bag.erase(eid)
	c.equip[slot] = eid
	c.hp = mini(c.hp, c.max_hp())
	if eid != "":
		write("%s 装备了 %s。" % [c.name, Col.c(DB.eq(eid).name, Col.LOOT)])
		if eid == "codex_black" and c.id == "aileen":
			write(Col.c("艾琳的手指抚过黑蜡封皮，停了很久。", Col.DARK))
		if DB.eq(eid).slot == "core":
			var gain := 5 if eid == "core_lung" else 2
			GS.add_corruption(gain)
			write(Col.c("缝线穿过皮肤，核心与你的心跳对齐了。（浸染+%d）" % gain, Col.DARK))
			check_alienation()
	refresh()
	_equip_member(c)


# ================================================================ 招募 / 心理
func recruit(mid: String, trust: int, then: Callable) -> void:
	var c := Combatant.from_member(DB.members[mid])
	c.trust = trust
	write(Col.c("%s：“%s”" % [c.name, c.member.line("join")], Col.TALK))
	write(Col.c("【%s〔%s〕加入了队伍】" % [c.name, c.member.class_cn], Col.WEAK))
	for slot in c.equip.keys():
		if c.equip[slot] != "":
			write("    携带：" + equip_text(DB.eq(c.equip[slot])))
	if GS.party.size() < 3:
		_insert_party(c)
		_after(then)
		return
	var opts: Array = []
	for o in GS.companions():
		opts.append({"label": "让%s回营地等候" % o.name, "cb": _recruit_swap.bind(c, o, then)})
	opts.append({"label": "让%s先去营地等候" % c.name, "cb": _recruit_swap.bind(c, null, then)})
	show_menu("队伍已满三人——谁去营地等候？", opts)


func _recruit_swap(c: Combatant, out, then: Callable) -> void:
	if out == null:
		GS.reserve.append(c)
		write(Col.c("%s 点点头，独自往西侧的火盆走去。" % c.name, Col.RESIST))
	else:
		GS.party.erase(out)
		GS.reserve.append(out)
		write(Col.c("%s 拍了拍你的肩，往火盆营地去了。" % out.name, Col.RESIST))
		_insert_party(c)
	_after(then)


func _insert_party(c: Combatant) -> void:
	var all: Array = GS.party.duplicate()
	all.append(c)
	var sorted: Array = []
	for r in 3:
		for x in all:
			if x.member.preferred_row == r:
				sorted.append(x)
	GS.party = sorted
	GS.set_rows()
	refresh()


## 执行后续回调；若回调没有展示新菜单，则回到探索
func _after(then: Callable) -> void:
	var serial := menu_serial
	if then.is_valid():
		then.call()
	if menu_serial == serial:
		resume_explore()


func check_breakdowns() -> void:
	for c in GS.companions():
		if c.id == "aileen" and c.strain >= 10 and not c.corrupted:
			c.corrupted = true
			write(Col.c("艾琳忽然安静了下来。她不再发抖，也不再看蜡烛。她的瞳孔里倒映着不属于这里的火光。", Col.DARK))
			write(Col.c("【艾琳 · 异化】她的咒文变得更强了——也更不像她了。", Col.DARK))
			continue
		var broke: bool = c.trust <= -5 or (c.strain >= 10 and c.id != "aileen")
		if not broke:
			continue
		write(Col.c("%s：“%s”" % [c.name, c.member.line("leave")], Col.TALK))
		GS.party.erase(c)
		match c.id:
			"vera":
				var stolen := int(GS.gold / 2)
				GS.gold -= stolen
				GS.flags["vera_fled"] = true
				var extra := ""
				if GS.has_item("key_warden") and not GS.flags.get("dungeon_open", false):
					GS.remove_item("key_warden")
					extra = "，还有典狱长钥匙"
				write(Col.c("【薇拉离开了队伍】她顺走了 %d 枚金币%s，消失在黑暗里。" % [stolen, extra], Col.DMG))
			_:
				GS.reserve.append(c)
				GS.flags[c.id + "_sulk"] = true
				GS.flags[c.id + "_left"] = true
				write(Col.c("【%s愤然离队，退回了火盆营地】需要在营地安抚后才能重新入队。" % c.name, Col.DMG))
		GS.set_rows()
	refresh()


# ================================================================ 畸变缝合师：拼合 / 融合
var _stitch_back: Callable
var _stitch_first: String = ""


func open_stitch(back: Callable) -> void:
	_stitch_back = back
	_stitch_first = ""
	write_title("缝合台")
	var mats := GS.materials()
	if mats.is_empty():
		write(Col.c("你没有任何缝合素材。击败怪物、带着手术刀拆解它们。", Col.RESIST))
	else:
		write(Col.c("素材：" + "、".join(mats.map(func(m): return "%s〔%s〕×%d" % [DB.items[m].name, DB.ESSENCE_CN[DB.items[m].essence], GS.count(m)])), Col.RESIST))
	write(Col.c("当前浸染 %d（%s）。疯狂·浸染方向与生物素材会加深它。" % [GS.corruption, GS.corruption_word(GS.corruption)], Col.DARK))
	show_menu("缝合台", [
		{"label": "怪物拼合（两份素材 → 造物）", "disabled": _mat_units() < 2, "cb": _stitch_pick_a,
			"hint": "盐+盐=盐爆弹；盐+腐殖=诱饵；腐殖+血肉=菌丝召唤体……含低语的组合一律生成【低语胚胎】"},
		{"label": "武器融合（锻造 / 注能 / 疯狂·浸染）", "disabled": mats.is_empty(), "cb": _fuse_pick_weapon},
		{"label": "返回", "cb": _stitch_back},
	])
	refresh()


func _mat_units() -> int:
	var n := 0
	for m in GS.materials():
		n += GS.count(m)
	return n


func _stitch_pick_a() -> void:
	var opts: Array = []
	for m in GS.materials():
		var it: ItemData = DB.items[m]
		opts.append({"label": "%s〔%s〕×%d" % [it.name, DB.ESSENCE_CN[it.essence], GS.count(m)], "cb": _stitch_pick_b.bind(m)})
	opts.append({"label": "↩ 返回", "cb": open_stitch.bind(_stitch_back)})
	show_menu("拼合：选择第一份素材", opts)


func _stitch_pick_b(a: String) -> void:
	_stitch_first = a
	var ea: String = DB.items[a].essence
	var opts: Array = []
	for m in GS.materials():
		var it: ItemData = DB.items[m]
		var left := GS.count(m) - (1 if m == a else 0)
		var prod: String = DB.recipe_for(ea, it.essence)
		var pname := _product_name(prod)
		opts.append({"label": "%s〔%s〕→ %s" % [it.name, DB.ESSENCE_CN[it.essence], pname], "disabled": left <= 0,
			"cb": _stitch_do.bind(a, m), "hint": _product_hint(prod)})
	opts.append({"label": "↩ 返回", "cb": _stitch_pick_a})
	show_menu("拼合：%s + ？" % DB.items[a].name, opts)


func _product_name(p: String) -> String:
	if DB.items.has(p):
		return DB.items[p].name
	var e := DB.eq(p)
	return e.name if e != null else p


func _product_hint(p: String) -> String:
	if DB.items.has(p):
		return DB.items[p].effect
	var e := DB.eq(p)
	return "缝合核心：%s %s" % [e.trait_name, e.trait_desc] if e != null else ""


func _stitch_do(a: String, b: String) -> void:
	var prod: String = DB.recipe_for(DB.items[a].essence, DB.items[b].essence)
	GS.remove_item(a)
	GS.remove_item(b)
	write(Col.c("你把%s和%s按在一起，穿针。缝线自己收紧了。" % [DB.items[a].name, DB.items[b].name], Col.DARK))
	if DB.items.has(prod):
		gain_item(prod)
	else:
		GS.bag.append(prod)
		write(Col.c("获得缝合核心 ", Col.LOOT) + equip_text(DB.eq(prod)))
		write(Col.c("（在营地【整理装备】中为自己装入【缝合核心】槽）", Col.SYS))
	if prod == "embryo":
		GS.add_corruption(3)
		write(Col.c("胚胎在你掌心里翻了个身。它在听。（浸染+3）", Col.DARK))
	check_alienation()
	refresh()
	open_stitch(_stitch_back)


func _fuse_pick_weapon() -> void:
	var opts: Array = []
	var cands: Array = []
	for c in GS.party:
		if c.equip["main"] != "":
			cands.append([c.id, c.equip["main"]])
	for eid in GS.bag:
		var e := DB.eq(eid)
		if e != null and e.slot == "main":
			cands.append(["bag", eid])
	for cd in cands:
		var e := DB.eq(cd[1])
		var who: String = "背包" if cd[0] == "bag" else GS.get_member(cd[0]).name
		var full := e.fusions.size() >= 2
		opts.append({"label": "%s（%s）%s" % [e.name, who, " 已达融合上限" if full else ""], "disabled": full,
			"cb": _fuse_pick_dir.bind(cd[0], cd[1]), "hint": e.stat_text()})
	opts.append({"label": "↩ 返回", "cb": open_stitch.bind(_stitch_back)})
	show_menu("融合：选择武器（每把至多两次）", opts)


func _fuse_pick_dir(owner: String, eid: String) -> void:
	var e := DB.eq(eid)
	write(equip_text(e))
	var opts: Array = []
	for d in ["F", "I", "M"]:
		var fd: Dictionary = DB.FUSION_DIRS[d]
		var reason := ""
		if _fuse_materials(fd.essences).is_empty():
			reason = "需要〔%s〕素材" % "/".join(fd.essences.map(func(x): return DB.ESSENCE_CN[x]))
		elif GS.gold < int(fd.gold):
			reason = "金币不足"
		var cost := "素材×1" + (" + %d金" % fd.gold if int(fd.gold) > 0 else "") + (" 浸染+%d" % fd.corrupt if int(fd.corrupt) > 0 else "")
		opts.append({"label": "%s → %s（%s）%s" % [fd.cn, DB.eq(eid + "~" + d).name, cost, (" " + reason) if reason != "" else ""],
			"disabled": reason != "", "cb": _fuse_pick_material.bind(owner, eid, d), "hint": fd.desc})
	opts.append({"label": "↩ 返回", "cb": _fuse_pick_weapon})
	show_menu("融合方向：%s" % e.name, opts)


## 可用于该方向的全部素材；仍被异类渴求的信物排在最后
func _fuse_materials(ess: Array) -> Array:
	var plain: Array = []
	var wanted: Array = []
	for m in GS.materials():
		if DB.items[m].essence in ess:
			if _wanted_by(m) == "":
				plain.append(m)
			else:
				wanted.append(m)
	return plain + wanted


## 该物品是否为尚未收服（且未永失）的异类所渴求：返回她的名字，否则 ""
func _wanted_by(item_id: String) -> String:
	for ab in DB.aberrants.keys():
		if DB.aberrants[ab].offering == item_id and not GS.captured.has(ab) and not GS.lost.has(ab):
			return DB.aberrants[ab].name
	return ""


func _fuse_pick_material(owner: String, eid: String, d: String) -> void:
	var opts: Array = []
	for m in _fuse_materials(DB.FUSION_DIRS[d].essences):
		var it: ItemData = DB.items[m]
		var who := _wanted_by(m)
		opts.append({"label": "%s〔%s〕×%d%s" % [it.name, DB.ESSENCE_CN[it.essence], GS.count(m), "（%s的信物）" % who if who != "" else ""],
			"cb": _fuse_do.bind(owner, eid, d, m),
			"hint": "收服%s需要它，用掉后要重新收集" % who if who != "" else it.description})
	opts.append({"label": "↩ 返回", "cb": _fuse_pick_dir.bind(owner, eid)})
	show_menu("融合·%s：选择消耗的素材" % DB.FUSION_DIRS[d].cn, opts)


func _fuse_do(owner: String, eid: String, d: String, mat: String) -> void:
	var fd: Dictionary = DB.FUSION_DIRS[d]
	GS.remove_item(mat)
	GS.gold -= int(fd.gold)
	var nid := eid + "~" + d
	if owner == "bag":
		GS.bag.erase(eid)
		GS.bag.append(nid)
	else:
		GS.get_member(owner).equip["main"] = nid
	if int(fd.corrupt) > 0:
		GS.add_corruption(int(fd.corrupt))
	write(Col.c("%s 被拆开又缝合，吞下了%s。" % [DB.eq(eid).name, DB.items[mat].name], Col.DARK))
	write(Col.c("获得 ", Col.LOOT) + equip_text(DB.eq(nid)))
	if d == "M":
		write(Col.c("刀身上浮起了活体的纹路，在你掌心里搏动。（浸染+%d）" % fd.corrupt, Col.DARK))
		for c in GS.all_companions():
			if randf() < 0.5:
				GS.change_trust(c, -1)
				write(Col.c("%s 别开了脸。（信赖-1）" % c.name, Col.RESIST))
	check_alienation()
	refresh()
	open_stitch(_stitch_back)


# ================================================================ 浸染图鉴（隐藏）
func open_codex(back: Callable) -> void:
	var opts: Array = []
	for ab in ["violet", "selena", "margaret", "aurora"]:
		var a: AberrantData = DB.aberrants[ab]
		var st: String = GS.codex.get(ab, "")
		var tag: String = {"": "？？？", "seen": "已目击", "captured": "已收服", "lost": "已永失"}[st]
		opts.append({"label": "%s · %s（%s）" % [a.title, a.name if st != "" else "？？？", tag], "disabled": st == "" and not GS.awakened(),
			"cb": open_codex_entry.bind(ab, back)})
	opts.append({"label": "关闭图鉴", "cb": _close_codex.bind(back)})
	show_menu("浸染图鉴", opts)


func open_codex_entry(ab: String, back: Callable) -> void:
	var a: AberrantData = DB.aberrants[ab]
	var st: String = GS.codex.get(ab, "seen")
	main_area.visible = false
	codex_area.visible = true
	portrait.show_for(a, st)
	var t := "[b]%s[/b]\n%s\n\n" % [Col.c("%s · %s" % [a.title, a.name], Col.PLACE), Col.c("坐标 (%d,%d)　状态：%s" % [a.cell.x, a.cell.y,
		{"seen": "已目击", "captured": "已收服", "lost": "已永失"}.get(st, "未知")], Col.SYS)]
	t += Col.c("【立绘】", Col.WEAK) + "\n" + a.visual + "\n\n"
	t += Col.c("【生前】", Col.WEAK) + "\n" + a.backstory + "\n\n"
	t += Col.c("【渴求之物】", Col.WEAK) + DB.items[a.offering].name + "\n"
	t += Col.c("【异类协同】", Col.WEAK) + "%s：%s\n" % [a.coop_name, a.coop_desc]
	if st == "captured":
		t += "\n" + Col.c(a.capture_text, Col.DARK)
	elif st == "lost":
		t += "\n" + Col.c(a.lost_text, Col.DMG)
	codex_text.text = t
	var opts: Array = []
	for other in ["violet", "selena", "margaret", "aurora"]:
		if other != ab and GS.codex.has(other):
			opts.append({"label": "→ " + DB.aberrants[other].name, "cb": open_codex_entry.bind(other, back)})
	opts.append({"label": "关闭图鉴", "cb": _close_codex.bind(back)})
	show_menu("浸染图鉴 · %s" % a.name, opts)


func _close_codex(back: Callable) -> void:
	codex_area.visible = false
	main_area.visible = true
	if back.is_valid():
		back.call()
	else:
		resume_explore()


## 人类同伴的 3 阶段疏离（时间逆转后）
func check_alienation() -> void:
	var stage := GS.alienation_stage()
	var shown := int(GS.flags.get("alien_shown", 0))
	if stage <= shown:
		return
	GS.flags["alien_shown"] = stage
	var head := {1: "【疏离 · 阶段一：困惑与试探】", 2: "【疏离 · 阶段二：戒备与隔阂】", 3: "【疏离 · 阶段三：彻底决裂】"}
	write(Col.c(head[stage], Col.DARK))
	var comps := GS.all_companions()
	if comps.is_empty():
		write(Col.c("身边没有人类会注意到你的变化了。只有她们。", Col.DARK))
		return
	for c in comps:
		write(Col.c("%s：“%s”" % [c.name, c.member.line("alien%d" % mini(stage, 2))], Col.TALK))
	if stage >= 3:
		write(Col.c("他们看你的眼神，像在看“异端怪物之主”。在沉没祭坛门前（东侧回廊尽头），一切会有个了断。", Col.DARK))


# ================================================================ 战斗
func start_battle(ids: Array, opts: Dictionary, on_win: Callable, on_flee: Callable) -> void:
	battle = Battle.new()
	battle.log_fn = write
	battle.setup(ids, GS.party, opts)
	battle_on_win = on_win
	battle_on_flee = on_flee
	GS.steps_since_battle = 0
	mode = "battle"
	write_title("遭遇")
	write("敌人：" + "、".join(battle.enemies.map(func(e): return Col.c(e.name, Col.ENEMY) + Col.c("〔%s〕" % e.monster.tag_label, Col.RESIST))))
	for e in battle.enemies:
		if not GS.bestiary.has(e.id):
			GS.bestiary[e.id] = true
			write(Col.c("[i]%s[/i]" % e.monster.description, Col.RESIST))
	if opts.get("ambush", false):
		write(Col.c("【伏击】敌人抢先出手！", Col.DMG))
		battle.resolve_round({}, true)
		if battle.outcome != "":
			_finish_battle()
			return
	_begin_round()


func _begin_round() -> void:
	refresh()
	if battle.outcome != "":
		_finish_battle()
		return
	if battle.boss_choice_pending:
		_boss_choice()
		return
	write("\n" + battle.status_line())
	battle_queue = battle.alive_party().filter(func(c): return not (c.has_status("stun") or c.has_status("swallowed")))
	battle_cmds = {}
	planned_items = {}
	cmd_index = 0
	if battle_queue.is_empty():
		_resolve()
		return
	_ask_command()


func _ask_command() -> void:
	var c: Combatant = battle_queue[cmd_index]
	var opts: Array = []
	var melee_ok := battle.can_melee(c)
	var atk_label := "攻击（%s·%s）" % [c.weapon_name(), DB.DMG_CN.get(c.attack_type(), "")]
	if not melee_ok:
		atk_label += " 后排无法近战"
	opts.append({"label": atk_label, "disabled": not melee_ok, "cb": _pick_enemy.bind(c, c.is_ranged(), _cmd_attack.bind(c)),
		"hint": "近战只能打击敌方前排；远程可跨排"})
	opts.append({"label": "防御 / 架势", "cb": _set_cmd.bind(c, {"type": "defend"}), "hint": "本回合减伤一半；前排防御时吸引仇恨"})
	opts.append({"label": "技能 / 咒文", "disabled": c.skill_list().is_empty(), "cb": _pick_skill.bind(c)})
	opts.append({"label": "使用道具", "cb": _pick_item.bind(c)})
	if cmd_index == 0:
		if battle.flee_allowed:
			opts.append({"label": "全队撤退（%d%%）" % battle.flee_chance(), "cb": _do_flee, "hint": "失败则本回合只能挨打"})
		else:
			opts.append({"label": "撤退（无法撤退）", "disabled": true})
	opts.append({"label": "查看敌情", "cb": _inspect_enemies})
	if cmd_index > 0:
		opts.append({"label": "↩ 重选上一人", "cb": _undo_cmd})
	var rn := ["前排", "中排", "后排"]
	show_menu("【%s·%s】的行动  HP %d/%d  法术位/体力 %d" % [rn[c.row], c.name, c.hp, c.max_hp(), c.sp], opts)


func _cmd_attack(t: Combatant, c: Combatant) -> void:
	_set_cmd(c, {"type": "attack", "target": t})


func _pick_enemy(c: Combatant, ranged: bool, cb: Callable) -> void:
	var targets: Array = battle.valid_targets(c, ranged)
	if targets.size() == 1:
		cb.call(targets[0])
		return
	var opts: Array = []
	for t in targets:
		opts.append({"label": "%s %d/%d %s%s" % [t.name, t.hp, t.hp_cap, "后排" if t.row == 1 else "前排", t.status_text()],
			"cb": cb.bind(t), "hint": "%s〔%s〕%s" % [t.name, t.monster.tag_label, t.monster.mechanic]})
	opts.append({"label": "↩ 返回", "cb": _ask_command})
	show_menu("选择目标", opts)


func _pick_ally(cb: Callable) -> void:
	var opts: Array = []
	for t in battle.alive_party():
		opts.append({"label": "%s HP %d/%d %s" % [t.name, t.hp, t.max_hp(), t.status_text()], "cb": cb.bind(t)})
	opts.append({"label": "↩ 返回", "cb": _ask_command})
	show_menu("选择队友", opts)


func _pick_any(c: Combatant, cb: Callable) -> void:
	var opts: Array = []
	for t in battle.alive_enemies():
		opts.append({"label": "敌·%s %d/%d" % [t.name, t.hp, t.hp_cap], "cb": cb.bind(t)})
	for t in battle.alive_party():
		opts.append({"label": "友·%s（净化）" % t.name, "cb": cb.bind(t)})
	opts.append({"label": "↩ 返回", "cb": _ask_command})
	show_menu("选择目标（敌人：投掷 / 队友：净化）", opts)


func _pick_skill(c: Combatant) -> void:
	var opts: Array = []
	for sid in c.skill_list():
		var sk: Dictionary = DB.skills[sid]
		var reason := ""
		if c.sp < int(sk.cost):
			reason = "法术位不足"
		elif sk.spell and c.has_status("silence"):
			reason = "沉默中"
		elif sid == "aimed" and not c.is_ranged():
			reason = "需远程武器"
		elif sk.target == "enemy_melee" and not battle.can_melee(c):
			reason = "后排无法近战"
		var label := "%s（%d）" % [sk.name, sk.cost]
		if reason != "":
			label += " " + reason
		var cb: Callable
		match sk.target:
			"enemy_melee":
				cb = _pick_enemy.bind(c, c.is_ranged(), _cmd_skill.bind(sid, c))
			"enemy_any":
				cb = _pick_enemy.bind(c, true, _cmd_skill.bind(sid, c))
			"ally":
				cb = _pick_ally.bind(_cmd_skill.bind(sid, c))
			_:
				cb = _set_cmd.bind(c, {"type": "skill", "skill": sid, "target": null})
		opts.append({"label": label, "disabled": reason != "", "cb": cb, "hint": sk.desc})
	opts.append({"label": "↩ 返回", "cb": _ask_command})
	show_menu("%s 的技能 / 咒文（法术位/体力 %d）" % [c.name, c.sp], opts)


func _cmd_skill(t: Combatant, sid: String, c: Combatant) -> void:
	_set_cmd(c, {"type": "skill", "skill": sid, "target": t})


func _pick_item(c: Combatant) -> void:
	var opts: Array = []
	for k in GS.inventory.keys():
		var it: ItemData = DB.items.get(k)
		if it == null or not it.battle_use:
			continue
		var left := GS.count(k) - int(planned_items.get(k, 0))
		var cb: Callable
		match it.target:
			"ally":
				cb = _pick_ally.bind(_cmd_item.bind(k, c))
			"enemy":
				cb = _pick_enemy.bind(c, true, _cmd_item.bind(k, c))
			_:
				cb = _pick_any.bind(c, _cmd_item.bind(k, c))
		opts.append({"label": "%s ×%d" % [it.name, left], "disabled": left <= 0, "cb": cb, "hint": it.effect})
	if opts.is_empty():
		write(Col.c("背包里没有可在战斗中使用的道具。", Col.RESIST))
	opts.append({"label": "↩ 返回", "cb": _ask_command})
	show_menu("%s 使用道具" % c.name, opts)


func _cmd_item(t: Combatant, iid: String, c: Combatant) -> void:
	_set_cmd(c, {"type": "item", "item": iid, "target": t})


func _set_cmd(c: Combatant, cmd: Dictionary) -> void:
	battle_cmds[c] = cmd
	if cmd.get("type", "") == "item":
		planned_items[cmd.item] = int(planned_items.get(cmd.item, 0)) + 1
	_psych_command_hint(c, cmd)
	cmd_index += 1
	if cmd_index >= battle_queue.size():
		_resolve()
	else:
		_ask_command()


## 下达命令时的即时台词（强迫加雷斯砍灵体等）
func _psych_command_hint(c: Combatant, cmd: Dictionary) -> void:
	if cmd.get("type", "") != "attack" or cmd.get("target") == null:
		return
	var t: Combatant = cmd.target
	if c.id == "gareth" and t.is_spiritual() and not c.has_trait("resonance") and not c.has_trait("dual_realm"):
		write(Col.c("加雷斯咬着牙：“又是这种东西……”", Col.TALK))


func _undo_cmd() -> void:
	cmd_index -= 1
	var c: Combatant = battle_queue[cmd_index]
	var old: Dictionary = battle_cmds.get(c, {})
	if old.get("type", "") == "item":
		planned_items[old.item] = int(planned_items.get(old.item, 1)) - 1
	battle_cmds.erase(c)
	_ask_command()


func _inspect_enemies() -> void:
	write_title("敌情")
	for e in battle.alive_enemies():
		var tags: Array = e.tags().map(func(t): return DB.TAG_CN.get(t, t))
		write("%s〔%s〕 HP %d/%d 攻%d 防%d 敏%d %s\n    %s\n    %s" % [Col.c(e.name, Col.ENEMY), "/".join(tags), e.hp, e.hp_cap,
			e.atk(), e.defense(), e.agi(), Col.c(e.status_text(), Col.WEAK), Col.c("[i]" + e.monster.description + "[/i]", Col.RESIST),
			Col.c("机制：" + e.monster.mechanic, Col.SYS)])
	write(Col.c("形体克制：硬壳←钝击；实体/软体←穿刺弓箭；软体←火焰；灵体←暖焰/圣言/灵光（刀剑箭矢穿体而过）。", Col.SYS))
	_ask_command()


func _do_flee() -> void:
	if battle.try_flee():
		_finish_battle()
		return
	battle.resolve_round({}, true)
	_after_round()


func _resolve() -> void:
	battle.resolve_round(battle_cmds)
	_after_round()


func _after_round() -> void:
	refresh()
	if battle.outcome != "":
		_finish_battle()
	else:
		_begin_round()


func _boss_choice() -> void:
	write(Col.c("看守者踉跄跪地，胸腔里的裂纹古钟开始疯狂震颤——没有钟舌的钟，正要发出撕裂一切的回响。", Col.DMG))
	write(Col.c("你怀中的【完整安魂钟舌】烫得像一块炭。", Col.WEAK))
	var helper: Combatant = null
	for c in GS.companions():
		if c.alive() and c.trust >= 3 and not c.corrupted:
			helper = c
			break
	if helper != null:
		write(Col.c("%s 看懂了你的眼神：“去吧——我替你挡住那把剑！”" % helper.name, Col.TALK))
	else:
		write(Col.c("断剑的气浪封住了古钟前的每一寸地面。一个人冲不过去——你需要一个足够信任你、肯替你挡刀的同伴。", Col.RESIST))
	show_menu("钟在等待", [
		{"label": "冲上前，将完整安魂钟舌嵌回古钟" + ("" if helper != null else "（需要信赖≥3的人类同伴在队）"),
			"disabled": helper == null, "cb": _boss_pacify},
		{"label": "握紧武器，继续战斗", "cb": _boss_continue},
	])


func _boss_pacify() -> void:
	battle.boss_choice_pending = false
	GS.remove_item("tongue")
	show_ending("true")


func _boss_continue() -> void:
	battle.boss_choice_pending = false
	for e in battle.enemies:
		if e.monster.is_boss:
			battle.enter_phase2(e)
	_begin_round()


func _finish_battle() -> void:
	var b := battle
	match b.outcome:
		"win":
			GS.battles_won += 1
			write_title("战斗结束")
			var loot := b.roll_loot()
			var g: int = loot.gold
			if GS.flags.get("vera_split", false) and GS.in_party("vera") and g > 0:
				var cut := int(g / 3)
				g -= cut
				write(Col.c("薇拉按约定分走了 %d 枚金币，仔细记在一张小纸片上。" % cut, Col.TALK))
			gain_gold(g)
			for iid in loot.items:
				gain_item(iid)
			write(Col.c("获得经验 %d。" % loot.xp, Col.SYS))
			for m in GS.add_xp(loot.xp):
				write(Col.c(m, Col.WEAK))
			var total := 0
			var cap := 0
			for c in GS.party:
				if not c.alive():
					c.hp = 1
					if c.id != "hero":
						GS.change_strain(c, 1)
					write(Col.c("%s 被拖了起来，勉强站稳。（HP 1）" % c.name, Col.RESIST))
				total += c.hp
				cap += c.max_hp()
				c.reset_battle_state()
			if total * 2 < cap:
				GS.flags["hard_fight"] = true
			if b.madness_used:
				GS.add_corruption(1)
				write(Col.c("浸染的武器喝饱了血。（浸染+1）", Col.DARK))
			check_breakdowns()
			check_alienation()
			battle = null
			mode = "explore"
			_after(battle_on_win)
		"fled":
			for c in GS.party:
				c.reset_battle_state()
			battle = null
			mode = "explore"
			step_back()
			_after(battle_on_flee)
		"lose":
			battle = null
			game_over()


# ================================================================ 结局 / 失败
const ENDINGS := {
	"true": ["隐藏真结局 · 钟声止息",
		"你冲进断剑的气浪里，把钟舌按进了那口裂纹古钟。\n\n——叮。\n\n不是轰鸣，不是丧钟。是一声干净的、清晨的钟响，迟到了三百年。\n看守者的断剑从手中滑落。它胸腔里的灰烬核心慢慢冷却，变成了一块普通的炭。铁甲之下传来一个苍老而疲惫的声音：\n“……谢谢。仪式……结束了。”\n它把一枚青铜纹章放在你掌心——【主教密道纹章】，上面刻着向下的阶梯与一盏未熄的灯。\n“修道院……在更深处。那里的钟……还在响。”\n\n[i]第二章《沉没修道院》已开启。[/i]"],
	"oath": ["延续远征结局 · 未竟之誓",
		"加雷斯在看守者的残骸旁站了很久，然后把那枚染盐的家徽吊坠系回了剑柄上。\n“地下暗河往东流。兄长的防线就在下游。”他没有回头，“我不回地面了。你呢？”\n你看了一眼西边——井口的天光，火盆的余温。然后你跟上了他的脚步。\n暗河的水声吞没了你们的足音。在更深的黑暗里，有一面盾牌上画着和吊坠一样的家徽，正在等待一个迟到的人。"],
	"ash": ["暗黑宿命结局 · 灰烬新主",
		"你掌心的灰烬烙印在发烫。你把手按在那颗仍在跳动的灰烬核心上。\n它很暖。比任何一支蜡烛都暖。\n钟声从你的胸腔里响起。你听见了整座地下室的低语——每一具骸骨、每一个修女灵、每一个在盐层里沉睡的名字——它们都在等你的指令。\n地面上的人们后来说，沉没礼拜堂的钟又响了。只是这一次，敲钟的人再也没有上来。"],
	"ash_aileen": ["暗黑宿命结局 · 灰烬新主（艾琳）",
		"艾琳越过你，走向那颗灰烬核心。你伸手去拉她，抓住的只是一缕黑烟。\n“它说我做得很好。”她回过头，笑得很温柔，“去吧。我会让它们安静下来的——用我的方式。”\n她把手按进了古钟。钟声从她的身体里响起。\n你独自爬上了井口。身后，地下室里亮起了一片不会熄灭的、灰白色的烛光。"],
	"crown": ["特殊结局 · 非人之冠",
		"看守者倒下的时候，没有人类在场。\n\n薇尔莉特把盐纱披在你肩上。赛琳娜的菌丝从石缝里升起，织成一张王座。玛格丽特唱完了那首挽歌的最后一个音。奥萝拉把四分之一秒的停顿，还给了整座礼拜堂的钟。\n\n你坐了上去。\n\n古钟里的灰烬核心化成了一顶冠——盐、菌、弦、齿轮，四股缝在一起。你戴上它，听见地下室里所有的东西都安静了下来，在等你开口。\n\n地面上再也没有人记得那个下井的巡夜人。\n地下，异端怪物之主第一次觉得，自己不再孤独。"],
	"normal": ["常规撤离结局 · 灰烬微光",
		"圣徽钥匙插进井口闸门的瞬间，铁链开始转动。\n你们被一点一点拉向那缕灰白的天光。地下室里的钟声在脚下越来越远，越来越轻，最后只剩下风声。\n你活着出来了。手里握着圣徽钥匙，身后是还没有终结的安魂循环。\n也许有一天，会有人带着钟舌、带着誓言、或者带着别的什么再下去一次。\n但不是今天。今天，你只想看看太阳。"],
}


func show_ending(id: String) -> void:
	mode = "ending"
	battle = null
	if id == "true" and not GS.has_item("emblem"):
		GS.add_item("emblem")
	var e: Array = ENDINGS[id]
	write_title("结局：" + e[0])
	write(Col.c(e[1], Col.PLACE))
	var notes: Array = []
	if GS.flags.get("gareth_left", false):
		notes.append("加雷斯曾怒斥离队，独自退回火盆旁。")
	if GS.flags.get("vera_fled", false):
		notes.append("薇拉顺走了一半的金币，独自消失在黑暗里。")
	if GS.flags.get("aileen_left", false):
		notes.append("艾琳曾在火盆边沉默了很久。")
	if not notes.is_empty():
		write("\n" + Col.c("【高压反水变体】" + " ".join(notes), Col.DMG))
	write("\n" + Col.c("—— 巡夜记录 ——", Col.SYS))
	write("步数 %d ｜ 胜利战斗 %d ｜ 等级 Lv.%d ｜ 金币 %d" % [GS.steps, GS.battles_won, GS.level, GS.gold])
	for c in GS.all_companions():
		write("%s：信赖 %s（%d） 心绪 %s（%d）" % [c.name, GS.trust_word(c.trust), c.trust, GS.strain_word(c.strain, c.corrupted), c.strain])
	var found: Array = []
	for tk in ["tongue", "pendant", "brand", "manuscript", "emblem"]:
		if GS.has_item(tk):
			found.append(DB.items[tk].name)
	write("信物：" + ("、".join(found) if not found.is_empty() else "无"))
	if GS.awakened():
		write("浸染 %d ｜ 收服异类 %d/4 ｜ 永失 %d" % [GS.corruption, GS.captured_count(), GS.lost.size()])
	GS.record_ending(id)
	var menu: Array = []
	if not GS.awakened():
		write("\n" + Col.c("……但有一样东西跟着你出来了。\n看守者的残骸里，你捡到过一只没有眼睑的眼——【浸染之瞳 · 残缺神谕之眼】。它在你的口袋里，一直看着你。", Col.DARK))
		menu.append({"label": "触碰【浸染之瞳】（时间逆转 · 开启二周目）", "cb": _start_loop2,
			"hint": "保留等级；回到入口，觉醒隐藏职业【畸变缝合师】"})
	write(Col.c("\n已达成结局：%s" % "、".join(GS.endings_seen.keys().filter(func(x): return ENDINGS.has(x)).map(func(x): return ENDINGS[x][0])), Col.SYS))
	write(Col.c("感谢游玩《沉没礼拜堂地下室》V3 Demo。", Col.SYS))
	refresh()
	menu.append({"label": "打开浸染图鉴", "cb": open_codex.bind(show_ending.bind(id)), "disabled": not GS.awakened()})
	menu.append({"label": "重新开始", "cb": new_game})
	menu.append({"label": "返回标题", "cb": show_title})
	show_menu("Demo 结束", menu)


func _start_loop2() -> void:
	GS.time_reverse()
	battle = null
	clear_log()
	mode = "explore"
	refresh()
	story.run("reversal")


func game_over() -> void:
	mode = "gameover"
	write_title("你的灯熄灭了")
	write(Col.c("盐霜慢慢爬上你的睫毛。远处，钟声又响了一下。\n也许三百年后，会有另一个巡夜人在这里找到你，掰开你攥紧的手。", Col.DMG))
	refresh()
	show_menu("全灭", [
		{"label": "读取存档", "disabled": not GS.has_save(), "cb": load_game},
		{"label": "重新开始", "cb": new_game},
		{"label": "返回标题", "cb": show_title},
	])


# ================================================================ 冒烟测试（--smoke）
var _smoke_stats := {}


func _run_smoke() -> void:
	print("[smoke] start")
	GS.endings_path = "user://smoke_endings.json"   # 不污染玩家的结局记录
	DirAccess.remove_absolute(GS.endings_path)
	GS.load_endings()
	var total_presses := 0
	for run_i in 24:
		GS.new_game()
		if run_i % 2 == 1:
			GS.level = 6
			for c in GS.party:
				c.hp = c.max_hp()
		battle = null
		clear_log()
		if run_i % 3 == 2:
			GS.level = 5
			GS.time_reverse()
			for m in ["salt_crystal", "humus_thread", "gear", "cap", "tendon", "sound_thread", "whisper_bone"]:
				GS.add_item(m, 2)
			GS.add_item("candle", 1)
			story.run("reversal")
		else:
			story.run("intro")
		var presses := 0
		while presses < 2500 and mode != "ending":
			if mode == "title" or mode == "gameover":
				break
			if current_buttons.is_empty():
				print("[smoke] no buttons in mode ", mode)
				break
			var b: Button = current_buttons.pick_random()
			# 偏向移动与战斗推进，避免在菜单里打转
			if mode == "explore" and randf() < 0.7:
				var moves := current_buttons.filter(func(x): return x.text.contains("北") or x.text.contains("南") or x.text.contains("东") or x.text.contains("西"))
				if not moves.is_empty():
					b = moves.pick_random()
			if mode == "camp" and randf() < 0.5:
				b = current_buttons[current_buttons.size() - 1]
			var key: String = mode + ":" + b.text.substr(0, 6)
			_smoke_stats[key] = int(_smoke_stats.get(key, 0)) + 1
			b.pressed.emit()
			presses += 1
		total_presses += presses
		print("[smoke] run %d: mode=%s presses=%d pos=%s lv=%d won=%d party=%s flags=%d" % [run_i, mode, presses, GS.pos, GS.level,
			GS.battles_won, GS.party.map(func(c): return c.name), GS.flags.size()])
	# 存读档
	GS.new_game()
	GS.add_item("candle", 2)
	GS.bag.append("lantern")
	print("[smoke] save ok: ", GS.save_game(), " load ok: ", GS.load_game(), " candle=", GS.count("candle"))
	# 直接测试 Boss 两种分支
	for with_tongue in [true, false]:
		GS.new_game()
		GS.level = 8
		GS.party[0].hp = GS.party[0].max_hp()
		if with_tongue:
			GS.add_item("tongue")
		story.run("boss")
		var guard := 0
		while mode != "ending" and mode != "gameover" and mode != "explore" and guard < 3000:
			var b2: Button = current_buttons[0]
			b2.pressed.emit()
			guard += 1
		print("[smoke] boss tongue=%s -> mode=%s presses=%d" % [with_tongue, mode, guard])
	_smoke_events()
	print("[smoke] total presses=", total_presses)
	print("[smoke] done")
	get_tree().quit()


func _smoke_setup_full() -> void:
	GS.new_game()
	GS.level = 8
	GS.gold = 100
	for mid in ["gareth", "vera"]:
		var c := Combatant.from_member(DB.members[mid])
		c.trust = 4
		GS.party.append(c)
	var a := Combatant.from_member(DB.members["aileen"])
	a.strain = 6
	GS.reserve.append(a)
	GS.set_rows()
	for c in GS.party + GS.reserve:
		c.hp = c.max_hp()
		c.sp = c.max_sp()
	for it in ["herb", "bandage", "oil", "holy_water", "candle", "holy_book", "scroll", "key_brass", "manuscript", "brand", "pendant"]:
		GS.add_item(it, 3)
	for e in ["lantern", "dagger_rusty", "chain", "bell_silver"]:
		GS.bag.append(e)


func _smoke_drive(limit: int = 1500) -> int:
	var n := 0
	while n < limit and mode in ["battle", "event"] and not current_buttons.is_empty():
		current_buttons[0].pressed.emit()
		n += 1
	return n


func _smoke_events() -> void:
	for id in DB.events.keys():
		var ev: StoryEventData = DB.events[id]
		for ch in ev.choices:
			_smoke_setup_full()
			if id in ["aileen", "confessional", "black_altar"]:
				var a: Combatant = GS.reserve.pop_back()
				GS.party[2] = a
				GS.set_rows()
				if id == "confessional":
					a.strain = 0
				if id == "black_altar":
					a.corrupted = true
			battle = null
			story.run(id)
			story._choose(id, ch.id)
			var n := _smoke_drive()
			print("[smoke-ev] %s:%s -> mode=%s presses=%d" % [id, ch.id, mode, n])
	# 营地全部功能
	_smoke_setup_full()
	open_camp()
	for i in 40:
		if current_buttons.is_empty():
			break
		var b: Button = current_buttons.pick_random()
		if b.text.contains("井口") or b.text.contains("读取"):
			continue
		b.pressed.emit()
	print("[smoke-ev] camp fuzz -> mode=%s" % mode)
	# 崩溃/反水
	_smoke_setup_full()
	GS.party[1].trust = -6
	GS.party[2].strain = 10
	check_breakdowns()
	print("[smoke-ev] breakdowns party=%s reserve=%s gold=%d" % [GS.party.map(func(c): return c.name), GS.reserve.map(func(c): return c.name), GS.gold])
	for eid in ENDINGS.keys():
		show_ending(eid)
	print("[smoke-ev] endings ok")
	_smoke_loop2()


func _smoke_loop2_setup() -> void:
	_smoke_setup_full()
	GS.time_reverse()
	GS.gold = 200
	for mid in ["gareth", "vera"]:
		var c := Combatant.from_member(DB.members[mid])
		c.trust = 4
		GS.party.append(c)
	GS.set_rows()
	for it in ["candle", "cap", "lute", "gear", "oil", "salt_crystal", "humus_thread", "spore_sac", "gear", "tendon", "blood_sac",
			"sound_thread", "score_page", "river_moss", "whisper_bone", "armor_shard", "ash_shard", "black_tear"]:
		GS.add_item(it, 3)
	GS.bag.append("bell_silver")
	for c in GS.party:
		c.hp = c.max_hp()


func _smoke_loop2() -> void:
	# 1. 四位异类：正确 / 错误 / 暴力
	for ab in ["violet", "selena", "margaret", "aurora"]:
		for path in ["right", "wrong", "violent"]:
			_smoke_loop2_setup()
			if ab == "margaret":
				GS.hero().equip["relic"] = "bell_silver"
			battle = null
			story.run_entity(ab)
			var a: AberrantData = DB.aberrants[ab]
			match path:
				"right":
					story._entity_reply(ab, true, a.right_reply)
				"wrong":
					story._entity_reply(ab, false, a.wrong_replies[0])
				"violent":
					story._entity_violent(ab)
			var n := _smoke_drive()
			print("[smoke-l2] %s:%s -> mode=%s cap=%s lost=%s corr=%d presses=%d" % [ab, path, mode, GS.captured.keys(), GS.lost.keys(), GS.corruption, n])
	# 2. 缝合台随机操作
	_smoke_loop2_setup()
	open_stitch(Callable(self, "resume_explore"))
	for i in 300:
		if current_buttons.is_empty():
			break
		var b: Button = current_buttons.pick_random()
		if not (prompt_label.text.contains("缝合") or prompt_label.text.contains("拼合") or prompt_label.text.contains("融合")):
			open_stitch(Callable(self, "resume_explore"))
			continue
		b.pressed.emit()
	print("[smoke-l2] stitch fuzz main=%s bag=%s corr=%d items=%d" % [GS.hero().equip["main"], GS.bag, GS.corruption, GS.inventory.size()])
	# 2b. 融合素材手选：齿轮标为信物且排在最后，只消耗所选素材
	_smoke_loop2_setup()
	var fm := _fuse_materials(DB.FUSION_DIRS["F"].essences)
	var gear_n := GS.count("gear")
	open_stitch(Callable(self, "resume_explore"))
	_fuse_pick_dir("hero", GS.hero().equip["main"])
	current_buttons[0].pressed.emit()
	var labels: Array = current_buttons.map(func(x): return x.text)
	current_buttons[0].pressed.emit()
	print("[smoke-l2] fuse pick ok=%s used=%s menu=%s" % [fm.back() == "gear" and GS.count("gear") == gear_n and GS.count(fm[0]) == 2
		and GS.hero().equip["main"] == "scalpel~F", fm[0], labels])
	# 3. 拼合品全部在战斗中使用一遍
	_smoke_loop2_setup()
	for id in DB.items.keys():
		if DB.items[id].kind == "mashup":
			GS.add_item(id, 1)
	start_battle(["drifter", "crawler", "echo"], {"no_flee": true}, Callable(), Callable())
	var used := 0
	for id in DB.items.keys():
		if DB.items[id].kind != "mashup" or battle == null or battle.outcome != "":
			continue
		battle._use_mashup(GS.hero(), DB.items[id], battle.alive_enemies()[0] if not battle.alive_enemies().is_empty() else null)
		battle._summons_act()
		used += 1
	print("[smoke-l2] mashups used=%d outcome=%s summons=%d" % [used, battle.outcome if battle != null else "-", battle.summons.size() if battle != null else 0])
	battle = null
	# 4. 全收服 + 决裂 + Boss 自动协同 + 非人之冠
	_smoke_loop2_setup()
	GS.level = 9
	for ab in ["violet", "selena", "margaret", "aurora"]:
		GS.captured[ab] = true
		GS.codex[ab] = "captured"
	GS.corruption = 80
	check_alienation()
	print("[smoke-l2] stage=%d event at T=%s" % [GS.alienation_stage(), story.cell_event(Vector2i(10, 6))])
	story.run("parting")
	_smoke_drive()
	print("[smoke-l2] after parting party=%s parted=%s" % [GS.party.map(func(c): return c.name), GS.flags.get("parted", false)])
	GS.hero().hp = GS.hero().max_hp()
	print("[smoke-l2] hero skills=%s hp=%d atk=%d" % [GS.hero().skill_list(), GS.hero().max_hp(), GS.hero().atk()])
	story.run("boss")
	var g := 0
	while mode == "event" or mode == "battle":
		if g > 3000 or current_buttons.is_empty():
			break
		var bb: Button = current_buttons[0]
		for x in current_buttons:
			if x.text.contains("非人之冠") or x.text.contains("冠"):
				bb = x
		bb.pressed.emit()
		g += 1
	print("[smoke-l2] boss loop2 -> mode=%s presses=%d endings=%s" % [mode, g, GS.endings_seen.keys()])
	# 5. 图鉴（含程序化立绘）
	open_codex(Callable(self, "resume_explore"))
	for ab in ["violet", "selena", "margaret", "aurora"]:
		open_codex_entry(ab, Callable(self, "resume_explore"))
	_close_codex(Callable(self, "resume_explore"))
	# 6. 存读档（二周目字段）
	print("[smoke-l2] save=%s load=%s loop=%d corr=%d cap=%s" % [GS.save_game(), GS.load_game(), GS.loop, GS.corruption, GS.captured.keys()])
	# 6b. 结局记录独立于存档：存档后新达成的结局，读旧档、重启后仍在
	GS.endings_seen = {}
	GS.record_ending("normal")
	GS.save_game()
	GS.record_ending("crown")
	GS.load_game()
	var after_load := GS.endings_seen.keys()
	GS.load_endings()
	print("[smoke-l2] endings persist ok=%s" % [after_load == ["normal", "crown"] and GS.endings_seen.keys() == after_load])
	# 7. 一周目结局 -> 时间逆转按钮
	GS.new_game()
	show_ending("normal")
	for b in current_buttons:
		if b.text.contains("浸染之瞳"):
			b.pressed.emit()
			break
	_smoke_drive()
	print("[smoke-l2] reversal -> mode=%s loop=%d hero_main=%s pos=%s" % [mode, GS.loop, GS.hero().equip["main"], GS.pos])


# ================================================================ 平衡模拟（--sim）
func _sim_party(level: int, members: Array, loop2: bool, captured: Array) -> void:
	GS.new_game()
	if loop2:
		GS.time_reverse()
		for ab in captured:
			GS.captured[ab] = true
	GS.level = level
	for mid in members:
		var c := Combatant.from_member(DB.members[mid])
		c.trust = 3
		GS.party.append(c)
	GS.set_rows()
	for c in GS.party:
		c.hp = c.max_hp()
		c.sp = c.max_sp()


func _sim_cmd(b: Battle, c: Combatant) -> Dictionary:
	var foes := b.alive_enemies()
	if foes.is_empty():
		return {}
	# 治疗
	var hurt: Combatant = null
	for p in b.alive_party():
		if p.hp * 10 < p.max_hp() * 4 and (hurt == null or p.hp < hurt.hp):
			hurt = p
	if hurt != null:
		if "mend" in c.skill_list() and c.sp >= 1 and not c.has_status("silence"):
			return {"type": "skill", "skill": "mend", "target": hurt}
		for it in ["bandage", "herb"]:
			if GS.count(it) > 0:
				return {"type": "item", "item": it, "target": hurt}
	# 协同
	for sid in c.skill_list():
		if sid.begins_with("co_") and not b.coop_used.has(sid.substr(3)):
			if sid == "co_violet" and b.round_num == 0:
				continue
			return {"type": "skill", "skill": sid, "target": foes[0]}
	var ranged := c.is_ranged()
	var targets := b.valid_targets(c, ranged)
	if not b.can_melee(c):
		targets = []
	# 选择对当前攻击方式最有效的目标
	var best: Combatant = null
	var bm := -1.0
	for t in targets:
		var m := b.form_mult(t, c.attack_type())
		if t.is_spiritual() and c.weapon_has("infused"):
			m = maxf(m, b.form_mult(t, "light") * 0.85)
		m += 0.002 * (t.hp_cap - t.hp)
		if m > bm:
			bm = m
			best = t
	var spirit_target: Combatant = null
	for t in foes:
		if t.is_spiritual():
			spirit_target = t
	if spirit_target != null and (best == null or bm < 0.7):
		for sid in ["warm_flame", "recite", "holy_word"]:
			if sid in c.skill_list() and c.sp >= int(DB.skills[sid].cost) and not c.has_status("silence"):
				return {"type": "skill", "skill": sid, "target": spirit_target}
		for it in ["candle", "holy_water", "holy_book"]:
			if GS.count(it) > 0:
				return {"type": "item", "item": it, "target": spirit_target}
	if best == null:
		return {"type": "defend"}
	for sid in ["dissect", "finisher", "cleave", "aimed"]:
		if sid in c.skill_list() and c.sp >= int(DB.skills[sid].cost):
			if sid == "finisher" and best.hp * 2 >= best.hp_cap:
				continue
			if sid == "dissect" and not best.has_tag("flesh"):
				continue
			return {"type": "skill", "skill": sid, "target": best}
	return {"type": "attack", "target": best}


func _sim_fight(ids: Array, items: Dictionary) -> Array:
	GS.inventory.clear()
	for k in items:
		GS.add_item(k, items[k])
	for c in GS.party:
		c.hp = c.max_hp()
		c.sp = c.max_sp()
	var b := Battle.new()
	b.setup(ids, GS.party, {"no_flee": true})
	var guard := 0
	while b.outcome == "" and guard < 60:
		if b.boss_choice_pending:
			b.boss_choice_pending = false
			for e in b.enemies:
				if e.monster.is_boss:
					b.enter_phase2(e)
		var cmds := {}
		for c in b.alive_party():
			cmds[c] = _sim_cmd(b, c)
		b.resolve_round(cmds)
		guard += 1
	var hp_left := 0.0
	var cap := 0.0
	for c in GS.party:
		hp_left += c.hp
		cap += c.max_hp()
	return [b.outcome == "win", b.round_num, hp_left / cap]


func _run_sim() -> void:
	var scen := [
		["L1 Lv2 hero+gareth vs mid_easy", 2, ["gareth"], false, [], "mid_easy", {"herb": 2}],
		["L1 Lv4 hero+gareth+vera vs mid", 4, ["gareth", "vera"], false, [], "mid", {"herb": 2, "bandage": 1, "candle": 1}],
		["L1 Lv6 full vs east", 6, ["gareth", "aileen"], false, [], "east", {"herb": 2, "bandage": 2, "candle": 1}],
		["L1 Lv6 full vs warden", 6, ["gareth", "vera"], false, [], ["warden", "drifter"], {"herb": 2, "bandage": 2}],
		["L1 Lv7 full vs boss", 7, ["gareth", "aileen"], false, [], ["boss"], {"herb": 3, "bandage": 2, "candle": 2, "holy_water": 2}],
		["L1 Lv8 full vs boss", 8, ["gareth", "vera"], false, [], ["boss"], {"herb": 3, "bandage": 3, "candle": 2, "holy_water": 2}],
		["L2 Lv6 hero solo vs mid", 6, [], true, [], "mid", {"herb": 2, "bandage": 1}],
		["L2 Lv7 hero+gareth+vera(1 cap) vs east", 7, ["gareth", "vera"], true, ["violet"], "east", {"herb": 2, "bandage": 2, "candle": 1}],
		["L2 Lv8 hero+2 humans(2 cap) vs boss", 8, ["gareth", "aileen"], true, ["violet", "aurora"], ["boss"], {"herb": 3, "bandage": 3, "candle": 2}],
		["L2 Lv8 solo(4 cap) vs boss", 8, [], true, ["violet", "selena", "margaret", "aurora"], ["boss"], {"herb": 3, "bandage": 3}],
		["L2 Lv9 solo(4 cap) vs boss", 9, [], true, ["violet", "selena", "margaret", "aurora"], ["boss"], {"herb": 3, "bandage": 3}],
		["L2 Lv8 solo(0 cap) vs boss", 8, [], true, [], ["boss"], {"herb": 3, "bandage": 3}],
	]
	for s in scen:
		var wins := 0
		var rounds := 0
		var hp := 0.0
		var n := 60
		for i in n:
			_sim_party(s[1], s[2], s[3], s[4])
			var ids: Array = s[5] if s[5] is Array else DB.ENCOUNTERS[s[5]].pick_random()
			var r := _sim_fight(ids, s[6])
			if r[0]:
				wins += 1
			rounds += r[1]
			hp += r[2]
		print("[sim] %-44s win %3d%%  rounds %.1f  hp_left %.0f%%" % [s[0], wins * 100 / n, rounds / float(n), hp * 100.0 / n])
	get_tree().quit()