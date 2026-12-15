extends Node
## 数据库（V3）：怪物 / 装备 / 物品 / 队友 / 异化女性 / 事件 / 拼合配方，均以 Resource 定义

var monsters: Dictionary = {}
var equipment: Dictionary = {}
var items: Dictionary = {}
var members: Dictionary = {}
var events: Dictionary = {}
var skills: Dictionary = {}
var aberrants: Dictionary = {}

## 形体 × 伤害类型 倍率表（多标签相乘）
const FORM_TABLE := {
	"flesh": {"slash": 1.0, "pierce": 1.0, "blunt": 1.0, "fire": 1.0, "warm": 1.0, "holy": 0.8, "light": 0.6, "dark": 1.0},
	"shell": {"slash": 0.7, "pierce": 0.5, "blunt": 1.5, "fire": 1.0, "warm": 0.9, "holy": 0.8, "light": 0.6, "dark": 1.0},
	"soft": {"slash": 1.0, "pierce": 0.9, "blunt": 0.8, "fire": 1.5, "warm": 1.4, "holy": 1.0, "light": 0.8, "dark": 1.0},
	"spirit": {"slash": 0.25, "pierce": 0.2, "blunt": 0.3, "fire": 1.0, "warm": 2.0, "holy": 2.0, "light": 2.2, "dark": 1.5},
	"mixed": {"slash": 0.7, "pierce": 0.6, "blunt": 0.7, "fire": 1.0, "warm": 1.3, "holy": 1.4, "light": 1.4, "dark": 1.2},
	"resonant": {"slash": 0.5, "pierce": 0.5, "blunt": 0.6, "fire": 1.0, "warm": 1.5, "holy": 1.5, "light": 1.6, "dark": 1.2},
	"undead": {"holy": 1.3},
}
const PHYSICAL := ["slash", "pierce", "blunt"]
const TAG_CN := {"flesh": "实体", "shell": "构装/硬壳", "soft": "软体/腐殖", "spirit": "灵体", "mixed": "实灵混合",
	"resonant": "灵体共鸣", "undead": "不死"}
const DMG_CN := {"slash": "斩击", "pierce": "穿刺", "blunt": "钝击", "fire": "火焰", "warm": "暖焰", "holy": "圣言",
	"light": "灵光", "dark": "黑焰", "sonic": "音波"}
const STATUS_CN := {"bleed": "流血", "poison": "中毒", "bind": "束缚", "silence": "沉默", "fear": "恐惧", "blind": "致盲",
	"stun": "眩晕", "swallowed": "被缝住", "guard": "防御", "taunt": "挑衅", "frenzy": "过载", "inspire": "鼓舞",
	"curse_hit": "命中下降", "ember": "余烬", "suppressed": "低语压制", "dazed_hit": "钟鸣震慑", "off_balance": "失衡",
	"charging": "蓄力", "lured": "诱饵", "veil": "盐纱", "bulwark": "盐柱壁垒", "haste": "节拍加速"}
const NEGATIVE_STATUS := ["bleed", "poison", "bind", "silence", "fear", "blind", "curse_hit", "dazed_hit"]
const ESSENCE_CN := {"salt": "盐", "metal": "金属", "rot": "腐殖", "sound": "音", "ash": "灰烬", "clock": "发条",
	"flesh": "血肉", "wax": "蜡", "holy": "圣", "river": "暗河", "whisper": "低语"}

## 随机遭遇表（混合派系的组合可能触发怪物内斗）
const ENCOUNTERS := {
	"mid_easy": [["drifter"], ["crawler"], ["drifter", "drifter"], ["echo"]],
	"mid": [["drifter", "drifter", "drifter"], ["crawler", "drifter", "crawler"], ["stalker", "crawler"], ["echo", "drifter", "drifter"],
		["thrall", "drifter"], ["shade", "crawler"], ["sentinel", "drifter"], ["husk"], ["penitent", "echo"]],
	"east": [["nun", "shade", "echo"], ["automaton", "thrall"], ["thrall", "nun", "drifter"], ["whisperer", "sentinel"],
		["husk", "echo", "crawler"], ["penitent", "nun"], ["automaton", "whisperer"], ["stalker", "sentinel", "crawler"]],
}

const SCROLL_HINTS := [
	"……钟舌被主教亲手摘下，藏于忏悔之所。唯有暖光能令枯骨松手……",
	"……看守者胸腔中的古钟缺了舌，便只会发出狂怒的回响。舌若归位，守者当醒——但钟只听信任彼此之人的手……",
	"……东侧回廊的砖缝会渗出黑蜡——当人心先于墙壁开裂之时……",
	"……西面积水下立着守誓者的碑。唯心无动摇、与引路人相知者，方能拔出那柄剑……",
	"……典狱长从不让钥匙离身。地牢暗门后是他没收的一切……",
	"……盐壳惧怕沉重的钝器；灵体惧怕暖光与圣言；刀剑与箭矢只会穿过它们的影子……",
	"……盐与腐殖自古相仇。在两者相遇的地方，诱饵比刀更锋利……",
]

## 拼合配方：本质对（字母序，以 + 连接） -> 产物 id；含 whisper 的组合统一生成低语胚胎
const RECIPES := {
	"salt+salt": "salt_grenade", "metal+metal": "armor_wedge", "metal+salt": "core_salt",
	"rot+rot": "spore_bomb", "rot+salt": "lure", "flesh+rot": "summon_fungus",
	"clock+clock": "summon_hound", "clock+metal": "core_pendulum", "clock+sound": "tuner",
	"sound+sound": "tuning_fork", "holy+sound": "requiem_shard", "holy+wax": "purge_seal",
	"flesh+flesh": "core_tendon", "flesh+wax": "blood_lamp", "river+rot": "core_lung",
	"ash+metal": "ash_bomb", "ash+salt": "ash_bomb", "ash+ash": "ash_bomb", "flesh+metal": "summon_husk",
	"holy+holy": "purge_seal", "river+river": "core_lung", "wax+wax": "purge_seal",
}

## 武器融合
const FUSION_DIRS := {
	"F": {"cn": "锻造", "essences": ["salt", "metal", "clock"], "gold": 15, "corrupt": 0,
		"desc": "提升基础攻击与破甲：无视目标30%护甲"},
	"I": {"cn": "注能", "essences": ["holy", "sound", "wax", "ash"], "gold": 0, "corrupt": 0,
		"desc": "注入圣言/灵光共鸣：攻击对灵体同样有效（双界）"},
	"M": {"cn": "疯狂·浸染", "essences": ["flesh", "whisper", "rot", "river"], "gold": 0, "corrupt": 8,
		"desc": "灌注浸染：攻击大幅提升并吸血，但每场战斗增加浸染、偶发狂乱反噬"},
}
const FUSION_NAMES := {
	"sword_guard~F": "精炼破甲阔剑", "sword_guard~M": "盐蚀活体巨刃", "sword_guard~I": "圣言淬火阔剑",
	"bow_hunter~I": "驱魂灵弦", "bow_hunter~M": "菌丝缠绕长弓", "bow_hunter~F": "精炼猎魔长弓",
	"dagger_rusty~I": "驱魂银锋", "dagger_rusty~M": "菌丝缠绕刺刃", "dagger_rusty~F": "精炼猎魔短匕",
	"staff_char~I": "注能圣言法杖", "staff_char~M": "骨弦共鸣法器", "staff_char~F": "铁箍秘仪杖",
	"scalpel~F": "缝合骨锯", "scalpel~I": "圣盐手术刀", "scalpel~M": "活体缝合刃",
}


func _init() -> void:
	_build_items()
	_build_equipment()
	_build_monsters()
	_build_members()
	_build_skills()
	_build_aberrants()
	_build_events()


## 取装备（支持融合派生 id，例如 sword_guard~F~M）
func eq(id: String) -> EquipmentData:
	if id == "":
		return null
	if equipment.has(id):
		return equipment[id]
	if not id.contains("~"):
		return null
	var parts := id.split("~")
	var base: EquipmentData = equipment.get(parts[0])
	if base == null:
		return null
	var e: EquipmentData = base.duplicate()
	e.id = id
	e.base_id = parts[0]
	e.extra_traits = PackedStringArray(base.extra_traits)
	e.fusions = PackedStringArray()
	for i in range(1, parts.size()):
		var d: String = parts[i]
		e.fusions.append(d)
		match d:
			"F":
				e.atk += 5 if base.dmg_type in PHYSICAL else 3
				e.extra_traits.append("forged")
			"I":
				e.atk += 2
				e.extra_traits.append("infused")
			"M":
				e.atk += 8
				e.extra_traits.append("maddened")
	var key := parts[0] + "~" + parts[1]
	var nm: String = FUSION_NAMES.get(key, str(FUSION_DIRS[parts[1]].cn).substr(0, 2) + "·" + base.name)
	for i in range(2, parts.size()):
		nm = str(FUSION_DIRS[parts[i]].cn).substr(0, 2) + "·" + nm
	e.name = nm
	if parts[0] == "scalpel" and "F" in e.fusions:
		e.dmg_type = "blunt"
	var fl: Array = []
	for d in e.fusions:
		fl.append(FUSION_DIRS[d].cn)
	e.kind_label = base.kind_label + "｜融合：" + "+".join(fl)
	equipment[id] = e
	return e


func fusion_desc(t: String) -> String:
	return {"forged": "【锻造】无视目标30%护甲", "infused": "【注能】对灵体同样有效",
		"maddened": "【浸染】吸血20%，偶发狂乱反噬，每战浸染+1"}.get(t, "")


func recipe_for(a: String, b: String) -> String:
	if a == "whisper" or b == "whisper":
		return "embryo"
	var arr := [a, b]
	arr.sort()
	return RECIPES.get("%s+%s" % [arr[0], arr[1]], "unstable")


# ---------------------------------------------------------------- 物品
func _item(id: String, n: String, kind: String, power: int, dtype: String, in_battle: bool, in_field: bool,
		target: String, effect: String, desc: String, value: int = 0) -> ItemData:
	var it := ItemData.new()
	it.id = id
	it.name = n
	it.kind = kind
	it.power = power
	it.dmg_type = dtype
	it.battle_use = in_battle
	it.field_use = in_field
	it.target = target
	it.effect = effect
	it.description = desc
	it.value = value
	items[id] = it
	return it


func _mat(id: String, n: String, essence: String, desc: String) -> void:
	var it := _item(id, n, "material", 0, "", false, false, "none", "缝合素材〔%s〕" % ESSENCE_CN[essence], desc, 3)
	it.essence = essence


func _mash(id: String, n: String, effect_id: String, power: int, dtype: String, target: String, risk: float,
		corrupt: int, rounds: int, effect: String, desc: String) -> void:
	var it := _item(id, n, "mashup", power, dtype, true, false, target, effect, desc, 0)
	it.effect_id = effect_id
	it.risk = risk
	it.corrupt = corrupt
	it.rounds = rounds


func _build_items() -> void:
	_item("herb", "苦艾止血草", "heal", 20, "", true, true, "ally", "恢复单人少量HP，并清除【流血】",
		"叶片边缘卷曲发苦，揉碎后散发刺鼻草木汁液，敷在伤口上会带来一阵灼烧感。", 2)
	_item("bandage", "粗麻绷带", "heal", 36, "", true, true, "ally", "恢复单人中等HP（战斗内外均可使用）",
		"卷得紧实的亚麻布条，带着淡淡的皂角与干草味，是地下探索最实在的保命物。", 3)
	_item("oil", "灰烬火油瓶", "throw", 24, "fire", true, false, "enemy", "投掷：火焰伤害，留下【余烬】，可引爆菌盖",
		"粗陶小瓶封着蜡口，晃动时能听见粘稠液体撞击陶壁的沉闷声响。", 3)
	_item("holy_water", "圣水小瓶", "cleanse", 20, "holy", true, false, "any", "投掷：对不死/腐化类额外伤害；或解除单人负面状态",
		"玻璃瓶身刻着模糊纹路，瓶中液体在昏暗光线下泛着冷冽微光。", 4)
	_item("candle", "橙色蜡烛", "spirit", 24, "light", true, true, "enemy", "战斗：对灵体显著灼烧并压制低语；探索：点亮暖光（可照出暗门）",
		"蜂蜡染成的暖橙色蜡烛，火苗稳重不摇晃，散发出安神的甜香，照在灵体上像是一记看不见的灼烧。", 4)
	_item("holy_book", "残破圣书", "spirit", 32, "holy", true, false, "enemy", "高声诵读：对灵体高额灵性伤害并【震慑】，同时净化全队恐惧/沉默",
		"皮革封套磨出了毛边，书页泛黄却字迹清晰，念出其中几行祷文时，空气里仿佛响起低沉的和声。", 5)
	_item("scroll", "褪色羊皮纸卷", "lore", 0, "", false, true, "none", "阅读：提示迷宫机关规律或Boss弱点",
		"边角焦脆的羊皮纸，墨迹已经晕开，只能辨认出断断续续的仪式记录。", 1)
	var lute := _item("lute", "断弦木琴", "lore", 0, "", false, true, "none", "信物：只剩两根弦的鲁特琴。有人在等它被还回去。",
		"琴颈上刻着一行小字：‘献给最后一位听众’。弦上还沾着三百年前的松香。", 2)
	lute.essence = "sound"
	_item("key_brass", "古旧黄铜钥匙", "key", 0, "", false, false, "none", "开启中庭铁闸门与钟形徽记宝箱",
		"齿口被磨得圆钝，钥匙柄上铸着一口小钟。")
	_item("key_warden", "典狱长钥匙", "key", 0, "", false, false, "none", "开启地牢暗门", "一大串钥匙里最黑的那一把，沉得不像铁。")
	_item("key_holy", "圣徽钥匙", "key", 0, "", false, false, "none", "开启井口闸门——撤离地下室",
		"钥匙柄是一枚褪色的圣徽，握在掌心有微弱的脉动，像一颗缩小的心。")
	_item("tongue", "完整安魂钟舌", "token", 0, "", false, false, "none", "【结局信物】可在与看守者的战斗中装回古钟",
		"铜色温润，没有一丝盐锈。轻轻一碰，你仿佛听见了三百年前那声没敲响的晨钟。")
	_item("pendant", "染盐家徽吊坠", "token", 0, "", false, false, "none", "【结局信物】加雷斯兄长的家徽",
		"银质吊坠被盐粒蚀出细孔，背面刻着两个名字，其中一个已被反复摩挲得模糊。")
	_item("brand", "灰烬烙印", "token", 0, "", false, false, "none", "【结局信物】黑蜡的契约",
		"它没有形体，却烙在你的掌心。每当钟声响起，那里就会发烫。")
	_item("emblem", "主教密道纹章", "token", 0, "", false, false, "none", "通往地下二层《沉没修道院》",
		"青铜纹章上刻着向下的阶梯与一盏未熄的灯。")
	_item("manuscript", "仪式逆转手稿", "token", 0, "", false, true, "none", "Boss战弱化线索：削弱看守者的狂暴共鸣",
		"皮面手札，前半是净灵仪式的步骤，后半是同一个人用颤抖的笔迹写下的逆祷文。")
	_item("mimic_note", "宝箱怪坐标纸条", "lore", 0, "", false, true, "none", "标出了北侧的贪婪宝箱怪",
		"信使用血写的潦草字迹：‘北边死胡同的箱子——会咬人。’")
	_item("goldbag", "金币袋", "gold", 0, "", false, false, "none", "", "")
	# 缝合素材（V3 掉落材料）
	_mat("salt_crystal", "结晶盐块", "salt", "棱角分明的灰白结晶，舔一下是苦的，像眼泪。")
	_mat("salt_grit", "风化盐渣", "salt", "一捏就碎的盐渣，里面混着细小的骨屑。")
	_mat("sharp_salt", "锋利盐晶", "salt", "薄如刀片的盐晶，边缘能割破手套。")
	_mat("armor_shard", "裂纹护甲片", "metal", "被盐蚀穿的铁甲片，裂纹里卡着白霜。")
	_mat("humus_thread", "腐殖菌丝", "rot", "湿冷的白色菌丝，离开地面后仍在缓慢地探寻。")
	_mat("spore_sac", "黏腻孢囊", "rot", "一碰就会喷出甜腻粉尘的囊袋。")
	_mat("cap", "发光菌盖", "rot", "紫褐色菌伞，在黑暗中幽幽发亮。有人会想要它。")
	_mat("sound_thread", "凝滞音丝", "sound", "一缕凝固的哀嚎，捏在指间会微微振动。")
	_mat("ash_shard", "灰烬残片", "ash", "烧剩的祈祷纸，灰里还残着一个字。")
	_mat("rusty_string", "生锈琴弦", "sound", "绷断的琴弦，锈迹下仍是银色。")
	_mat("score_page", "发霉乐谱残页", "sound", "乐谱的最后一页，最后一小节被人用指甲划掉又补上。")
	_mat("gear", "青铜齿轮", "clock", "齿口完好，还能转动。有人一直在找这一枚。")
	_mat("dry_spring", "干涸发条", "clock", "失去弹性的发条，卷起来时发出一声叹气似的咔。")
	_mat("pendulum", "黄铜钟摆片", "clock", "小小的钟摆，拿在手里会自己轻轻摆动。")
	_mat("lock_core", "古旧锁芯残件", "metal", "锁芯里的弹子全部朝着同一个方向。")
	_mat("tendon", "缝合肌腱", "flesh", "被粗线缝合过的肌腱，仍有弹性。")
	_mat("blood_sac", "暗色血囊", "flesh", "暗红近黑的囊袋，温度比你的手还高。")
	_mat("black_tear", "黑蜡泪滴", "wax", "凝固的黑色蜡泪，形状像一滴没落下的眼泪。")
	_mat("emblem_shard", "残破圣徽片", "holy", "半枚圣徽，断口处被盐咬得发亮。")
	_mat("river_moss", "冰冷河苔", "river", "暗河里的苔藓，捞起来时冷得发烫。")
	_mat("whisper_bone", "低语骨片", "whisper", "贴近耳边，能听见不属于任何语言的低语。")
	_mat("taint_dust", "浸染微尘", "whisper", "在掌心闪烁的灰色微尘，看久了会觉得它在看你。")
	# 拼合造物（畸变缝合师）
	_mash("salt_grenade", "盐晶榴弹", "grenade", 34, "blunt", "enemy", 0.05, 0, 0, "投掷：盐晶爆裂钝击，对硬壳尤佳",
		"把两种盐块用肌腱捆紧，引线是一根盐柱守卫的骨刺。")
	_mash("armor_wedge", "破甲楔钉", "wedge", 0, "", "enemy", 0.0, 0, 0, "钉入目标：永久护甲-6",
		"用护甲片磨成的楔子，尖端涂着锈。")
	_mash("spore_bomb", "腐殖孢子弹", "spore_all", 10, "fire", "enemies", 0.1, 1, 0, "爆开孢子：敌方全体伤害+中毒",
		"黏腻的孢囊被菌丝缝成一个球，捏紧时会发出咕啾声。")
	_mash("lure", "腥甜诱饵", "lure", 0, "", "enemy", 0.0, 0, 0, "标记目标为【诱饵】：其他怪物（尤其敌对派系）会扑向它——怪物内斗",
		"盐与腐殖混出的气味。盐蚀守卫闻到会发狂，腐殖造物闻到会饥饿。")
	_mash("summon_fungus", "菌丝缝合兽", "summon", 16, "slash", "none", 0.2, 3, 3, "召唤：3回合内每回合撕咬敌人（20%失控咬向队友）",
		"一团缝在一起的血肉与菌丝，有四条腿，大概。")
	_mash("summon_hound", "发条猎犬", "summon", 18, "blunt", "none", 0.08, 1, 4, "召唤：4回合内每回合撞击敌人（8%故障）",
		"两套发条拧在一起，跑起来会报时。")
	_mash("summon_husk", "缝合傀儡", "summon", 22, "slash", "none", 0.15, 3, 3, "召唤：3回合内每回合劈砍敌人（15%失控）",
		"你从来不知道自己的针脚可以这么整齐。")
	_mash("tuner", "节拍校音器", "party_agi", 3, "", "none", 0.0, 0, 0, "全队本场战斗敏捷+3（节拍加速）",
		"发条与音丝缝在一起，滴答声和心跳慢慢对齐。")
	_mash("tuning_fork", "哀鸣音叉", "spirit_all", 26, "light", "enemies", 0.05, 0, 0, "震荡：对所有灵体造成灵光伤害",
		"两缕凝固的哀嚎互相碰撞，发出一个干净的音。")
	_mash("requiem_shard", "安魂共鸣片", "cleanse_all", 18, "holy", "none", 0.0, 0, 0, "净化全队负面状态，并对灵体造成圣言伤害",
		"圣徽碎片上缠着琴弦，轻弹时像一句没唱完的祷词。")
	_mash("purge_seal", "净火蜡封", "grenade", 40, "light", "enemy", 0.0, 0, 0, "投掷：高额灵光灼烧（抗灵体）",
		"黑蜡被圣徽片烫成透明，里面封着一点不会熄的暖光。")
	_mash("blood_lamp", "血蜡灯", "party_heal", 30, "", "none", 0.0, 4, 0, "全队恢复HP，但浸染+4",
		"血囊的热度让黑蜡重新流动起来。光是红色的，很温暖。")
	_mash("ash_bomb", "灰烬爆弹", "grenade", 34, "fire", "enemy", 0.1, 0, 0, "投掷：火焰爆裂并留下【余烬】",
		"灰烬压进铁壳里，摇一摇能听见里面有火在呼吸。")
	_mash("embryo", "低语胚胎", "summon", 30, "dark", "none", 0.3, 6, 3, "召唤：3回合黑焰吞噬敌人（30%失控），浸染+6",
		"它在你掌心里蜷着，发出不属于任何语言的低语。它认得你。")
	_mash("unstable", "不稳定缝合团块", "grenade", 30, "dark", "enemy", 0.3, 2, 0, "投掷：随机伤害（30%在手中炸开）",
		"这些东西本来不该缝在一起。它在抗议。")


# ---------------------------------------------------------------- 装备
func _eq(id: String, n: String, slot: String, label: String, apt: Array, a: int, d: int, g: int, dtype: String,
		ranged: bool, trait_id: String, trait_name: String, trait_desc: String, desc: String,
		skill: String = "", event_only: bool = false, hp: int = 0) -> void:
	var e := EquipmentData.new()
	e.id = id
	e.name = n
	e.slot = slot
	e.kind_label = label
	e.aptitude = PackedStringArray(apt)
	e.atk = int(round(a * 0.6)) if slot == "main" else a  # V3 平衡：主手攻击整体收束
	e.defense = d
	e.agi = g
	e.hp = hp
	e.dmg_type = dtype
	e.ranged = ranged
	e.trait_id = trait_id
	e.trait_name = trait_name
	e.trait_desc = trait_desc
	e.description = desc
	e.grants_skill = skill
	e.event_only = event_only
	equipment[id] = e


func _build_equipment() -> void:
	# 主手武装
	_eq("dagger_rusty", "生锈短匕", "main", "近战｜全员", [], 6, 0, 1, "slash", false, "light_finish", "轻便补刀",
		"基础攻击较低，但提升少量敏捷；对HP低于一半的目标伤害提升。",
		"刃口布满暗红锈斑与缺口，木柄被汗水浸得发亮，握感顺手却不够锋利。")
	_eq("sword_guard", "锈蚀铁卫阔剑", "main", "近战重刃｜适性：铁卫", ["guard"], 12, 0, 0, "slash", false, "heavy_might", "势大力沉",
		"对实体类攻击时，若目标本回合尚未行动，造成额外伤害并使其【失衡】。",
		"宽刃沉稳，剑身带有浅浅血槽，锈迹顺着血槽爬到了护手上，是地下城里最可靠的铁疙瘩。")
	_eq("bow_hunter", "猎魔短弓", "main", "远程｜适性：游侠", ["ranger"], 10, 0, 0, "pierce", true, "pierce_flesh", "穿刺实躯",
		"对实体/软体显著额外伤害，可无视前排直击后排；对灵体伤害大幅减弱。",
		"紫杉木弓身经过油浸处理，弓弦绷得极紧，搭上箭矢时能听见轻微的木质呻吟。")
	_eq("axe_exec", "行刑者断斧", "main", "重型｜适性：铁卫、游侠", ["guard", "ranger"], 16, 0, -2, "blunt", false, "crush", "碎甲裂骨",
		"对构装/硬壳与实体高额破防伤害，命中时有概率永久削减目标本场护甲；降低佩戴者敏捷。",
		"斧刃宽大如门板，缺口处残留着暗褐色的旧污迹，挥舞起来风声呼啸。")
	_eq("staff_char", "焦木秘仪杖", "main", "法杖｜适性：秘仪师", ["arcane"], 4, 0, 0, "blunt", false, "ember", "引火余烬",
		"施放火系或咒文攻击后在目标身上残留【余烬】，再受火焰时触发额外爆燃。",
		"杖头是一截被雷劈焦的树枝，顶端嵌着一块灰白燧石，握在手里有种干燥的暖意。")
	_eq("staff_amber", "琥珀烛台杖", "main", "法杖｜适性：秘仪师", ["arcane"], 6, 0, 0, "light", true, "warm_spirit", "暖焰引灵",
		"普通攻击即为灵光；使用【橙色蜡烛】或暖焰时对灵体的灼烧进一步放大。",
		"深色木杖顶端托着温润的琥珀，凑近能听见极轻的噼啪声，仿佛里面藏着一簇不肯熄灭的火苗。")
	_eq("scalpel", "缝合手术刀", "main", "缝合兵装｜适性：畸变缝合师", ["stitcher"], 9, 0, 1, "slash", false, "dissect", "拆解",
		"对血肉/畸变目标伤害+30%；战后额外拆解出一份素材。",
		"它不是你捡到的。你醒来时它就握在你手里，刀柄上缠着你自己的头发。")
	# 副手 / 防具
	_eq("shield_wood", "木制圆盾", "off", "盾牌｜适性：铁卫、游侠", ["guard", "ranger"], 0, 3, 0, "", false, "shield_deflect", "顺势卸力",
		"防御时减伤更多，且免疫眩晕；不拖慢敏捷。", "栎木拼合的圆盾，边缘包着一圈薄铁皮，盾面画着早已褪色的半枚盾徽。")
	_eq("shield_bell", "古钟青铜盾", "off", "重盾｜适性：铁卫", ["guard"], 0, 7, -1, "", false, "bell_shield", "钟鸣震慑",
		"防御状态下被击中时发出钟鸣，使攻击者命中下降，并对灵体造成微弱震慑伤害。",
		"用废弃礼拜堂铜钟熔铸的盾牌，敲击时会发出沉闷低沉的钟鸣，震得手臂发麻。")
	_eq("prayer_book", "圣言祷告书", "off", "法器书卷｜适性：秘仪师、游侠", ["arcane", "ranger"], 2, 0, 0, "", false, "holy_word", "圣言灼魂",
		"获得技能【诵读祷告书】：对灵体显著额外伤害，并压制其恐惧/低语。",
		"沉甸甸的精装祷告书，金属书角扣着细小的圣徽，翻动书页的沙沙声像是在点名亡魂。", "recite")
	_eq("lantern", "熄灯提灯", "off", "照明副手｜全员", [], 0, 0, 0, "", false, "blue_light", "青火照影",
		"探索时提前照出暗门与伪装；战斗中免疫【致盲】，并使灵体无法借虚影闪避。",
		"黄铜小提灯里燃着无烟鲸油，火苗呈淡青色，在拐角处能提前照出可疑的地板缝隙。")
	_eq("leather", "熟牛皮甲", "off", "轻甲｜全员", [], 0, 4, 0, "", false, "supple", "柔韧贴身",
		"免疫软体/多体类的【束缚】，撤退检定更容易成功。", "经过反复揉搓的深棕色皮甲，肩部和肋下加了缝线，穿久了会贴合身体曲线。")
	_eq("chain", "锁子环甲", "off", "中甲｜适性：铁卫、游侠", ["guard", "ranger"], 0, 7, -1, "", false, "anti_cut", "防割护喉",
		"对劈砍、利爪、骨刺类攻击高额减伤，但面对钝击承伤略增。", "数以千计的铁环相互扣连，走动时发出细碎哗啦声，沉甸甸地压在双肩上。")
	_eq("robe", "圣徽修道袍", "off", "法袍｜适性：秘仪师", ["arcane"], 0, 3, 0, "", false, "calm_mind", "静心守识",
		"大幅抵抗灵体的恐惧、低语与沉默。", "深灰粗毛呢长袍，领口绣着褪色的银线符文，袖口宽大，适合藏着卷轴与药瓶。")
	_eq("codex_black", "黑蜡编织法典", "off", "副手禁忌法器｜适性：秘仪师、畸变缝合师", ["arcane", "stitcher"], 4, 0, 0, "", false, "black_flame", "黑焰低语",
		"获得技能【黑焰低语】：对灵魂与实体均造成恐怖的暗影灼烧，但每次施放都会增加异化/浸染。",
		"封皮是一层层编织起来的黑蜡，摸上去是温的，像皮肤。书页会在你不看的时候自己翻动。", "black_flame", true)
	# 信物 / 圣器
	_eq("earplugs", "静谧耳塞", "relic", "信物｜全员", [], 0, 0, 0, "", false, "quiet", "隔绝低语",
		"免疫残音、怨魂、修女亡灵、窃语者的音波与精神干扰（恐惧/沉默/命中下降）。",
		"蜂蜡与羊毛搓成的暗黄色小塞子，塞进耳朵后世界瞬间安静，只剩自己的心跳声。")
	_eq("bell_silver", "安魂银铃", "relic", "圣器｜全员", [], 0, 0, 0, "", false, "requiem", "清音破念",
		"获得技能【摇响银铃】：震荡全体灵体并打断敌方强化；提升佩戴者精神抗性。",
		"小巧的纯银铃铛，铃舌是黑曜石做的，摇动时声音清亮通透，能把黏腻的怨念敲散一小块。", "ring_bell")
	_eq("ring_ash", "跳动灰烬戒", "relic", "信物｜全员", [], 5, 0, 0, "", false, "burn_heart", "燃心换力",
		"显著提升物理与火系爆发，但每回合结束时对佩戴者造成少量灼烧反噬。",
		"戒面嵌着一颗永远温热的黑灰，戴上后指尖像刚靠近过壁炉，偶尔会刺痛一下。")
	_eq("compass", "旅人指南针", "relic", "信物｜全员", [], 0, 0, 1, "", false, "wayfinder", "识途归心",
		"大幅提升撤退成功率与黑暗中的方位辨识。", "指针偶尔会不受磁场影响地微微颤动，仿佛在指向某处尚未被发现的地下深处。")
	_eq("amulet_mithril", "秘银护符", "relic", "圣器｜全员", [], 0, 2, 0, "", false, "sanctum", "圣印庇佑",
		"提升全抗性；可解锁特定祭坛与石碑的隐藏交互。", "薄如蝉翼的秘银片，正面压着一枚极小的圣印，贴在胸口时冰凉而安定。")
	_eq("amulet_fire", "净火护符", "relic", "圣器｜全员", [], 2, 2, 0, "", false, "sanctum", "圣印庇佑",
		"提升全抗性；可解锁特定祭坛与石碑的隐藏交互。", "焚尽黑蜡后留下的一枚铜片，表面仍残存着干净的余温。", "", true)
	_eq("eye_oracle", "浸染之瞳 · 残缺神谕之眼", "relic", "遗留材料｜仅限触碰者", ["stitcher"], 3, 0, 0, "", false, "oracle_eye", "看见",
		"看见常人看不见的纹路、低语与异类真实形相；照出暗门；对灵体伤害+20%。",
		"看守者残骸里滚出来的一只眼。它没有眼睑，也从不眨。你碰到它的那一刻，时间往回流了。", "", true)
	# 缝合核心（畸变槽，仅畸变缝合师）
	_eq("core_salt", "盐晶心核", "core", "缝合核心｜畸变缝合师", ["stitcher"], 0, 5, -1, "", false, "salt_heart", "盐壳",
		"受到的实体伤害-15%。", "盐块与护甲片缝成的第二颗心脏。它不跳，只是变硬。", "", true, 15)
	_eq("core_pendulum", "钟摆心律", "core", "缝合核心｜畸变缝合师", ["stitcher"], 0, 0, 4, "", false, "pendulum", "先手",
		"每回合必定最先行动。", "钟摆片缝进胸口之后，你的心跳再也没有乱过一拍。", "", true)
	_eq("core_tendon", "缝合肌腱束", "core", "缝合核心｜畸变缝合师", ["stitcher"], 6, 0, 0, "", false, "tendon", "过载肌腱",
		"攻击+6，但每次攻击有10%概率撕裂自身（流血）。", "两束不属于你的肌腱缠在你的前臂上。它们比你更想挥刀。", "", true)
	_eq("core_lung", "溺亡者之肺", "core", "缝合核心｜畸变缝合师", ["stitcher"], 0, 1, 0, "", false, "lung", "暗河呼吸",
		"每回合结束恢复4HP；装备时浸染+5。", "你学会了在水下呼吸。你也开始在梦里听见暗河的声音。", "", true, 20)
	_eq("core_clock", "钟芯·永动摆", "core", "缝合核心｜畸变缝合师", ["stitcher"], 4, 3, 3, "", false, "pendulum", "先手",
		"每回合必定最先行动；攻防敏全面提升。", "它曾是一个人偶的心。它仍在摆，只是不再为谁守门了。", "", true)
	# 事件专属
	_eq("sword_oath", "黑铁誓约大剑", "main", "主手重剑｜铁卫专属", ["guard"], 20, 0, 0, "slash", false, "oath", "兄长之誓",
		"对实体与硬壳造成巨额斩击；加雷斯在场时全队防御+2。",
		"剑身黑如沉铁，护手上缠着褪色的家徽绶带。剑脊上刻着一行小字：‘守到最后一个人。’", "", true)
	_eq("dagger_silver", "断罪银匕", "main", "主手短刃｜全员", [], 12, 0, 1, "slash", false, "dual_realm", "双界裁决",
		"白银与圣盐锻造：物理攻击可同时对实体与灵体造成稳定高额伤害。",
		"刀身泛着冷白的光，刃口嵌着细密的盐晶。握住它时，你听见枯骨的指节一根根松开。", "", true)
	_eq("bow_silver", "淬银猎弓", "main", "主手远程｜适性：游侠", ["ranger"], 14, 0, 0, "pierce", true, "silver_arrow", "破邪银簇",
		"克服普通箭矢无法伤灵的缺陷：对实体重创，同时有效杀伤灵魂体。",
		"信使的遗物。弓梢包着银片，箭簇在月光下——如果这里有月光的话——会泛出淡淡的蓝。", "", true)
	_eq("sword_reso", "共鸣长剑", "main", "主手长剑｜适性：铁卫、游侠", ["guard", "ranger"], 14, 0, 0, "slash", false, "resonance", "清音剑鸣",
		"挥砍时自带银铃般的震荡音：物理斩击可震散灵魂体并打断其强化。",
		"幻象碎裂后留在地上的长剑，剑身里仿佛封着一声没有散去的钟响。", "", true)
	_eq("hammer", "破甲战锤", "main", "主手钝器｜适性：铁卫", ["guard"], 16, 0, -1, "blunt", false, "shatter", "钟铁粉碎",
		"无视构装/硬壳类一半护甲，对重甲目标有概率眩晕。", "锤头是一整块浇铸的钟铁，敲在盐壳上会发出令人牙酸的碎裂声。", "", true)
	_eq("axe_saw", "锯齿重斧", "main", "主手重斧｜适性：铁卫、游侠", ["guard", "ranger"], 16, 0, -1, "slash", false, "serrated", "撕裂伤口",
		"对实体血肉类必定附加高额持续【流血】。", "斧刃被刻意磨成锯齿，齿缝里塞满了陈年的暗红。", "", true)


# ---------------------------------------------------------------- 怪物（V3 · 12 类 + 精英/伪装/首领）
func _mon(id: String, n: String, tags: Array, label: String, faction: String, row: int, hp: int, a: int, d: int, g: int,
		atype: String, verb: String, ai: String, desc: String, mech: String, common: Array, rare: Array,
		gmin: int, gmax: int, xp: int) -> MonsterData:
	var m := MonsterData.new()
	m.id = id
	m.name = n
	m.tags = PackedStringArray(tags)
	m.tag_label = label
	m.faction = faction
	m.row = row
	m.hp = hp
	m.atk = a
	m.defense = d
	m.agi = g
	m.attack_type = atype
	m.attack_verb = verb
	m.ai = ai
	m.description = desc
	m.mechanic = mech
	m.common_drops = PackedStringArray(common)
	m.rare_drops = PackedStringArray(rare)
	m.gold_min = gmin
	m.gold_max = gmax
	m.xp = xp
	monsters[id] = m
	return m


func _build_monsters() -> void:
	# —— 第一组：盐蚀 ——
	_mon("drifter", "盐蚀游荡者", ["flesh", "undead"], "实体/盐化", "salt", 0, 42, 9, 3, 5, "slash", "挥动盐化的手臂刮向", "drifter",
		"一具被盐霜裹满的人形，步子拖沓，每走一步就有盐渣从关节里簌簌落下。它的嘴一直张着，像在找一个说不出口的词。",
		"盐霜刮伤可致【流血】。盐蚀派系：与腐殖/怨念造物互相仇视。",
		["salt_crystal:0.5", "salt_grit:0.5", "herb:0.25"], ["dagger_rusty:0.06", "sword_guard:0.04"], 2, 6, 10)
	_mon("sentinel", "盐柱守卫", ["flesh", "shell"], "实体/重甲", "salt", 0, 78, 14, 8, 3, "blunt", "用盐柱般的臂甲砸向", "sentinel",
		"半截身体已经和盐柱长在了一起。它不追你，只是守着——直到你走进它的影子。",
		"周期性竖起【盐柱壁垒】（减伤），随后重击。惧钝器与破甲。",
		["sharp_salt:0.6", "armor_shard:0.5"], ["chain:0.08", "shield_bell:0.06"], 4, 9, 20)
	# —— 第二组：腐殖 ——
	_mon("crawler", "腐殖爬行者", ["flesh", "soft", "undead"], "实体/腐殖", "rot", 0, 48, 10, 2, 3, "blunt", "拖着腐肉拍击", "mire",
		"腐肉、苔藓和不知谁的长发缠成一团，贴着地面蠕动，留下一道腥甜的黑水。",
		"攻击附带“腐化/流血”。惧火。腐殖派系。",
		["humus_thread:0.6", "spore_sac:0.4", "bandage:0.2"], ["leather:0.08", "lantern:0.05"], 2, 6, 11)
	_mon("stalker", "菌冠潜伏体", ["soft", "flesh"], "实体/共生", "rot", 0, 65, 13, 4, 12, "slash", "从墙根阴影里窜出划向", "shroom",
		"背着一簇紫褐色发光菌伞的佝偻身形，菌丝从它的眼眶里长出来，替它看路。",
		"极高先手；受火系伤害时菌伞炸开孢子（中毒/致盲）。腐殖派系。",
		["cap:0.6", "herb:0.4", "oil:0.2"], ["bow_hunter:0.06", "leather:0.05"], 3, 7, 16)
	# —— 第三组：怨念 ——
	_mon("echo", "哀嚎残音", ["spirit"], "灵体/怨念", "rot", 1, 38, 11, 0, 7, "sonic", "尖啸着穿过", "wail",
		"没有形体，只有一声被困在走廊里三百年的哀嚎。它经过的地方，墙上的盐霜会裂开。",
		"高实抗（刀剑箭矢穿体而过）；施加【恐惧】【沉默】。",
		["sound_thread:0.6", "ash_shard:0.4", "candle:0.2"], ["bell_silver:0.08", "earplugs:0.08"], 1, 5, 13)
	_mon("shade", "断弦怨魂", ["spirit"], "灵体/执念", "rot", 1, 56, 15, 1, 8, "sonic", "拨出刺耳的弦音刺向", "bard",
		"抱着一把看不见的琴，一遍遍拨着同一根断弦。它在等一个永远不会来的结尾。",
		"物理极易打空；为敌方全体施加【鼓舞】，或令我方【命中下降】。",
		["rusty_string:0.6", "score_page:0.5", "lute:0.3", "holy_water:0.2"], ["bell_silver:0.08", "robe:0.06"], 2, 6, 18)
	# —— 第四组：发条 ——
	_mon("thrall", "锈蚀发条仆", ["shell"], "实体/构装", "salt", 0, 70, 12, 7, 4, "blunt", "用锈蚀的发条臂捶向", "thrall",
		"穿着仆役制服的发条人形，脸是一块空白的瓷。它在擦拭一张早已不存在的桌子。",
		"周期性进入【过载】（攻高防低），下一击倍增，需防御或眩晕打断。盐蚀派系。",
		["gear:0.7", "dry_spring:0.5", "goldbag:0.3"], ["axe_exec:0.08"], 3, 8, 18)
	_mon("automaton", "钟楼巡逻机偶", ["shell"], "实体/构装", "salt", 0, 95, 17, 10, 3, "blunt", "用钟锤砸向", "golem",
		"由青铜齿轮、断钟残片与铁链拧成的半人形巡逻者，胸口悬着裂纹小钟，每动一下都像在报时。",
		"极高护甲，穿刺无效；行动节奏固定（第三拍钟鸣重击）。盐蚀派系。",
		["pendulum:0.6", "lock_core:0.5", "goldbag:0.5"], ["shield_bell:0.12", "axe_exec:0.1"], 5, 12, 28)
	# —— 混合 / 畸变 / 低语 ——
	_mon("husk", "缝合尸傀", ["flesh", "undead"], "实体/畸变", "", 0, 84, 15, 5, 5, "slash", "用缝合的双臂抓向", "husk",
		"许多具身体被粗线缝成了一具。针脚很整齐——太整齐了，像是有人很耐心。",
		"抓取目标【缝住】一回合并致【流血】。无派系。",
		["tendon:0.6", "blood_sac:0.5", "bandage:0.3"], ["ring_ash:0.04", "axe_exec:0.06"], 3, 9, 24)
	_mon("nun", "烛泪修女亡灵", ["spirit", "undead"], "灵体/仪式", "rot", 1, 52, 14, 1, 6, "fire", "滴落灼热的蜡油于", "nun",
		"苍白长袍拖在石板上没有脚步声，手中捧着永不熄灭的灰白蜡烛，滴下的蜡油在空中凝成黑烟。",
		"免疫大部分物理；优先施放【沉默】或【恐惧】，削弱后排施法。",
		["black_tear:0.5", "emblem_shard:0.5", "candle:0.4", "holy_water:0.3", "scroll:0.2"],
		["prayer_book:0.07", "robe:0.08", "staff_char:0.05"], 2, 6, 18)
	_mon("penitent", "暗河溺亡者", ["flesh", "mixed", "undead"], "实体+灵体混合", "", 0, 68, 13, 4, 5, "blunt", "把冰冷的手按向", "penitent",
		"从积水里站起来的忏悔者，一半是泡胀的血肉，一半是水面上的倒影。两半都在哭。",
		"实灵混合：普通武器与圣言都只能打中一半；拖拽目标【束缚】。",
		["river_moss:0.6", "herb:0.3"], ["pendant:0.1", "compass:0.06"], 2, 7, 18)
	_mon("whisperer", "祭坛窃语者", ["spirit"], "灵体/古神低语", "rot", 1, 62, 16, 2, 7, "dark", "贴着耳廓低语", "whisper",
		"它没有脸，只有一个不断开合的、比黑暗更黑的缝。它说的话你听不懂，但你的手开始照着做。",
		"疯狂低语：【恐惧】【命中下降】，并加深浸染。",
		["whisper_bone:0.6", "taint_dust:0.5", "scroll:0.2"], ["amulet_mithril:0.05"], 3, 8, 24)
	# —— 精英 / 伪装 / 首领 ——
	var w := _mon("warden", "教团典狱长", ["flesh", "shell", "undead"], "实体/硬壳（精英）", "salt", 0, 140, 16, 8, 5, "slash", "挥动行刑者大斧劈向", "warden",
		"身披厚重锁子甲与黑铁面具，腰间挂满叮当作响的钥匙串，拖着一把沉重的行刑者大斧。",
		"“点名处决”（对低HP目标高伤），并指挥前排杂兵挡刀。",
		["key_warden:1.0", "goldbag:1.0", "bandage:0.8"], ["axe_exec:0.3", "chain:0.6", "shield_bell:0.55"], 15, 30, 60)
	w.is_elite = true
	_mon("mimic", "贪婪宝箱怪", ["flesh", "shell"], "实体/硬壳（伪装）", "", 0, 90, 15, 7, 6, "slash", "掀开箱盖一口咬住", "mimic",
		"静静蹲在角落的铁扣木箱，木纹泛着不自然的油光，一旦靠近伸手，箱盖猛然掀开露出两排密麻牙齿。",
		"偷袭触发战斗；会【缝住】目标短暂封锁其行动，掉落丰厚。",
		["goldbag:1.0", "bandage:0.7", "oil:0.6", "holy_book:0.3"], ["compass:0.6", "amulet_mithril:0.35", "prayer_book:0.25"], 30, 60, 40)
	var b := _mon("boss", "礼拜堂看守者", ["flesh", "shell"], "实体/重装构装 + 仪式守卫", "", 0, 340, 22, 12, 5, "slash", "挥动断剑斩向", "boss",
		"身披残破铁甲与褪色圣徽的巨大躯壳，胸腔内嵌着跳动的灰烬核心与裂纹古钟，挥动断剑时气浪逼人。",
		"阶段1 守望戒备；HP<50% 古钟共鸣狂暴。持有【完整安魂钟舌】可破局。",
		["key_holy:1.0", "amulet_mithril:1.0", "holy_book:1.0"], [], 40, 70, 0)
	b.is_boss = true


# ---------------------------------------------------------------- 队友
func _member(id: String, n: String, cls: String, cls_cn: String, apt: Array, row: int, hp: int, ghp: int, sp: int,
		a: int, d: int, g: int, sk: Array, eq: Dictionary, pers: String, lines: Dictionary) -> void:
	var m := PartyMemberData.new()
	m.id = id
	m.name = n
	m.class_id = cls
	m.class_cn = cls_cn
	m.apt_classes = PackedStringArray(apt)
	m.preferred_row = row
	m.base_hp = hp
	m.growth_hp = ghp
	m.base_sp = sp
	m.atk = a
	m.defense = d
	m.agi = g
	m.skills = PackedStringArray(sk)
	m.start_equip = eq
	m.personality = pers
	m.lines = lines
	members[id] = m


func _build_members() -> void:
	_member("hero", "巡夜人", "watch", "巡夜人", ["watch", "ranger"], 1, 60, 6, 2, 7, 3, 7, ["finisher"],
		{"main": "dagger_rusty"}, "无名的巡夜人。井绳断了，灯也灭了，只剩一把短匕。完完全全的普通人。", {})
	_member("gareth", "加雷斯", "guard", "铁卫", ["guard"], 0, 90, 9, 3, 9, 6, 4, ["taunt", "cleave"],
		{"main": "sword_guard", "off": "shield_wood"}, "刚硬务实，渴望以血肉之躯正面迎敌。",
		{"join": ["这把剑归你使唤了。站到我身后——别让我说第二遍。"],
		"like": ["对！就是这种实打实的触感，这才叫战斗！", "骨头碎掉的声音——好！下一个！", "这才像话。来，再硬一点！"],
		"dislike": ["该死……我的剑根本碰不到这鬼东西！别再让我对着空气乱挥了！"],
		"idle": ["你就打算让我站在这儿看着？我的剑不是用来当拐杖的！"],
		"camp": ["我兄长守的那道防线……就在这下面的某处。等这事了了，我要去找他。", "火不错。别睡死了，我守前半夜。"],
		"leave": ["够了！我不是给你挡刀的木桩！我回火盆那边去，你自己想清楚！"],
		"alien1": ["你刚才……在跟谁说话？那边什么都没有。", "有阵风从你身边绕过去了。这地方没有风。"],
		"alien2": ["我不知道你身边站着什么。我的剑对着看不见的东西出手，心里没底。"],
		"alien3": ["……你已经不是我认识的那个巡夜人了。"]})
	_member("vera", "薇拉", "ranger", "游侠", ["ranger"], 1, 56, 6, 3, 8, 3, 10, ["aimed"],
		{"main": "bow_hunter", "off": "leather"}, "冷静多疑，擅长狙杀后排脆皮与侦测陷阱。",
		{"join": ["成交。记住，我只替活人引路。"],
		"like": ["干净利落。下一个归谁？", "后面那只，归我了。", "一箭。不用谢。"],
		"dislike": ["那是木头和铁做的箭，不是圣水！你再这么指挥，我们就全得空手等死！"],
		"front": ["让一个弓手站在最前面挨揍？你是想省口粮吗？"],
		"idle": ["行，既然你觉得不需要我的眼睛，那前面拐角的陷阱你自己踩踩看。"],
		"camp": ["这地方的每一块砖我都记着。哪块会塌，哪块会咬人。", "……你睡吧。我不怎么需要睡觉。"],
		"leave": ["我早该知道……这一路只有我在算账。钱袋我拿走一半，算是利息。"],
		"alien1": ["你走路的样子变了。像是有人在你耳边打拍子。"],
		"alien2": ["昨晚我听见了‘咔哒’声，就在你睡的那一侧。我把铺盖挪远了。别介意。"],
		"alien3": ["我只替活人引路。你……不算了。"]})
	_member("aileen", "艾琳", "arcane", "秘仪师", ["arcane"], 2, 44, 5, 4, 6, 2, 5, ["warm_flame", "holy_word", "mend"],
		{"main": "staff_char"}, "敏感执着，擅长用圣言与暖光超度灵体，但容易受精神低语侵蚀。",
		{"join": ["谢谢你……我会把它们的真名，一个一个念出来。"],
		"like": ["我念出它的真名了……它正在消散！继续照亮它！", "安息吧……这次是真的。", "火还亮着。我们还亮着。"],
		"front": ["太近了……我拿不稳书页！求你让加雷斯挡在前面！"],
		"idle": ["我是不是……只会拖累你们？也许我该试试看那些被封起来的黑蜡仪式……"],
		"black": ["黑色的火……很暖和。比蜡烛暖和多了。", "它在对我说话。它说我做得很好。"],
		"camp": ["三百年前，他们也是围着这样的火盆祈祷的。然后钟就响了。", "我抄过的经文里，有一段写着如何让钟安静下来。只是缺了一样东西。"],
		"leave": ["……我需要一个人待着。火盆那边就好。"],
		"alien1": ["你身上有一种很古老的悲伤……不是你的。是谁的？"],
		"alien2": ["你看我的眼神……不像在看一个同类了。"],
		"alien3": ["我会为你祈祷的。只是……不再站在你身边了。"]})


# ---------------------------------------------------------------- 技能
func _build_skills() -> void:
	skills = {
		"finisher": {"name": "补刀", "cost": 1, "target": "enemy_melee", "spell": false, "desc": "近战追击，目标HP低于一半时伤害大幅提升"},
		"taunt": {"name": "挑衅架势", "cost": 1, "target": "self", "spell": false, "desc": "本回合减伤，并在两回合内吸引敌方近战攻击"},
		"cleave": {"name": "碎骨重劈", "cost": 1, "target": "enemy_melee", "spell": false, "desc": "钝击重劈，永久削减目标3点护甲"},
		"aimed": {"name": "穿心箭", "cost": 1, "target": "enemy_any", "spell": false, "desc": "需远程武器：高倍率精准射击，可直击后排"},
		"warm_flame": {"name": "暖焰·1环", "cost": 1, "target": "enemy_any", "spell": true, "desc": "暖焰灼烧单体，对灵体显著有效"},
		"holy_word": {"name": "圣言·2环", "cost": 2, "target": "all_enemies", "spell": true, "desc": "诵念圣言震荡敌方全体，对灵体显著有效"},
		"mend": {"name": "微光愈合·1环", "cost": 1, "target": "ally", "spell": true, "desc": "恢复单个队友HP"},
		"recite": {"name": "诵读祷告书", "cost": 1, "target": "enemy_any", "spell": true, "desc": "圣言灼魂：对灵体显著伤害并压制其低语"},
		"ring_bell": {"name": "摇响银铃", "cost": 1, "target": "all_enemies", "spell": false, "desc": "清音破念：震荡全部灵体并打断敌方强化"},
		"black_flame": {"name": "黑焰低语", "cost": 1, "target": "enemy_any", "spell": true, "desc": "禁忌：对任何形体造成暗影灼烧，异化/浸染+1"},
		"dissect": {"name": "解剖切口", "cost": 1, "target": "enemy_melee", "spell": false,
			"desc": "畸变缝合师：精准切开目标，护甲-4并致【流血】；对血肉/畸变伤害倍增"},
		# 异类协同（每场战斗每位一次，不耗法术位）
		"co_violet": {"name": "盐纱卸力", "cost": 0, "target": "self", "spell": false, "desc": "薇尔莉特：全队覆上盐纱，2回合内受到伤害-60%"},
		"co_selena": {"name": "菌丝缠绕", "cost": 0, "target": "all_enemies", "spell": false, "desc": "赛琳娜：菌丝缠住全体敌人（束缚+腐殖伤害）"},
		"co_margaret": {"name": "挽歌共鸣", "cost": 0, "target": "all_enemies", "spell": false, "desc": "玛格丽特：挽歌震荡全体，灵体受到巨额伤害"},
		"co_aurora": {"name": "钟芯校准", "cost": 0, "target": "enemy_any", "spell": false, "desc": "奥萝拉：校准破绽——目标眩晕1回合、护甲-6"},
	}


# ---------------------------------------------------------------- 异化女性
func _ab(id: String, n: String, title: String, cell: Vector2i, palette: Array, visual: String, back: String, revealed: String,
		offering: String, need_trait: String, offer_label: String, right: String, wrong: Array, violent: String,
		violent_item: String, grief: Array, capture: String, lost: String) -> void:
	var a := AberrantData.new()
	a.id = id
	a.name = n
	a.title = title
	a.cell = cell
	a.palette = PackedColorArray(palette)
	a.visual = visual
	a.backstory = back
	a.revealed = revealed
	a.offering = offering
	a.need_trait = need_trait
	a.offer_label = offer_label
	a.right_reply = right
	a.wrong_replies = PackedStringArray(wrong)
	a.violent_label = violent
	a.violent_item = violent_item
	a.grief_monsters = PackedStringArray(grief)
	a.coop_name = skills["co_" + id].name
	a.coop_desc = skills["co_" + id].desc
	a.capture_text = capture
	a.lost_text = lost
	aberrants[id] = a


func _build_aberrants() -> void:
	_ab("violet", "薇尔莉特", "盐纱圣女", Vector2i(3, 5),
		[Color("e8e4dc"), Color("b9c6d6"), Color("8a6f8f"), Color("c03a4a"), Color("f4efe6"), Color("5d6b7e")],
		"破碎的玫瑰花窗下，她双手捧着一支橙色蜡烛。银白长发垂落肩头，面容隐在暗处，只有淡青的眼眸噙着泪。盐纱在身后流淌如雾，青色裂纹沿着手臂蔓延。",
		"三百年前被献上祭坛的圣女。礼拜堂对外宣称她“自愿殉礼”，于是三百年来没有一个人为她哭过。盐寒从那天起就没有离开过她的皮肤。",
		"盐柱化作半透明的盐纱婚纱。她背对盐雾而立，长发如白银蛛丝，胸口玫瑰状的暗红裂痕隐隐发亮。\n" +
		Col.c("“他们说我是自愿的……他们都这么说……”", Col.DARK),
		"candle", "", "点燃橙色蜡烛，把暖意递给她",
		"“那不是自愿的。我知道。冷了三百年，够了。”",
		["“你的牺牲很伟大，礼拜堂会记住你。”", "“我是来取走这些盐的。”"],
		"挥刀斩开盐纱", "", ["echo", "echo"],
		"蜡烛的暖光落在盐纱上，盐粒一颗颗化成了水。她第一次转过身来。\n" + Col.c("“……原来被人知道，是这么暖的事。”", Col.DARK) +
		"\n她的指尖碰了碰你的手背。冰凉，然后不再冰凉。",
		"盐纱被刀锋撕开的瞬间，她碎成了漫天盐雾。你再也看不见她了。")
	_ab("selena", "赛琳娜", "菌冠新娘", Vector2i(5, 2),
		[Color("4b2e5a"), Color("8e5c9e"), Color("c9a2d8"), Color("6b8f4e"), Color("e6c07a"), Color("2a1f33")],
		"巨大的菌伞如新娘的冠冕，伞褶下透出幽幽青光。她面容漆黑，竖瞳安静地望着你，发光的菌丝从颈间爬到手腕，合拢的双手护着一朵小小的蘑菇。",
		"在腐殖深渊与菌丝共生了三百年的新娘。婚礼那天钟响了，所有人都跑了，只有她留在原地等。她害怕花谢，害怕凋零，更害怕再被留下一个人。",
		"暗紫菌伞化作颤动的半透明菌冠。她蹲在黑水边，一遍遍抚摸一枚生锈的铜扣，指节上的花苞开了又合。\n" +
		Col.c("“花又要谢了……这次，也没有人会留下来吗？”", Col.DARK),
		"cap", "", "献上一枚发光菌盖",
		"“我留下来。陪你看它们谢，再陪你看它们重新开。”",
		["“凋零是自然的，放手吧。”", "“别怕，我会带你回地面。”"],
		"用火油烧开菌丝", "oil", ["crawler", "crawler"],
		"她把发光菌盖别在花冠上，菌丝温柔地缠上了你的手腕，像是试探，又像是挽留。\n" + Col.c("“……那，说好了。不许先走。”", Col.DARK),
		"火舌舔上菌冠。她没有尖叫，只是很安静地、看着她的花一朵一朵烧成灰。然后她也不在了。")
	_ab("margaret", "玛格丽特", "弦骨歌姬", Vector2i(7, 8),
		[Color("2b1a1a"), Color("7a1f2b"), Color("c8963e"), Color("e8d3a0"), Color("4a3a5a"), Color("b8b8c8")],
		"橙红长发披散在绣金的黑袍上，金色竖瞳下淌着两道黑色泪痕。她微微扬起下颌，神态骄傲而孤寂。发亮的细弦自胸前垂落，系着她双手托住的那枚银铃。",
		"舞台在她唱到最后一句时戛然而止——钟响了，观众逃散。三百年来她一直在想：有没有人听懂了那最后一句挽歌。",
		"刺耳的刮擦声剥去杂音，化作一声凄美的女高音尾调。她倚着断柱而坐，暗红泪妆骄傲而孤寂，背后的银色骨弦随呼吸轻颤。\n" +
		Col.c("“最后一句……你听见了吗？还是你也要走？”", Col.DARK),
		"lute", "requiem", "摇响安魂银铃，献上断弦木琴",
		"“……而我在灰烬里，仍为你留着最后一个音。”",
		["“唱得很好，但戏已经散场了。”", "“我听不懂，但我会鼓掌。”"],
		"扯断她背后的骨弦", "", ["shade", "echo"],
		"银铃与断弦同时响起。她怔住了，然后笑了——骄傲地、带着泪地——把那最后一个音唱完了。\n" +
		Col.c("“三百年。终于有人接住了。”", Col.DARK) + "\n骨弦轻轻绕上你的指节，像一枚戒指。",
		"骨弦崩断的声音很轻。她最后一句没有唱完，就再也没有了。")
	_ab("aurora", "奥萝拉", "钟芯人偶", Vector2i(9, 4),
		[Color("3a3028"), Color("b08d57"), Color("d9c7a8"), Color("1c1c22"), Color("7d8a96"), Color("f2e6d0")],
		"巨大的钟面悬在她头顶，两侧立柱缀满黄铜齿轮。她梳着两条黑色长辫，漆黑的眼中只有一线白瞳，平静地注视前方，双手将一枚齿轮怀表紧紧按在胸口。",
		"恪守三百年门禁与守望指令的发条人偶。没有人告诉过她可以停下，也没有人说过一句“辛苦了”。她缺了一枚齿轮，钟摆每摆三下就会卡一下。",
		"锈架褪壳，显露出维多利亚瓷偶的轮廓。她端坐在阴影里，黑曜石眼眸平静地凝视虚空，胸口镂空的黄铜窗内，微型钟摆固执地摆动——咔。咔。卡。\n" +
		Col.c("“门禁时间已过。请出示……请……出示……”", Col.DARK),
		"gear", "", "献上青铜齿轮，替她校准钟芯",
		"“三百年，你守住了这扇门。辛苦了。可以休息一下了。”",
		["“你只是一台坏掉的机器。”", "“门已经没有意义了，别守了。”"],
		"拆下她的钟芯，作为缝合核心", "", ["automaton"],
		"齿轮咬合的一瞬，钟摆不再卡顿。她眨了眨眼——人偶本不该会眨眼。\n" + Col.c("“……指令更新。新的守望对象：你。”", Col.DARK) +
		"\n她站起来，向你行了一个三百年前的礼。",
		"你把钟芯从黄铜窗里取了出来。它在你掌心里摆了三下，然后，她的眼睛暗了下去。")


# ---------------------------------------------------------------- 事件
func _ev(id: String, title: String, text: String, choices: Array) -> void:
	var e := StoryEventData.new()
	e.id = id
	e.title = title
	e.text = text
	var arr: Array = []
	for c in choices:
		arr.append({"id": c[0], "label": c[1]})
	e.choices = arr
	events[id] = e


func _build_events() -> void:
	_ev("intro", "坠落",
		"井绳在你头顶断裂的声音，比坠地的疼痛更早抵达。\n你仰面躺在潮湿的石板上。灰白天光从十几丈高的井口漏下来，照着一只翻倒的火盆和半截残破圣坛。手边只剩一把【生锈短匕】。\n壁龛里刻着一行被摸得发亮的字：\n[i]“别信钟声，别碰黑蜡，找到活人就拉上他们。”[/i]\n你只是个普通人。远处，有什么东西在缓慢地、规律地——敲。",
		[["up", "撑着石板站起来"]])
	_ev("reversal", "时间逆转",
		"你的指尖碰到了那只眼。\n它没有眼睑，也从不眨。下一刻，钟声倒着响了起来——咚，咚，咚——每一声都把你往回拽一步。火光倒流回火盆，血倒流回伤口，台阶一级一级往你脚下退。\n\n井绳在你头顶断裂的声音，比坠地的疼痛更早抵达。\n你仰面躺在潮湿的石板上。灰白天光。翻倒的火盆。半截残破圣坛。\n\n——又一次。",
		[["look", "睁开眼睛"]])
	_ev("awaken", "觉醒：畸变缝合师",
		"掌心的印记在发烫。\n石缝里浮出了你从没见过的纹路，像缝合线，像经络，像一张铺满整座地下室的网。火光边缘映出几道锁在黑暗深处的凄美剪影——盐纱、菌冠、骨弦、钟摆——她们在低语，而你第一次听懂了。\n\n你低头，发现手里握着一把【缝合手术刀】。刀柄上缠着你自己的头发。\n\n" +
		Col.c("【隐藏职业觉醒：畸变缝合师】", Col.WEAK) + "\n· 武器多向融合（锻造 / 注能 / 疯狂·浸染）\n· 怪物两两拼合（拆解素材，缝出不稳定的造物）\n· 浸染视角：看见她们——代价是，人类会渐渐看不懂你\n· 新槽位：【缝合核心】",
		[["accept", "握紧手术刀"]])
	_ev("gareth", "锈蚀铁栅栏",
		"锈蚀的铁栅栏后蜷缩着一个披着半截锁子甲的高大男人，左肩卡在塌落的石梁下，右手仍死死拄着一柄【锈蚀铁卫阔剑】。栅栏门口，一具披满盐霜的人形倚墙而立，嘴一直张着。\n男人抬起头，嗓音像砂纸：\n" + Col.c("“上面派来的？还是来捡尸体的？只要帮我撬开石梁、或者先替我挡住门口这东西，我这把剑就归你使唤。”", Col.TALK),
		[["heal", "用草药或绷带替他止血，合力推开石梁"], ["fight", "拔出武器，替他解决门口的盐蚀游荡者"], ["leave", "暂且离开"]])
	_ev("vera", "倾倒书架与暗影",
		"倾倒的书架像一道斜坡，霉烂的经卷散落一地。你刚迈出一步，就感到眉心一凉——书架顶上，一支箭尖正对着你。\n片刻后，裹着深色斗篷的女子翻落下来，落地无声：\n" + Col.c("“别出声，下面那些东西耳朵灵得很。我箭袋快空了，但我知道东边祭坛的暗道怎么走。带上我，我帮你盯死那些藏在暗处的东西。”", Col.TALK),
		[["share", "分给她一份补给（苦艾止血草 / 灰烬火油瓶）"], ["promise", "承诺平分之后的战利品"], ["leave", "摇头离开"]])
	_ev("aileen", "烛泪偏殿",
		"偏殿里烛泪堆成了小丘。石桌旁，一个年轻女子用颤抖的手指护着一截快要燃尽的【橙色蜡烛】，面前摊着半本烧焦的【残破圣书】。两道苍白的修女亡灵在她周围无声地绕圈，每绕一圈，烛火就矮一分。\n" + Col.c("“它们在重复三百年前的祷词……如果火灭了，我也变成它们那样。如果你有蜡烛、圣书，或者愿意替我挡住怨灵，我可以把仪式破绽念出来。”", Col.TALK),
		[["candle", "点燃一支橙色蜡烛，续上她的火"], ["book", "把残破圣书递给她"], ["fight", "挡在她身前，击退修女亡灵"], ["leave", "悄悄退开"]])
	_ev("corpse", "倒毙的巡夜人",
		"死胡同的墙角歪坐着一具尸体，穿着和你一模一样的巡夜人制服。他的提灯碎了一地，盐霜已经爬上了他的睫毛。他右手攥得很紧。",
		[["search", "掰开他的手，搜查遗物"], ["leave", "合上他的眼睛，离开"]])
	_ev("lore_w", "壁龛残迹",
		"壁龛深处密密麻麻刻满了名字，越往下越潦草。最后一行写着：\n[i]“我们点燃了第七支蜡烛，钟声却从地底传来。主教说那是赐福。主教在说谎。”[/i]\n龛底压着一小束草药，用细麻绳捆得很仔细。",
		[["take", "记下这些，继续前进"]])
	_ev("lore_m", "钟楼残碑",
		"半截石碑斜插在盐层里，碑文被人用刀刮过，仍能辨认：\n[i]“……主教将钟舌带入忏悔之室，以钟壁封之。持青火者，得见其门。持暖光者，得其所托……”[/i]\n碑脚下有一只没被人发现的粗陶瓶。",
		[["take", "记下这些，继续前进"]])
	_ev("lore_e", "焦黑讲经台",
		"讲经台被烧得只剩骨架，台面上的经文却诡异地完好：\n[i]“看守者以钟为心。钟缺其舌，则共鸣狂乱，刀剑过其身如过雾。钟舌归位，守者当醒。”[/i]\n讲经台的暗格里放着一只冰凉的玻璃瓶。",
		[["take", "记下这些，继续前进"]])
	_ev("chest", "钟形徽记宝箱", "一只包着铁皮的旧木箱，锁扣上刻着礼拜堂的钟形徽记。箱盖缝隙里有淡淡的鲸油味。",
		[["key", "用古旧黄铜钥匙打开"], ["pry", "用刀刃撬锁（敏捷检定，失败会触发毒针）"], ["leave", "离开"]])
	_ev("mimic", "铁扣木箱", "角落里静静蹲着一只铁扣木箱，木纹泛着不自然的油光。箱子旁边没有灰尘。",
		[["open", "伸手打开箱盖"], ["strike", "先发制人，一刀劈下去"], ["leave", "离它远点"]])
	_ev("warden", "钥匙声响处",
		"叮当、叮当——钥匙串碰撞的声音在拐角停下。一个身披锁子甲、戴着黑铁面具的巨汉拖着一柄行刑者大斧转过身来，身后的阴影里还跟着他的看守。\n" + Col.c("“又一个越狱的。排好队，一个一个来。”", Col.ENEMY),
		[["fight", "迎战教团典狱长"], ["leave", "后撤"]])
	_ev("collapse", "坍塌前夕的宝箱抉择",
		"典狱长的躯体砸在地上的瞬间，头顶的石梁发出一声长长的呻吟。碎石如雨。\n你只来得及扑向一侧——左边是一只铁皮箱，右边是典狱长掉落的一本皮面手札。",
		[["chest", "扑向铁皮箱"], ["notes", "抢下皮面手札"]])
	_ev("vault", "典狱长密室",
		"地牢暗门后是一间低矮的石室。架子上整齐码放着被没收的物件，每一件都系着写有罪名的布条：‘私藏圣物’、‘夜间诵经’、‘拒绝聆听钟声’。",
		[["take", "收下这些物件"]])
	_ev("confessional", "钟壁后的忏悔室",
		"钟壁后是一间狭窄的忏悔室。帘幕早已烂成黑絮，一具披着主教法衣的枯骨跪坐其中，十指紧紧扣着一枚【钟舌】——铜色温润，没有一丝盐锈。\n空气在这里格外安静，安静得像是有什么在等你开口。",
		[["aileen", "让艾琳点燃橙色蜡烛，为主教超度"], ["force", "强行掰开枯骨的手指"], ["leave", "退出忏悔室"]])
	_ev("stele", "溺水石碑与誓言剑冢",
		"积水没过脚踝，越往里越深。一块半沉的石碑立在水中，碑前斜插着一柄黑铁大剑，剑柄上缠着褪色的家徽绶带。碑文被水泡得模糊：‘守到最后一个人’。",
		[["encourage", "鼓励加雷斯拔出兄长的佩剑"], ["pull", "自己试着拔剑"], ["leave", "离开积水"]])
	_ev("black_altar", "黑蜡低语祭坛",
		"黑暗回廊的墙面上，黑蜡正一行一行地渗出来，凝成文字：\n" + Col.c("[i]“献上你们的光，我们给你更暖的火。”[/i]", Col.DARK) + "\n石台中央摆着一本用黑蜡编织封皮的法典。你听见有人在轻声叫你的名字——用的是你母亲的声音。",
		[["offer", "顺从低语：献上一件圣物或照明物"], ["burn", "用圣水 / 橙色蜡烛烧毁黑蜡（将引来守护者）"], ["leave", "捂住耳朵，快步走过"]])
	_ev("messenger", "墙缝里的垂死信使",
		"墙缝里伸出一只手，抓住了你的脚踝——不是怪物。一个浑身盐霜的信使被卡在两块塌落的砖石之间，嘴唇裂得发紫。\n" + Col.c("“水……或者药……我有东西可以换……”", Col.TALK),
		[["help", "用苦艾止血草或粗麻绷带救治他"], ["break", "强行挣脱，继续赶路"]])
	_ev("merchant", "贪婪黑商的提灯影子",
		"火盆的光照不到的地方，一盏提灯的影子先于人走了出来。影子的主人裹着油布斗篷，笑声像钱币在袋子里滚。\n" + Col.c("“苦战之后，总要些趁手的家伙。三十枚金币，或者一件你用不上的装备——童叟无欺。”", Col.TALK),
		[["hammer", "支付30金币：破甲战锤"], ["book", "支付30金币：圣言祷告书"], ["trade", "用一件闲置装备交换"], ["sell", "把杂物卖给他"],
		["threat", "拔刀威胁他交出货物"], ["leave", "离开"]])
	_ev("hallucination", "低语回廊的幻觉试炼",
		"走廊尽头站着加雷斯。你回头——加雷斯也站在你身后。\n两个加雷斯同时开口，连呼吸的节奏都一模一样：\n" + Col.c("“它是假的。砍了它。”", Col.TALK),
		[["light", "点燃橙色蜡烛 / 摇响安魂银铃，照出真相"], ["front", "攻击前方的加雷斯"], ["back", "攻击身后的加雷斯"], ["close", "闭上眼，后退"]])
	_ev("parting", "沉没祭坛门前 · 决裂",
		"虚掩的铁门渗出灰烬与铁锈味。\n空气凝重得像要结冰。你回过头——加雷斯、薇拉、艾琳站在三步之外，那三步像一道深渊。他们的眼神里只剩陌生与决绝。",
		[["let_go", "什么也不说"]])
	_ev("boss", "礼拜堂深处",
		"礼拜堂最深处，一具巨大的铁甲躯壳跪在破碎的祭坛前。褪色的圣徽贴在它的胸甲上；胸腔里，一颗灰烬核心正随着裂纹古钟一同跳动。\n它站了起来。断剑拖过石板，火星溅进黑暗。\n" + Col.c("“……归还……证物……否则……安魂……永不落幕……”", Col.ENEMY),
		[["fight", "迎战礼拜堂看守者"], ["leave", "暂且退回"]])
	_ev("boss_after", "钟声之后",
		"看守者轰然倒下。胸腔里的古钟发出最后一声闷响，然后沉寂。\n你从它的残甲中取下【圣徽钥匙】。灰烬核心仍在微弱地跳动，像在等待新的主人。",
		[["crown", "转身背对井口，握住她们的手"], ["ash", "接过灰烬核心——成为古钟新的主人"], ["ash_aileen", "看着艾琳走向古钟"],
		["oath", "跟随加雷斯，顺着地下暗河继续前行"], ["return", "带着圣徽钥匙，返回西侧井口"]])
