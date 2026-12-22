class_name Badge
## 成就徽章：一顆圓，中間一個圖案。拿到的是黃底深色圖案，還沒拿到的是暗底淡線。
## 圖案全部用線和色塊畫，跟遊戲裡的道具同一種做法。icon 是數字就直接寫數字。

const YELLOW := Color("ffca52")
const CREAM := Color("f5e8d1")
const INK := Color("0f1b26")
const OFF_FILL := Color("141c28")


static func draw(c: CanvasItem, font: Font, at: Vector2, r: float, icon: String, on: bool) -> void:
	var ink := INK if on else Color(CREAM, 0.42)
	if on:
		c.draw_circle(at, r, YELLOW)
	else:
		c.draw_circle(at, r, OFF_FILL)
		c.draw_arc(at, r, 0.0, TAU, 40, Color(CREAM, 0.35), 2.0, true)
	var u := r / 26.0   # 圖案照半徑 26 設計
	var w := 3.2 * u
	match icon:
		"shield":
			c.draw_colored_polygon(_shield(at, 1.5 * u), ink)
		"shield2":
			c.draw_colored_polygon(_shield(at, 1.5 * u), ink)
			var cut := YELLOW if on else OFF_FILL
			c.draw_line(at + Vector2(-5, -6) * u, at + Vector2(1, 0) * u, cut, 2.6 * u, true)
			c.draw_line(at + Vector2(1, 0) * u, at + Vector2(-3, 8) * u, cut, 2.6 * u, true)
		"shields":
			c.draw_colored_polygon(_shield(at + Vector2(-8, 0) * u, 1.05 * u), ink)
			c.draw_colored_polygon(_shield(at + Vector2(8, 0) * u, 1.05 * u), ink)
		"graze", "graze2":
			# 一隻角色，旁邊一根尖刺貼著飛過去
			c.draw_circle(at + Vector2(-5, 5) * u, 7.0 * u, ink)
			_spike(c, at + Vector2(6, -7) * u, Vector2(1, 1).normalized(), 9.0 * u, ink)
			if icon == "graze2":
				_spike(c, at + Vector2(12, 3) * u, Vector2(1, 1).normalized(), 6.0 * u, ink)
		"gem":
			c.draw_colored_polygon(_diamond(at, 11.0 * u), ink)
		"bare":
			c.draw_polyline(_diamond(at, 10.0 * u, true), ink, w * 0.8, true)
			c.draw_line(at + Vector2(-12, 12) * u, at + Vector2(12, -12) * u, ink, w, true)
		"rays":
			for k in 8:
				var ray := Vector2.from_angle(k * TAU / 8.0)
				c.draw_line(at + ray * 5.0 * u, at + ray * 14.0 * u, ink, w, true)
		"dead":
			for sx: float in [-7.0, 7.0]:
				var e := at + Vector2(sx, 0) * u
				c.draw_line(e + Vector2(-4, -4) * u, e + Vector2(4, 4) * u, ink, w, true)
				c.draw_line(e + Vector2(4, -4) * u, e + Vector2(-4, 4) * u, ink, w, true)
		"near":
			# 差一小段就繞滿的圈
			c.draw_arc(at, 11.0 * u, -PI * 0.5 + 0.55, -PI * 0.5 + TAU, 32, ink, w, true)
		"again":
			c.draw_arc(at, 10.0 * u, -PI * 0.25, PI * 1.35, 28, ink, w, true)
			var tip := at + Vector2.from_angle(-PI * 0.25) * 10.0 * u
			c.draw_colored_polygon(PackedVector2Array([
				tip + Vector2(-7, -5) * u, tip + Vector2(5, -3) * u, tip + Vector2(-3, 7) * u]), ink)
		"clock":
			c.draw_arc(at, 12.0 * u, 0.0, TAU, 32, ink, w * 0.8, true)
			c.draw_line(at, at + Vector2(0, -8) * u, ink, w, true)
			c.draw_line(at, at + Vector2(6, 2) * u, ink, w, true)
		"halves":
			# 遊戲名字那一個：一半藍綠、一半橘紅
			var left := Game.PLAYER_COLORS[0] if on else Color(CREAM, 0.42)
			var right := Game.PLAYER_COLORS[1] if on else Color(CREAM, 0.22)
			c.draw_circle(at, 13.0 * u, INK if on else OFF_FILL)
			c.draw_colored_polygon(_half(at, 11.0 * u, PI * 0.5 + 0.2), left)
			c.draw_colored_polygon(_half(at, 11.0 * u, -PI * 0.5 + 0.2), right)
		_:
			var px := int([24.0, 24.0, 22.0, 18.0, 15.0][mini(icon.length(), 4)] * u)
			var size := font.get_string_size(icon, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
			c.draw_string(font, at + Vector2(-size.x * 0.5, px * 0.36), icon, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


static func _shield(p: Vector2, k: float) -> PackedVector2Array:
	return PackedVector2Array([
		p + Vector2(0, -9) * k, p + Vector2(8, -6) * k, p + Vector2(8, 1) * k,
		p + Vector2(0, 10) * k, p + Vector2(-8, 1) * k, p + Vector2(-8, -6) * k,
	])


static func _diamond(p: Vector2, r: float, closed := false) -> PackedVector2Array:
	var pts := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
	if closed:
		pts.append(pts[0])
	return pts


static func _spike(c: CanvasItem, p: Vector2, dir: Vector2, length: float, col: Color) -> void:
	var n := dir.orthogonal()
	c.draw_colored_polygon(PackedVector2Array([
		p + dir * length, p + n * length * 0.38, p - dir * length * 0.6, p - n * length * 0.38]), col)


## 半個圓，from 是直邊開始的角度
static func _half(p: Vector2, r: float, from: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 17:
		pts.append(p + Vector2.from_angle(from + PI * k / 16.0) * r)
	return pts
