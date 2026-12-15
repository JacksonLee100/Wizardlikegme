class_name Minimap
extends Control
## 网格线框小地图：已探明格、墙壁、门、事件标记与当前朝向箭头

var dungeon: DungeonMap
const CELL := 22
const ORIGIN := Vector2(12, 12)

const C_FLOOR := Color("23212a")
const C_WALL := Color("9a8c6c")
const C_DOOR := Color("c08a3e")
const C_GRID := Color("2e2b33")
const C_PLAYER := Color("f0c05a")
const C_MARK := Color("e5675a")
const C_CAMP := Color("e08a3a")


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("0f0e12"))
	if dungeon == null:
		return
	var font := get_theme_default_font()
	for y in DungeonMap.H:
		for x in DungeonMap.W:
			var r := Rect2(ORIGIN + Vector2(x, y) * CELL, Vector2(CELL, CELL))
			draw_rect(r, C_GRID, false, 1.0)
	for y in DungeonMap.H:
		for x in DungeonMap.W:
			var p := Vector2i(x, y)
			if not GS.is_explored(p):
				continue
			var tl := ORIGIN + Vector2(x, y) * CELL
			draw_rect(Rect2(tl + Vector2(1, 1), Vector2(CELL - 2, CELL - 2)), C_FLOOR)
			# 墙
			for d in 4:
				var to: Vector2i = p + DungeonMap.DIRS[d]
				var ch := dungeon.char_at(to)
				var open := dungeon.is_open(p, d)
				var col := C_WALL
				if open and ch in ["D", "L", "O", "H"]:
					var locked: bool = (ch == "D" and not GS.flags.get("gate_open", false)) or (ch == "L" and not GS.flags.get("dungeon_open", false)) \
						or (ch == "O" and not GS.flags.get("shortcut_open", false))
					if locked:
						col = C_DOOR
					else:
						continue
				elif open:
					continue
				var a := tl
				var b := tl
				match d:
					0:
						b = tl + Vector2(CELL, 0)
					1:
						a = tl + Vector2(CELL, 0)
						b = tl + Vector2(CELL, CELL)
					2:
						a = tl + Vector2(0, CELL)
						b = tl + Vector2(CELL, CELL)
					3:
						b = tl + Vector2(0, CELL)
				draw_line(a, b, col, 2.0)
			# 标记
			var ch0 := dungeon.char_at(p)
			var center := tl + Vector2(CELL, CELL) * 0.5
			if ch0 == "S":
				draw_circle(center, 5.0, C_CAMP)
			else:
				var mk := dungeon.marker(p).strip_edges()
				if mk != "" and font != null:
					var txt := "!" if mk == "[!]" else "?"
					if ch0 == "X" and mk == "[!]":
						txt = "X"
					if mk == "[✦]":
						draw_circle(center, 6.0, Color(0.75, 0.45, 0.9, 0.35))
						draw_string(font, tl + Vector2(6, 16), "✦", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("c9a0ff"))
						continue
					draw_string(font, tl + Vector2(7, 16), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, C_MARK if txt != "?" else C_DOOR)
	# 玩家
	var pc := ORIGIN + Vector2(GS.pos.x, GS.pos.y) * CELL + Vector2(CELL, CELL) * 0.5
	var dir: Vector2 = Vector2(DungeonMap.DIRS[GS.facing])
	var perp := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array([pc + dir * 8, pc - dir * 6 + perp * 6, pc - dir * 6 - perp * 6])
	draw_colored_polygon(pts, C_PLAYER)
