class_name LookSplit
extends Look
## 樣式「一分為二」：畫面沿一條斜線切成左冷右暖兩個世界，場地跨在線上。
## 全部是實心色塊，沒有發光、沒有漸層。

# 每一套：左邊的底色、右邊的底色。左邊永遠冷色、右邊永遠暖色，亮度都壓在兩成上下
const PALETTES: Array = [
	[Color("0b2531"), Color("31131c")],   # 開局 藍綠｜酒紅
	[Color("0b1f3a"), Color("371a10")],   # 10 秒 深藍｜磚紅
	[Color("0a2b2a"), Color("36101c")],   # 20 秒 墨綠｜莓紅
	[Color("111f42"), Color("3a1d0d")],   # 30 秒 靛藍｜鏽褐
	[Color("0a2926"), Color("31141f")],   # 45 秒 深綠｜酒紅
	[Color("0a2730"), Color("3a1016")],   # 60 秒 深青｜正紅
	[Color("0d2040"), Color("35190f")],   # 90 秒 寶藍｜褐紅
	[Color("0e222c"), Color("2e151a")],   # 120 秒 灰藍｜灰紅
]
const LOOP_FROM := 1
# 中線每拿到一個成就轉到下一個角度（度，從垂直算起，正的是上面往右倒）
const ANGLES: Array[float] = [7.0, -10.0, 14.0, -6.0, 11.0, -14.0, 8.0, -9.0]
const SWAY := 1.5                 # 中線平常左右擺幾度
const WIPE_TIME := 0.9            # 換色的圓從場地中間擴到畫面外要幾秒
const WIPE_REACH := 1200.0
const HOLE := 0.68                # 場地和搖桿底盤比兩邊的底色暗多少
const RING: Array[Color] = [Color("1f7f86"), Color("ab4a3a")]   # 場地邊線，左半圈與右半圈
const EDGE_W := 8.0

const BACK_SHADER := """
shader_type canvas_item;
uniform vec2 size = vec2(1560.0, 720.0);
uniform vec2 center = vec2(780.0, 376.0);
uniform vec2 normal = vec2(1.0, 0.0);
uniform float arena_r = 310.0;
uniform float hole = 0.68;
uniform vec4 left_a = vec4(0.04, 0.14, 0.19, 1.0);
uniform vec4 right_a = vec4(0.19, 0.07, 0.11, 1.0);
uniform vec4 left_b = vec4(0.04, 0.14, 0.19, 1.0);
uniform vec4 right_b = vec4(0.19, 0.07, 0.11, 1.0);
uniform float wipe_r = 4000.0;
uniform float wipe_glow = 0.0;
uniform float pulse = 0.0;
uniform float t = 0.0;
uniform float hit = 0.0;
uniform float hit_side = 0.0;

vec3 world_col(vec3 base, vec2 p, vec2 corner, float u) {
	float d = length(p - corner);
	float k = 0.0;
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float r = (720.0 - 180.0 * fi) * u + 16.0 * sin(t * 0.4 + fi * 1.7) + 46.0 * pulse * (fi + 1.0) / 3.0;
		k += 1.0 - smoothstep(r - 1.0, r + 1.0, d);
	}
	return base * (1.0 + 0.27 * k);
}

void fragment() {
	vec2 p = UV * size;
	float u = size.y / 720.0;
	float s = smoothstep(-1.0, 1.0, dot(p - center, normal));
	float dc = length(p - center);
	float w = 1.0 - smoothstep(wipe_r - 1.5, wipe_r + 1.5, dc);
	vec3 lb = mix(left_a.rgb, left_b.rgb, w);
	vec3 rb = mix(right_a.rgb, right_b.rgb, w);
	vec3 lc = world_col(lb, p, vec2(0.02 * size.x, 1.167 * size.y), u);
	vec3 rc = world_col(rb, p, vec2(0.98 * size.x, -0.167 * size.y), u);
	float inside = 1.0 - smoothstep(arena_r - 1.0, arena_r + 1.0, dc);
	lc = mix(lc, lb * hole, inside);
	rc = mix(rc, rb * hole, inside);
	vec3 col = mix(lc, rc, s);
	float hs = hit_side > 0.0 ? s : 1.0 - s;
	col += col * hit * hs * 1.8;
	float band = smoothstep(wipe_r - 30.0, wipe_r, dc) * (1.0 - smoothstep(wipe_r, wipe_r + 2.0, dc));
	col += col * band * wipe_glow;
	COLOR = vec4(col, 1.0);
}
"""

# 大秒數：同一串字被中線切成兩個顏色
const DIGIT_SHADER := """
shader_type canvas_item;
uniform vec2 center = vec2(780.0, 376.0);
uniform vec2 normal = vec2(1.0, 0.0);
uniform vec4 left_col = vec4(1.0);
uniform vec4 right_col = vec4(1.0);
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float s = smoothstep(-1.0, 1.0, dot(world - center, normal));
	vec4 c = mix(left_col, right_col, s);
	COLOR = vec4(c.rgb, COLOR.a * c.a);
}
"""

var _back: ColorRect
var _digits: DrawLayer
var _from: Array = PALETTES[0]
var _to: Array = PALETTES[0]
var _wipe := 1.0                  # 換色的圓擴到哪了，0 到 1，1 是換完
var _angle := ANGLES[0]
var _angle_to := ANGLES[0]
var _normal := Vector2.RIGHT      # 中線的法線，指向右邊（暖色那一邊）


static func palette(stage: int) -> Array:
	if stage < PALETTES.size():
		return PALETTES[stage]
	return PALETTES[LOOP_FROM + (stage - PALETTES.size()) % (PALETTES.size() - LOOP_FROM)]


func _build() -> void:
	_back = _shader_rect(BACK_SHADER, true)
	_uni(_back, "hole", HOLE)
	_digits = _layer(_paint_digits, DIGIT_SHADER)
	_add_veil(0.34, 0.045, 0.0)


func set_stage(stage: int, instant := false) -> void:
	var p := palette(stage)
	var a := ANGLES[stage % ANGLES.size()]
	if instant:
		_from = p
		_to = p
		_wipe = 1.0
		_angle = a
	elif p != _to:
		_from = _to
		_to = p
		_wipe = 0.0
	_angle_to = a


func top_color() -> Color:
	return Color(0.84, 0.88, 0.9)


## 現在這一邊的底色（0 左、1 右）。換色的圓擴過場地之後就當作換好了
func _base(side: int) -> Color:
	return _to[side] if _wipe * WIPE_REACH > Game.ARENA_R else _from[side]


## 場地、搖桿底盤、浮雷中間的洞都用這個顏色：比那一邊的底色暗一階
func _hole(side: int) -> Color:
	var c := _base(side) * HOLE
	c.a = 1.0
	return c


func _side_of(p: Vector2) -> int:
	return 1 if p.dot(_normal) > 0.0 else 0


func _update(dt: float, _size: Vector2, center: Vector2) -> void:
	_wipe = minf(1.0, _wipe + dt / WIPE_TIME)
	_angle = lerpf(_angle, _angle_to, 1.0 - exp(-dt * 3.5))
	var a := deg_to_rad(_angle + SWAY * sin(t * 0.5))
	_normal = Vector2(cos(a), sin(a))
	var eased := 1.0 - pow(1.0 - _wipe, 2.0)
	_uni(_back, "center", center)
	_uni(_back, "normal", _normal)
	_uni(_back, "arena_r", Game.ARENA_R * g._zoom)
	_uni(_back, "left_a", _from[0])
	_uni(_back, "right_a", _from[1])
	_uni(_back, "left_b", _to[0])
	_uni(_back, "right_b", _to[1])
	_uni(_back, "wipe_r", eased * WIPE_REACH if _wipe < 1.0 else 9000.0)
	_uni(_back, "wipe_glow", 1.0 - _wipe)
	_uni(_back, "pulse", g._mile_fx)
	_uni(_back, "t", t)
	# 被打到的那一邊整片閃一下
	var dead := g._dead_index
	_uni(_back, "hit", minf(g._flash, 0.6) if dead != -1 else 0.0)
	_uni(_back, "hit_side", 1.0 if dead == 1 else -1.0)
	_uni(_digits, "center", center)
	_uni(_digits, "normal", _normal)
	for side in 2:
		var c := (_base(side) * 1.9).lerp(Game.ITEM_COLOR, g._mile_fx * 0.8)
		c.a = 1.0
		_uni(_digits, "left_col" if side == 0 else "right_col", c)


func _paint_digits(c: DrawLayer) -> void:
	if not _playing():
		return
	_big_time(c, 232, func(at: Vector2, ch: String, px: int) -> void:
		# 多描一圈同色的邊，字看起來更粗
		c.draw_string_outline(g._font, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 10, Color.WHITE)
		c.draw_string(g._font, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE))


# ---------- 場地 ----------

func draw_arena() -> void:
	# 邊線：左半圈藍綠、右半圈橘紅，接點跟著中線走
	var top := _normal.angle() - PI * 0.5
	var slow := 0.3 if g._slow_t > 0.0 else 0.0
	g.draw_arc(Vector2.ZERO, Game.ARENA_R, top, top + PI, 96, RING[1].lerp(Game.SLOW_COLOR, slow), EDGE_W, true)
	g.draw_arc(Vector2.ZERO, Game.ARENA_R, top + PI, top + TAU, 96, RING[0].lerp(Game.SLOW_COLOR, slow), EDGE_W, true)
	if not _playing():
		return
	# 外圈黃弧＝離下一個成就還多久，繞滿一圈就是拿到
	var to := _progress_to()
	if to > -PI * 0.5 + 0.01:
		g.draw_arc(Vector2.ZERO, Game.ARENA_R, -PI * 0.5, to, 128, Game.ITEM_COLOR, EDGE_W + 2.0, true)
		g.draw_circle(Vector2.from_angle(-PI * 0.5) * Game.ARENA_R, EDGE_W * 0.5 + 1.0, Game.ITEM_COLOR)
		g.draw_circle(Vector2.from_angle(to) * Game.ARENA_R, EDGE_W * 0.5 + 1.0, Game.ITEM_COLOR)
	# 拿到成就的那一下：整圈變黃、往外推一圈
	if g._mile_fx > 0.0:
		var f := 1.0 - g._mile_fx
		g.draw_arc(Vector2.ZERO, Game.ARENA_R, 0.0, TAU, 128, Color(Game.ITEM_COLOR, g._mile_fx), EDGE_W + 8.0 * g._mile_fx, true)
		g.draw_arc(Vector2.ZERO, Game.ARENA_R + 90.0 * sqrt(f), 0.0, TAU, 128, Color(Game.ITEM_COLOR, g._mile_fx * 0.7), 6.0, true)


# ---------- 障礙物 ----------
# 三種障礙物都照同一套規則畫：一個形狀沿中軸切成亮、暗兩面（光從左上來），沒有外框；
# 後面跟著幾個越來越小的自己，跟角色的尾巴是同一種做法。

const LIGHT := Vector2(-0.5, -0.866)   # 光從哪裡來
const SHADE := 0.26                    # 背光那一面暗多少

func draw_hazard(h: Game.Hazard) -> void:
	var dir := h.vel.normalized()
	var n := dir.orthogonal()
	if n.dot(LIGHT) < 0.0:
		n = -n   # n 永遠指向受光的那一面
	match h.kind:
		Game.Kind.SPIKE:
			_draw_spike(h, dir, n)
		Game.Kind.DART:
			_draw_dart(h, dir, n)
		Game.Kind.MINE:
			_draw_mine(h)


## 尖刺：矛頭。前面長長收尖、後面短短收尾，一眼看得出往哪飛
func _draw_spike(h: Game.Hazard, dir: Vector2, n: Vector2) -> void:
	var col := tint(h.owner, Game.SPIKE_COLOR)
	var r := h.r
	var speed := clampf(h.vel.length() / Game.SPIKE_SPEED, 0.6, 1.8)
	# 尾巴：三顆越來越小的菱形，飛越快拉越開
	for k in 3:
		var s := r * (0.62 - 0.15 * k)
		var at := h.pos - dir * r * (2.5 + 1.75 * k * speed)
		g.draw_colored_polygon(PackedVector2Array([
			at + dir * s * 1.7, at + n * s, at - dir * s * 1.7, at - n * s,
		]), Color(col, 0.6 - 0.17 * k))
	var tip := h.pos + dir * r * 2.4
	var tail := h.pos - dir * r * 1.5
	var wide := h.pos - dir * r * 0.35
	g.draw_colored_polygon(PackedVector2Array([tip, wide + n * r * 1.15, tail]), col)
	g.draw_colored_polygon(PackedVector2Array([tip, tail, wide - n * r * 1.15]), col.darkened(SHADE))


## 飛鏢：一根細長的針。射出前沿路排一串往前走的箭頭，越接近射出越亮越大
func _draw_dart(h: Game.Hazard, dir: Vector2, n: Vector2) -> void:
	var col := Game.DART_COLOR
	var r := h.r
	if h.delay > 0.0:
		var k := clampf(1.0 - h.delay / 0.8, 0.2, 1.0)
		var size := 5.0 + 4.0 * k
		var mark := Color(col, 0.14 + 0.46 * k)
		var d := 34.0 + fposmod(g._pulse * 130.0, 46.0)
		while d < Game.ARENA_R * 2.0 + 60.0:
			var c := h.pos + dir * d
			g.draw_colored_polygon(PackedVector2Array([
				c + dir * size, c - dir * size * 0.7 + n * size * 0.75, c - dir * size * 0.7 - n * size * 0.75,
			]), mark)
			d += 46.0
	else:
		# 射出去之後拖兩截實心的尾巴，外面那截長而淡、裡面那截短而亮
		var back := h.pos - dir * r * 2.0
		g.draw_colored_polygon(PackedVector2Array([back + n * r * 0.8, back - dir * r * 17.0, back - n * r * 0.8]), Color(col, 0.28))
		g.draw_colored_polygon(PackedVector2Array([back + n * r * 0.8, back - dir * r * 8.0, back - n * r * 0.8]), Color(col, 0.45))
	var tip := h.pos + dir * r * 3.6
	var tail := h.pos - dir * r * 2.2
	var wide := h.pos - dir * r * 0.2
	# 尾端兩片小翅
	for side: float in [1.0, -1.0]:
		g.draw_colored_polygon(PackedVector2Array([
			h.pos - dir * r * 1.0, tail - dir * r * 0.9 + n * r * 1.5 * side, tail,
		]), col if side > 0.0 else col.darkened(SHADE))
	g.draw_colored_polygon(PackedVector2Array([tip, wide + n * r * 0.8, tail]), col)
	g.draw_colored_polygon(PackedVector2Array([tip, tail, wide - n * r * 0.8]), col.darkened(SHADE))


## 浮雷：一顆慢慢轉的刺球，中間一隻眼睛盯著離它最近的角色
func _draw_mine(h: Game.Hazard) -> void:
	var col := Game.MINE_COLOR
	var dark := col.darkened(SHADE)
	var r := h.r
	# 八根刺，朝光的那幾根亮、背光的暗，轉的時候亮暗會跟著換
	for k in 8:
		var a := h.rot + k * TAU / 8.0
		var out := Vector2.from_angle(a)
		var side := out.orthogonal()
		g.draw_colored_polygon(PackedVector2Array([
			h.pos + out * r * 1.5, h.pos + out * r * 0.7 + side * r * 0.42, h.pos + out * r * 0.7 - side * r * 0.42,
		]), col if out.dot(LIGHT) > -0.1 else dark)
	# 身體：受光的半邊亮、另一半暗
	var from := LIGHT.orthogonal().angle()
	var lit := PackedVector2Array()
	var unlit := PackedVector2Array()
	for k in 13:
		lit.append(h.pos + Vector2.from_angle(from + PI * k / 12.0) * r * 0.95)
		unlit.append(h.pos + Vector2.from_angle(from + PI + PI * k / 12.0) * r * 0.95)
	if lit[6].distance_to(h.pos + LIGHT * r) > r:
		var swap := lit
		lit = unlit
		unlit = swap
	g.draw_colored_polygon(lit, col)
	g.draw_colored_polygon(unlit, dark)
	# 眼睛：一個暗的眼窩，裡面的瞳孔看向最近的角色
	var near := g.ppos[0] if h.pos.distance_to(g.ppos[0]) < h.pos.distance_to(g.ppos[1]) else g.ppos[1]
	var look := (near - h.pos).limit_length(1.0) if near.distance_to(h.pos) > 1.0 else Vector2.ZERO
	g.draw_circle(h.pos, r * 0.52, _hole(_side_of(h.pos)))
	g.draw_circle(h.pos + look.normalized() * r * 0.2, r * 0.22, col)


# ---------- 道具 ----------

func draw_item(it: Game.Item) -> void:
	var alpha := _item_begin(it)
	var col := Color(tint(it.owner, Game.ITEM_COLOR), alpha)
	var ink := Color(_hole(_side_of(it.pos)), alpha)
	g.draw_arc(Vector2.ZERO, Game.ITEM_R + 6.0 + 2.0 * sin(g._pulse * 5.0), 0.0, TAU, 40, Color(col, 0.55 * alpha), 2.6, true)
	g.draw_circle(Vector2.ZERO, Game.ITEM_R, col)
	_item_icon(it.kind, Vector2.ZERO, ink, 3.6)
	g.draw_set_transform_matrix(g._world)


# ---------- 搖桿 ----------

func draw_sticks(_size: Vector2) -> void:
	for i in 2:
		var s := g.sticks[i]
		var col := body_color(i)
		var home := s.shown
		var plate := _hole(i)
		if s.touch != -1 and g.control == Game.MoveBy.DRAG:
			# 拖曳沒有中心點，只標出拇指在哪
			g.draw_circle(s.last, Game.STICK_KNOB_R + 10.0, plate)
			g.draw_circle(s.last, Game.STICK_KNOB_R, col)
		elif s.touch != -1:
			# 底盤是一塊比背景暗的實心圓，跟場地同一種做法；有在推的時候外圈亮起來
			g.draw_circle(home, Game.STICK_R, plate)
			g.draw_arc(home, Game.STICK_R, 0.0, TAU, 64, col if s.active else RING[i], 6.0, true)
			g.draw_circle(home + s.vec.limit_length(1.0) * (Game.STICK_R - Game.STICK_KNOB_R), Game.STICK_KNOB_R, col)
		else:
			# 手沒放上去時閃一閃，告訴你拇指放哪
			var a := 0.75 + 0.2 * sin(g._pulse * 4.0)
			g.draw_circle(home, Game.STICK_R, plate)
			g.draw_arc(home, Game.STICK_R, 0.0, TAU, 64, Color(col, a), 6.0, true)
			g.draw_circle(home, Game.STICK_KNOB_R, Color(col, a * 0.8))
			_hint(home, col.lightened(0.25))
