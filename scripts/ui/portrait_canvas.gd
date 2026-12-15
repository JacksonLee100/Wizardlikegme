class_name PortraitCanvas
extends Control
## 浸染图鉴的人物立绘：若存在 res://art/portraits/<id>.png 则直接显示；
## 否则以确定性随机笔触程序化绘制一幅“暗黑油画风”的半身像（占位，便于后续替换为正式美术）。

var aberrant: AberrantData
var state: String = "seen"     # seen / captured / lost
var _tex: Texture2D


func _init() -> void:
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func show_for(a: AberrantData, st: String) -> void:
	aberrant = a
	state = st
	_tex = null
	var path := "res://art/portraits/%s.png" % a.id
	if ResourceLoader.exists(path):
		_tex = load(path)
	queue_redraw()


func _pal(i: int) -> Color:
	if aberrant == null or aberrant.palette.is_empty():
		return Color("444")
	return aberrant.palette[i % aberrant.palette.size()]


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color("0a090c"))
	if aberrant == null:
		return
	if _tex != null:
		# 等比缩放并居中，画框贴合画面
		var area := r.grow(-10)
		var ts := _tex.get_size()
		var fit := ts * minf(area.size.x / ts.x, area.size.y / ts.y)
		var pic := Rect2(area.position + (area.size - fit) * 0.5, fit)
		draw_texture_rect(_tex, pic, false)
		if state == "lost":
			_lost_overlay(pic)
		_frame(pic.grow(10))
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(aberrant.id)
	var w := size.x
	var h := size.y
	# 1. 底色：暗部大笔触（油画厚涂感）
	for i in 260:
		var c := _pal(0).darkened(rng.randf_range(0.55, 0.85))
		c.a = rng.randf_range(0.25, 0.6)
		_stroke(rng, Vector2(rng.randf() * w, rng.randf() * h), rng.randf_range(18, 60), rng.randf_range(6, 16), c)
	# 2. 背光：人物身后的光晕（伦勃朗式侧光）
	var glow := _pal(2)
	for i in 14:
		var gc := glow
		gc.a = 0.05
		draw_circle(Vector2(w * 0.55, h * 0.38), w * (0.55 - i * 0.03), gc)
	# 3. 人物剪影：肩、颈、头
	var cx := w * 0.5
	var head := Vector2(cx, h * 0.36)
	var body := _pal(1).darkened(0.35)
	var shoulders := PackedVector2Array([Vector2(cx - w * 0.42, h), Vector2(cx - w * 0.34, h * 0.68), Vector2(cx - w * 0.12, h * 0.56),
		Vector2(cx + w * 0.12, h * 0.56), Vector2(cx + w * 0.34, h * 0.68), Vector2(cx + w * 0.42, h)])
	draw_colored_polygon(shoulders, body)
	var skin := Color("d9c4b0").lerp(_pal(4), 0.25)
	if aberrant.id == "aurora":
		skin = Color("e9e1d4")   # 瓷
	draw_rect(Rect2(cx - w * 0.05, h * 0.44, w * 0.1, h * 0.14), skin.darkened(0.45))
	_ellipse(head, Vector2(w * 0.12, h * 0.12), skin.darkened(0.35))
	# 脸部受光面（左上侧光）
	_ellipse(head + Vector2(w * 0.025, -h * 0.01), Vector2(w * 0.085, h * 0.095), skin.darkened(0.05))
	# 头发 / 头饰暗部
	var hair := _pal(0).darkened(0.2) if aberrant.id != "violet" else Color("dcdde2")
	for i in 40:
		var hp := head + Vector2(rng.randf_range(-w * 0.15, w * 0.15), rng.randf_range(-h * 0.13, h * 0.1))
		if absf(hp.x - head.x) < w * 0.07 and hp.y > head.y - h * 0.08:
			continue
		var hc := hair
		hc.a = 0.6
		_stroke(rng, hp, rng.randf_range(12, 30), rng.randf_range(3, 6), hc)
	# 胸口的标志色（薇尔莉特的玫瑰裂痕 / 玛格丽特的暗红泪妆等）
	var mark := _pal(3) if aberrant.id == "violet" else _pal(1)
	mark.a = 0.85
	if aberrant.id == "violet":
		for i in 5:
			draw_line(Vector2(cx, h * 0.63), Vector2(cx + rng.randf_range(-18, 18), h * 0.63 + rng.randf_range(-16, 16)), mark, 2.5)
	elif aberrant.id == "margaret":
		draw_line(head + Vector2(-w * 0.04, h * 0.01), head + Vector2(-w * 0.045, h * 0.06), Color("7a1f2b"), 3)
	# 4. 衣褶笔触
	for i in 120:
		var p := Vector2(cx + rng.randf_range(-w * 0.38, w * 0.38), rng.randf_range(h * 0.6, h))
		var c2 := _pal(1).lerp(_pal(0), rng.randf()).darkened(rng.randf_range(0.1, 0.5))
		c2.a = 0.55
		_stroke(rng, p, rng.randf_range(10, 34), rng.randf_range(3, 7), c2)
	# 5. 各自的异化母题
	match aberrant.id:
		"violet":   # 盐纱：自头顶垂落的半透明白纱 + 盐晶
			for i in 46:
				var x := cx + rng.randf_range(-w * 0.3, w * 0.3)
				var c3 := Color(0.93, 0.92, 0.88, rng.randf_range(0.08, 0.22))
				draw_line(Vector2(x, h * 0.2), Vector2(x + rng.randf_range(-30, 30), h), c3, rng.randf_range(2, 6))
			for i in 40:
				_crystal(Vector2(rng.randf() * w, rng.randf_range(h * 0.55, h)), rng.randf_range(3, 9), Color(0.95, 0.95, 0.9, 0.7))
		"selena":   # 菌冠：头顶的发光菌盖 + 菌丝
			for i in 7:
				var cp := head + Vector2(rng.randf_range(-w * 0.16, w * 0.16), -h * rng.randf_range(0.09, 0.17))
				var cc := _pal(2)
				cc.a = 0.25
				draw_circle(cp, rng.randf_range(16, 26), cc)
				_ellipse(cp, Vector2(rng.randf_range(12, 22), rng.randf_range(6, 10)), _pal(2).lightened(0.2))
			for i in 60:
				var a0 := Vector2(cx + rng.randf_range(-w * 0.3, w * 0.3), rng.randf_range(h * 0.5, h))
				var pts := PackedVector2Array([a0])
				for k in 5:
					pts.append(pts[-1] + Vector2(rng.randf_range(-14, 14), rng.randf_range(-18, 4)))
				draw_polyline(pts, Color(0.85, 0.82, 0.7, 0.22), 1.2)
		"margaret": # 弦骨：背后张开的骨质琴弦
			for i in 9:
				var bx := cx + (i - 4) * w * 0.07
				draw_line(Vector2(bx, h * 0.12), Vector2(cx + (i - 4) * w * 0.02, h * 0.6), Color(0.88, 0.84, 0.74, 0.7), 4)
				draw_line(Vector2(bx, h * 0.12), Vector2(bx + (i - 4) * 6, h * 0.95), Color(0.8, 0.8, 0.85, 0.35), 1)
			for i in 30:
				var c4 := _pal(0).lightened(0.2)
				c4.a = 0.4
				_stroke(rng, Vector2(rng.randf() * w, rng.randf_range(0, h * 0.3)), 30, 3, c4)
		"aurora":   # 钟芯：胸口外露的齿轮与钟摆
			var core := Vector2(cx, h * 0.72)
			_gear(core, w * 0.09, 12, _pal(2))
			_gear(core + Vector2(w * 0.12, -h * 0.05), w * 0.05, 9, _pal(2).darkened(0.2))
			_gear(core + Vector2(-w * 0.11, h * 0.04), w * 0.06, 10, _pal(2).darkened(0.35))
			draw_line(core, core + Vector2(w * 0.04, h * 0.2), Color(0.85, 0.7, 0.4), 3)
			draw_circle(core + Vector2(w * 0.04, h * 0.2), 8, Color(0.85, 0.7, 0.4))
			# 瓷面裂纹
			for i in 6:
				var p0 := head + Vector2(rng.randf_range(-20, 20), rng.randf_range(-20, 20))
				draw_line(p0, p0 + Vector2(rng.randf_range(-25, 25), rng.randf_range(-25, 25)), Color(0.1, 0.08, 0.06, 0.8), 1.5)
	# 6. 眼：低垂的高光
	var eye_c := _pal(2).lightened(0.4)
	draw_line(head + Vector2(-w * 0.05, 0), head + Vector2(-w * 0.015, h * 0.004), eye_c, 2)
	draw_line(head + Vector2(w * 0.02, h * 0.004), head + Vector2(w * 0.055, 0), eye_c, 2)
	# 7. 釉面高光与暗角
	for i in 80:
		var hc := Color(1, 0.95, 0.85, rng.randf_range(0.02, 0.07))
		_stroke(rng, Vector2(rng.randf() * w, rng.randf() * h * 0.7), rng.randf_range(10, 30), 2, hc)
	for i in 18:
		var vc := Color(0, 0, 0, 0.06)
		draw_rect(Rect2(i * 3, i * 3, w - i * 6, h - i * 6), vc, false, 8)
	if state == "lost":
		_lost_overlay(r)
	_frame(r)


## 永失：画面压暗，并划上一道暗红裂痕
func _lost_overlay(r: Rect2) -> void:
	draw_rect(r, Color(0, 0, 0, 0.55))
	draw_line(r.position + r.size * Vector2(0.15, 0.1), r.position + r.size * Vector2(0.85, 0.9), Color(0.6, 0.1, 0.1, 0.8), 3)


func _frame(r: Rect2) -> void:
	draw_rect(r.grow(-2), Color("6b5530"), false, 4)
	draw_rect(r.grow(-8), Color("2a2116"), false, 2)


func _stroke(rng: RandomNumberGenerator, p: Vector2, length: float, width: float, c: Color) -> void:
	var ang := rng.randf_range(-0.6, 0.6) + (PI / 2 if rng.randf() < 0.3 else 0.0)
	var d := Vector2(cos(ang), sin(ang)) * length * 0.5
	draw_line(p - d, p + d, c, width)
	var c2 := c.lightened(0.1)
	c2.a *= 0.5
	draw_line(p - d * 0.8 + Vector2(0, -1), p + d * 0.6 + Vector2(0, -1), c2, width * 0.4)


func _ellipse(center: Vector2, radius: Vector2, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		pts.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	draw_colored_polygon(pts, c)


func _crystal(p: Vector2, s: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 1.6), p + Vector2(s * 0.6, 0), p + Vector2(0, s), p + Vector2(-s * 0.6, 0)]), c)


func _gear(center: Vector2, rad: float, teeth: int, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in teeth * 2:
		var a := TAU * i / (teeth * 2.0)
		var rr := rad if i % 2 == 0 else rad * 0.8
		pts.append(center + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, c)
	draw_circle(center, rad * 0.3, Color(0.08, 0.06, 0.05))
