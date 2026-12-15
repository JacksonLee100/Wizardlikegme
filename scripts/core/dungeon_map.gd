class_name DungeonMap
extends RefCounted
## 《沉没礼拜堂地下室》12×12 网格。x 向东，y 向南。
## S 营地  G 加雷斯  V 薇拉  A 艾琳  ? 残迹  M 宝箱怪  C 宝箱  O 单向暗门  D 铁闸门
## E 典狱长  H 忏悔室暗门  L 地牢暗门  K 密室  W 溺水石碑  B 黑暗回廊  X 看守者
## V3 伏笔格：P 盐柱回廊(3,5)  F 腐殖积水区(5,2)  Q 塌陷宴会厅(7,8)  R 青铜齿轮墙龛(9,4)  T 沉没祭坛门前(10,6)

const ROWS := [
	"############",
	"######?M####",
	"#####FV#####",
	"#..O...?C###",
	"#?##.#.##RA#",
	"#.#P.#.##?##",
	"#S..G...DBT#",
	"#.##.#####.#",
	"#W##..EQH#X#",
	"#####L######",
	"#####K######",
	"############",
]

## 关键坐标：一周目常规视角 / 逆转后显影视角
const VISION := {
	"S": ["井口微光洒在盐灰圣坛上，角落火盆尚有余温。壁龛刻着警告：“别信钟声，别碰黑蜡，找到活人就拉上他们。”",
		"掌心的印记在发烫。石缝里浮着常人看不见的纹路，火光边缘映出锁在黑暗深处的凄美剪影，她们的低语贴着火盆的噼啪声流过来。"],
	"P": ["锋利的结晶盐柱散发着寒意。风过盐缝，发出叹息般的呜咽，地面散落着盐渣。",
		"盐柱化作半透明的盐纱婚纱，在没有风的地方轻轻飘动。"],
	"F": ["没过脚踝的黑水与暗紫苔藓，半透明的怪菇散发甜腻的腐殖气味。菌丝似乎在微微动。",
		"暗紫菌伞化作颤动的半透明菌冠，黑水边有一枚生锈的铜扣在发亮。"],
	"Q": ["倾倒的桌椅、断弦与发霉乐谱散落一地。横梁上偶尔传来刺耳的金属刮擦声。",
		"那刮擦声剥去了杂音，是一声凄美的女高音尾调，一遍又一遍，停在同一个地方。"],
	"R": ["锈死的青铜发条架塞满盐渣，每隔十几秒发出半声干涩的“咔——”。",
		"锈架褪去外壳，阴影里端坐着一具瓷偶的轮廓。咔。咔。卡。"],
	"T": ["虚掩的铁门渗出灰烬与铁锈味。这是沉没祭坛的门。",
		"铁门在等你。门缝里的灰烬，像是在呼吸。"],
}
const ENTITY_AT := {"P": "violet", "F": "selena", "Q": "margaret", "R": "aurora"}
const W := 12
const H := 12
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const DIR_CN := ["北", "东", "南", "西"]
const ARROW := ["↑", "→", "↓", "←"]

const LORE_EVENTS := {Vector2i(1, 4): "lore_w", Vector2i(7, 3): "lore_m", Vector2i(9, 5): "lore_e", Vector2i(6, 1): "corpse"}

const WALLS := {
	"west": ["潮湿石壁", "井壁青苔", "坍塌碎石", "渗水砖墙"],
	"mid": ["盐蚀砖墙", "斑驳壁画", "铁链锚墙", "塌陷石梁", "剥落圣像"],
	"east": ["焦黑石壁", "蜡泪凝结的墙", "裂纹圣像龛", "烧熔的铁栏"],
}
const AMBIENCE := {
	"west": [
		"头顶井口漏下一缕灰白天光，火盆的余温还贴在后颈上。",
		"积水从石缝滴落，嗒、嗒，像有人在数着你的步子。",
		"空气里是潮湿的灰烬味，混着一点陈年蜂蜡的甜。",
		"冷风从井口灌下来，带着地面上雨水与青草的气味——那么近，又那么远。",
	],
	"mid": [
		"远处传来铁链拖地的声响，停了，又响起来。",
		"盐霜在靴底下发出细碎的碎裂声，冷气顺着脚踝往上爬。",
		"一股腐肉与苔藓混合的腥甜气味从地缝里渗出来。",
		"墙后似乎有人在低声念诵。你停下脚步，声音也随之停下。",
		"石板缝里的积水泛着油光，倒映出一张不属于你的脸——眨眼即逝。",
		"某处传来指甲刮擦石头的声音，三下，然后是一声像人的叹息。",
	],
	"east": [
		"钟声——不，只是你的耳鸣。但胸腔确实在跟着震。",
		"蜡油的焦味浓得发苦，地面上的黑色蜡泪尚有余温。",
		"寒意不是从石头里来的，而是从你背后。",
		"空气沉重得像浸了水的毛毯，每一次呼吸都带着铁锈味。",
		"墙上的圣像都被凿去了眼睛，凿痕新得像是昨天。",
	],
}
const CELL_NAMES := {
	"S": "残破圣坛与火盆（营地）", "G": "锈蚀铁栅栏", "V": "倾倒书架与暗影", "A": "烛泪偏殿",
	"M": "死胡同角落", "C": "钟形徽记宝箱", "O": "单向暗门", "D": "铁闸门", "E": "钥匙声响处",
	"H": "钟壁后的忏悔室", "L": "地牢暗门", "K": "典狱长密室", "W": "溺水石碑", "B": "黑暗回廊",
	"X": "礼拜堂深处", "P": "中庭西侧 · 盐柱回廊", "F": "潮湿北隅 · 腐殖积水区", "Q": "中庭南侧 · 塌陷宴会厅",
	"R": "东侧前廊 · 青铜齿轮墙龛", "T": "东侧深处 · 沉没祭坛门前",
}


func char_at(p: Vector2i) -> String:
	if p.x < 0 or p.y < 0 or p.x >= W or p.y >= H:
		return "#"
	return ROWS[p.y][p.x]


func zone(p: Vector2i) -> String:
	if p == Vector2i(3, 5):
		return "mid"
	if p.x <= 3:
		return "west"
	if p.x >= 9:
		return "east"
	return "mid"


func zone_cn(p: Vector2i) -> String:
	return {"west": "入口安全区", "mid": "中庭巡逻区", "east": "深处祭坛区"}[zone(p)]


func cell_name(p: Vector2i) -> String:
	var ch := char_at(p)
	if LORE_EVENTS.has(p):
		return "倒毙者的死胡同" if ch == "?" and p == Vector2i(6, 1) else {"lore_w": "壁龛残迹", "lore_m": "钟楼残碑", "lore_e": "焦黑讲经台"}.get(LORE_EVENTS[p], "残迹")
	if CELL_NAMES.has(ch):
		return CELL_NAMES[ch]
	return {"west": "入口回廊", "mid": "中庭回廊", "east": "祭坛回廊"}[zone(p)]


## 墙壁（含尚未开启的隐藏/单向门）视角下的“是否可视为通路”
func is_open(from: Vector2i, dir: int) -> bool:
	var to: Vector2i = from + DIRS[dir]
	var ch := char_at(to)
	match ch:
		"#":
			return false
		"H":
			return GS.flags.get("confessional_found", false)
		"O":
			return GS.flags.get("shortcut_open", false) or dir == 3
	return true


## 尝试移动：返回 {ok, msg}
func try_enter(from: Vector2i, dir: int) -> Dictionary:
	var to: Vector2i = from + DIRS[dir]
	var ch := char_at(to)
	if not is_open(from, dir):
		return {"ok": false, "msg": "%s面是%s，无路可走。" % [DIR_CN[dir], wall_label(from, dir)]}
	match ch:
		"D":
			if not GS.flags.get("gate_open", false):
				if GS.has_item("key_brass"):
					GS.flags["gate_open"] = true
					return {"ok": true, "msg": Col.c("你把古旧黄铜钥匙插进锁孔。积盐碎裂，铁闸门呻吟着向上升起。", Col.WEAK)}
				return {"ok": false, "msg": "铁闸门紧锁，锁孔里积满了盐。锁眼的形状像一口小钟——需要一把对应的钥匙。"}
		"L":
			if not GS.flags.get("dungeon_open", false):
				if GS.has_item("key_warden"):
					GS.flags["dungeon_open"] = true
					return {"ok": true, "msg": Col.c("典狱长钥匙严丝合缝。地牢暗门向内滑开，一股干燥的霉味扑面而来。", Col.WEAK)}
				return {"ok": false, "msg": "一道包铁暗门，锁孔黑得发亮。只有典狱长的钥匙能打开它。"}
		"O":
			if not GS.flags.get("shortcut_open", false):
				GS.flags["shortcut_open"] = true
				return {"ok": true, "msg": Col.c("你推动那面可疑的石壁——它转动了！这是一道只能从东侧开启的单向暗门，回营地的捷径打通了。", Col.WEAK)}
	return {"ok": true, "msg": ""}


func wall_label(p: Vector2i, dir: int) -> String:
	var pool: Array = WALLS[zone(p)]
	var h := absi(p.x * 31 + p.y * 17 + dir * 7)
	return pool[h % pool.size()]


## 出口标签：用于 [北: xxx] 文本
func exit_label(p: Vector2i, dir: int) -> String:
	if not is_open(p, dir):
		return wall_label(p, dir)
	var to: Vector2i = p + DIRS[dir]
	var ch := char_at(to)
	var mark := marker(to)
	var label := ""
	match ch:
		"S": label = "火盆营地"
		"G": label = "锈蚀铁栅栏"
		"V": label = "倾倒书架"
		"A": label = "烛泪偏殿"
		"M": label = "铁扣木箱" if not GS.flags.get("mimic_done", false) else "空角落"
		"C": label = "钟形徽记宝箱" if not GS.flags.get("chest_done", false) else "空宝箱"
		"D": label = "铁闸门（锁）" if not GS.flags.get("gate_open", false) else "敞开的铁闸门"
		"O": label = "可疑的石壁" if not GS.flags.get("shortcut_open", false) else "单向暗门（已打通）"
		"H": label = "钟壁暗门"
		"L": label = "地牢暗门（锁）" if not GS.flags.get("dungeon_open", false) else "敞开的地牢暗门"
		"K": label = "典狱长密室"
		"E": label = "钥匙声响处" if not GS.flags.get("warden_done", false) else "典狱长的尸骸"
		"W": label = "深水积水"
		"B": label = "黑暗回廊"
		"X": label = "礼拜堂深处"
		"P": label = "盐柱回廊"
		"F": label = "腐殖积水区"
		"Q": label = "塌陷宴会厅"
		"R": label = "青铜齿轮墙龛"
		"T": label = "沉没祭坛门前"
		"?": label = cell_name(to)
		_:
			label = "归途" if to == GS.prev_pos and to != p else cell_name(to)
	return label + mark


## 事件标记 [!] = 已知待触发事件 / [?] = 可疑探索点
func marker(p: Vector2i) -> String:
	var ch := char_at(p)
	var f: Dictionary = GS.flags
	match ch:
		"G": return "" if f.get("gareth_done", false) else " [!]"
		"V": return "" if f.get("vera_done", false) else " [!]"
		"A": return "" if f.get("aileen_done", false) else " [!]"
		"C": return "" if f.get("chest_done", false) else " [!]"
		"M":
			if f.get("mimic_done", false):
				return ""
			return " [!]" if (GS.has_item("mimic_note") or GS.in_party("vera")) else " [?]"
		"E": return "" if f.get("warden_done", false) else " [!]"
		"H": return "" if f.get("confessional_done", false) else " [?]"
		"K": return "" if f.get("vault_done", false) else " [!]"
		"W": return "" if f.get("stele_done", false) else " [?]"
		"B": return " [!]" if (not f.get("altar_done", false) and GS.max_strain() >= 5) else ""
		"X": return "" if f.get("boss_dead", false) else " [!]"
		"O": return "" if f.get("shortcut_open", false) else " [?]"
		"?": return "" if f.get("read_%d_%d" % [p.x, p.y], false) else " [?]"
		"P", "F", "Q", "R":
			if not GS.awakened():
				return ""
			var ab: String = ENTITY_AT[ch]
			return "" if (GS.captured.has(ab) or GS.lost.has(ab)) else " [✦]"
		"T":
			return " [!]" if (GS.awakened() and GS.alienation_stage() >= 3 and not f.get("parted", false) and not GS.all_companions().is_empty()) else ""
	return ""


## 当前格的视角描写（一周目常规 / 逆转后显影）
func vision_text(p: Vector2i) -> String:
	var ch := char_at(p)
	if not VISION.has(ch):
		return ""
	var v: Array = VISION[ch]
	if GS.awakened():
		return Col.c(v[0], Col.RESIST) + "\n" + Col.c("〔浸染视角〕" + v[1], Col.DARK)
	return Col.c(v[0], Col.PLACE)


func exits_text(p: Vector2i) -> String:
	var parts: Array = []
	for d in 4:
		var open := is_open(p, d)
		var label := exit_label(p, d)
		var col := Col.PLACE if open else Col.RESIST
		parts.append(Col.c("[%s: %s]" % [DIR_CN[d], label], col))
	return " ".join(parts)


func ambience(p: Vector2i) -> String:
	return AMBIENCE[zone(p)].pick_random()
