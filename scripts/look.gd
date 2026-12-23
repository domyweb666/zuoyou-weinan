class_name Look
extends RefCounted
## 畫面怎麼畫的底：畫的順序、有表情的角色、最上面那層暗角與顆粒。
## 樣式繼承這支，只寫自己長得不一樣的地方。現在只有一種：look_split.gd「一分為二」。

const BODY_SCALE := 1.25         # 角色畫得比判定大，判定範圍沒動
const EYE_INK := Color("0b1a22")
# 跑動的彈跳和擠壓，照跳斬大戰的做法。只動畫面，位置和判定都沒動
const HOP_RATE := 13.0           # 腳步快慢：一秒約跳四下
const HOP_HEIGHT := 1.5          # 跳多高。高了上下走會看起來一頓一頓，因為這是從上往下看的場地
const RUN_SQUASH := 0.13         # 落地壓扁、騰空拉長的幅度
const KICK := 3.2                # 起步、停下、反向時彈一下的力道
const SPRING_STIFF := 260.0
const SPRING_DAMP := 9.0
const SPRING_STEP := 1.0 / 120.0

# 最上面蓋一層：四角壓暗、細顆粒、橫紋。三個都可以關成 0
const VEIL_SHADER := """
shader_type canvas_item;
uniform vec2 size = vec2(1560.0, 720.0);
uniform float vignette = 0.3;
uniform float grain = 0.05;
uniform float scan = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 p = UV * size;
	vec2 q = (UV - 0.5) * vec2(size.x / size.y, 1.0);
	float dark = smoothstep(0.55, 1.25, length(q)) * vignette;
	float n = (hash(floor(p / 1.3)) - 0.5) * 2.0 * grain;
	dark += max(-n, 0.0);
	dark += scan * (0.5 + 0.5 * sin(p.y * 1.5708));
	float light = max(n, 0.0);
	float a = dark + light;
	COLOR = vec4(vec3(light / max(a, 0.0001)), a);
}
"""

var g: Game
var t := 0.0
var _nodes: Array[Node] = []
var _rects: Array[ColorRect] = []
var _layers: Array[DrawLayer] = []
var _veil: ColorRect
var _stretch: Array[float] = [0.0, 0.0]
var _heading: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT]
var _step: Array[float] = [0.0, 0.0]          # 腳步走到哪，每過 PI 落地一次
var _run: Array[float] = [0.0, 0.0]           # 跑得多用力，0 停著、1 全速
var _running: Array[bool] = [false, false]
var _last_vel: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _spring: Array[float] = [0.0, 0.0]        # 起步、停下、反向的餘震，加在身高上
var _spring_vel: Array[float] = [0.0, 0.0]


# ---------- 進場與離場 ----------

func enter(game: Game) -> void:
	g = game
	_build()


func leave() -> void:
	for n in _nodes:
		n.queue_free()
	_nodes.clear()
	_rects.clear()
	_layers.clear()


## 樣式自己要的節點在這裡建
func _build() -> void:
	pass


## 一塊蓋滿畫面、掛著色器的方塊。behind 給 true 會畫在遊戲內容後面
func _shader_rect(code: String, behind: bool) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.show_behind_parent = behind
	r.material = _material(code)
	g.add_child(r)
	_nodes.append(r)
	_rects.append(r)
	return r


## 一層跟著場地移動的畫布，畫在遊戲內容後面
func _layer(painter: Callable, code := "") -> DrawLayer:
	var l := DrawLayer.new()
	l.painter = painter
	l.show_behind_parent = true
	if code != "":
		l.material = _material(code)
	g.add_child(l)
	_nodes.append(l)
	_layers.append(l)
	return l


func _material(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


func _add_veil(vignette: float, grain: float, scan: float) -> void:
	_veil = _shader_rect(VEIL_SHADER, false)
	_uni(_veil, "vignette", vignette)
	_uni(_veil, "grain", grain)
	_uni(_veil, "scan", scan)


func _uni(node: CanvasItem, name: String, value: Variant) -> void:
	(node.material as ShaderMaterial).set_shader_parameter(name, value)


# ---------- 每格更新 ----------

func update(dt: float) -> void:
	t += dt
	var size := g.get_viewport_rect().size
	var center := size * 0.5 + Vector2(0, 16)
	if g._shake > 0.0:
		center += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * g._shake
	# 推近時讓被打到的那一點留在原地，不是往畫面中間拉
	center -= g._hit_pos * (g._zoom - 1.0)
	g._world = Transform2D(0.0, Vector2(g._zoom, g._zoom), 0.0, center)
	for r in _rects:
		r.size = size
		_uni(r, "size", size)
	for l in _layers:
		l.transform = g._world
		l.queue_redraw()
	for i in 2:
		var moving := g.pvel[i].length() > 1.0 and (g.state == Game.State.READY or g.state == Game.State.PLAYING)
		var k := 1.0 - exp(-dt * 14.0)
		_stretch[i] = lerpf(_stretch[i], minf(g.pvel[i].length() / Game.PLAYER_SPEED, 1.0) if moving else 0.0, k)
		if moving:
			var dir := g.pvel[i].normalized()
			# 往回走時直接翻面：拉長的樣子前後一樣，慢慢轉反而會先歪到旁邊
			if _heading[i].dot(dir) < 0.0:
				_heading[i] = -_heading[i]
			_heading[i] = _heading[i].slerp(dir, 1.0 - exp(-dt * 40.0))
		_update_bounce(i, dt, g.pvel[i] if moving else Vector2.ZERO)
	_update(dt, size, center)


## 跑動的腳步，加上起步拉長、停下和反向壓扁的那一下
func _update_bounce(i: int, dt: float, vel: Vector2) -> void:
	var speed := minf(vel.length() / Game.PLAYER_SPEED, 1.0)
	_run[i] = lerpf(_run[i], speed, 1.0 - exp(-dt * 20.0))
	if _run[i] < 0.02:
		_step[i] = 0.0             # 下次起步從腳踩地開始
	else:
		_step[i] = fmod(_step[i] + dt * HOP_RATE, PI)
	if _running[i] and (speed < 0.2 or vel.dot(_last_vel[i]) < 0.0):
		_running[i] = speed >= 0.2
		_spring_vel[i] = -KICK
	elif not _running[i] and speed > 0.6:
		_running[i] = true
		_spring_vel[i] = KICK
	_last_vel[i] = vel
	# 拆成小步算，掉格時才不會彈過頭
	var steps := maxi(ceili(dt / SPRING_STEP), 1)
	var h := dt / steps
	for n in steps:
		_spring_vel[i] -= _spring[i] * SPRING_STIFF * h
		_spring_vel[i] *= exp(-SPRING_DAMP * h)
		_spring[i] += _spring_vel[i] * h


## 身體離地多高
func hop(i: int) -> float:
	var s := sin(_step[i])
	return s * s * HOP_HEIGHT * _run[i]   # 平方：落地那一下才不會硬轉彎


## 身體現在多高（1 是原本的樣子）。落地最扁、跳到最高點最長
func body_height(i: int) -> float:
	return clampf(1.0 - cos(_step[i] * 2.0) * RUN_SQUASH * _run[i] + _spring[i], 0.86, 1.2)


## 身體被壓扁、拉長、跳起來之後的樣子。中心留在真正的位置，不然上下走會忽快忽慢
func _squash_xf(i: int) -> Transform2D:
	var tall := body_height(i)
	var mid := g.ppos[i] - Vector2(0, hop(i))
	return Transform2D(0.0, Vector2(1.0 / tall, tall), 0.0, mid)


## 再加上順著跑的方向拉長。身體照這個畫，檢查也拿這個來比判定範圍
func body_xf(i: int) -> Transform2D:
	var s := _stretch[i]
	return _squash_xf(i) * Transform2D(_heading[i].angle(), Vector2(1.0 + 0.14 * s, 1.0 - 0.06 * s), 0.0, Vector2.ZERO)


## 樣式自己每格要算的東西
func _update(_dt: float, _size: Vector2, _center: Vector2) -> void:
	pass


## 拿到成就時背景換一套。instant 給 true 就直接換（重開一局、截圖時用）
func set_stage(_stage: int, _instant := false) -> void:
	pass


## 上方那行小字的顏色
func top_color() -> Color:
	return Color(0.85, 0.88, 0.9)


func body_color(i: int) -> Color:
	return Game.PLAYER_COLORS[i]


## 只跟某一隻有關的東西用那隻的顏色，其他照原本的顏色
func tint(owner: int, fallback: Color) -> Color:
	return fallback if owner == -1 else body_color(owner)


# ---------- 畫 ----------

func draw() -> void:
	var size := g.get_viewport_rect().size
	g.draw_set_transform_matrix(g._world)
	draw_arena()
	for it in g.items:
		draw_item(it)
	for h in g.hazards:
		draw_hazard(h)
	for i in 2:
		draw_player(i)
	draw_particles()
	draw_floaters()
	if g._blast_t > 0.0:
		var k := 1.0 - g._blast_t / 0.5
		g.draw_arc(g._blast_pos, maxf(1.0, k * Game.ARENA_R * 2.0), 0.0, TAU, 96,
			Color(Game.ITEM_COLOR, 1.0 - k), 8.0, true)
	if g.state == Game.State.DYING:
		# 被打到的位置往外擴一圈，慢動作裡看得出是哪裡中的
		var k := clampf((Game.DYING_TIME - g._dying_t) / Game.DYING_TIME, 0.0, 1.0)
		g.draw_arc(g._hit_pos, Game.PLAYER_R + 70.0 * sqrt(k), 0.0, TAU, 48,
			Color(Game.CREAM, 1.0 - k), 4.0, true)
	g.draw_set_transform(Vector2.ZERO)
	if g._flash > 0.0:
		g.draw_rect(Rect2(Vector2.ZERO, size), Color(Game.CREAM, minf(g._flash, 0.6)))
	draw_sticks(size)


func draw_arena() -> void:
	pass


func draw_item(_it: Game.Item) -> void:
	pass


func draw_hazard(_h: Game.Hazard) -> void:
	pass


func draw_sticks(_size: Vector2) -> void:
	pass


func draw_particles() -> void:
	for p in g._particles:
		var ps := 8.0 * clampf(p.life * 2.0, 0.0, 1.0)
		g.draw_rect(Rect2(p.pos - Vector2(ps, ps) * 0.5, Vector2(ps, ps)), p.color)


## 加分的小字：從加分的那一點往上飄、慢慢淡掉
func draw_floaters() -> void:
	for f in g._floaters:
		var k: float = 1.0 - f.life / Game.FLOAT_TIME
		var w := g._font.get_string_size(f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var at: Vector2 = f.pos + Vector2(-w * 0.5, -26.0 - 34.0 * (1.0 - pow(1.0 - k, 2.0)))
		g.draw_string(g._font, at, f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(Game.ITEM_COLOR, minf(1.0, (1.0 - k) * 2.5)))


## 外圈黃弧＝離下一個成就還多久。回傳弧的終點角度，還沒開始走就回傳起點
func _progress_to() -> float:
	var span := g._milestone_span()
	var k := clampf((g.time - span.x) / (span.y - span.x), 0.0, 1.0)
	return -PI * 0.5 + TAU * k


func _playing() -> bool:
	return g.state == Game.State.PLAYING or g.state == Game.State.DYING


## 場地中間的大秒數。每個數字占一樣寬，跳動時才不會左右晃。
## 每個字會呼叫一次 each(位置, 字, 字級)，要怎麼畫由樣式決定
func _big_time(c: CanvasItem, base_px: int, each: Callable) -> void:
	var text := "%.1f" % g.time
	var px := base_px if g.time < 100.0 else int(base_px * 0.8)
	# 拿到成就時彈大一下。用縮放做，字級不變，才不用每一格重新產生字的圖
	var pop := 1.0 + 0.16 * g._mile_fx * g._mile_fx
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(pop, pop))
	var digit_w := g._font.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var dot_w := digit_w * 0.5
	var x := -(digit_w * (text.length() - 1) + dot_w) * 0.5
	for ch in text:
		var cell := dot_w if ch == "." else digit_w
		var glyph_w := g._font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		each.call(Vector2(x + (cell - glyph_w) * 0.5, px * 0.36), ch, px)
		x += cell
	c.draw_set_transform(Vector2.ZERO)


# ---------- 角色 ----------

func draw_player(i: int) -> void:
	var p := g.ppos[i]
	var col := body_color(i)
	var dead := i == g._dead_index
	if g._grace[i] > 0.0 and sin(g._pulse * 40.0) > 0.0:
		col.a = 0.35
	var r := Game.PLAYER_R * BODY_SCALE
	if not dead:
		_draw_trail(i, col, r)
	# 跑起來身體順著方向拉長，一邊彈跳擠壓；被打到整個壓扁
	var s := _stretch[i]
	var xf := body_xf(i)
	if not dead and _run[i] > 0.02:
		# 腳下的影子留在地上，跳起來時變小，才看得出是離地
		var small := 1.0 - 0.25 * hop(i) / HOP_HEIGHT
		g.draw_set_transform_matrix(g._world * Transform2D(0.0, Vector2(small, 0.32 * small), 0.0, p + Vector2(0, r * 0.95)))
		g.draw_circle(Vector2.ZERO, r, Color(EYE_INK, 0.35 * _run[i] * col.a))
	if dead:
		p += Vector2(0, r * 0.25)
		xf = Transform2D(0.0, Vector2(1.45, 0.78), 0.0, p)
	g.draw_set_transform_matrix(g._world * xf)
	g.draw_circle(Vector2.ZERO, r, col)
	if dead:
		g.draw_set_transform_matrix(g._world)
		_draw_face(i, p, true, col.a)
	else:
		g.draw_set_transform_matrix(g._world * _squash_xf(i))
		_draw_face(i, _heading[i] * 2.5 * s, false, col.a)
		g.draw_set_transform_matrix(g._world)
	if g._shield[i]:
		g.draw_arc(p, r + 7.0, 0.0, TAU, 40, Game.SHIELD_COLOR, 4.0, true)
	if g._slow_t > 0.0:
		# 慢動作還剩多久，畫在角色身上
		g.draw_arc(p, r + 14.0, -PI * 0.5, -PI * 0.5 + TAU * g._slow_t / Game.SLOW_TIME,
			32, Game.SLOW_COLOR, 4.0, true)


## 尾巴：三顆越來越小、越來越淡的圓，沒有霧霧的漸層
func _draw_trail(i: int, col: Color, r: float) -> void:
	var count := g._trail[i].size()
	for n in 3:
		var k := count - 3 * (n + 1)
		if k < 0:
			break
		g.draw_circle(g._trail[i][k], r * (0.72 - 0.17 * n), Color(col, (0.5 - 0.16 * n) * col.a * _stretch[i]))


## 白眼睛加瞳孔，看最近的危險；危險越近眼睛睜越大。被打到變叉叉眼
func _draw_face(i: int, at: Vector2, dead: bool, alpha: float) -> void:
	if dead:
		for sx: float in [-7.5, 7.5]:
			var c := at + Vector2(sx, -1.0)
			g.draw_line(c + Vector2(-3.4, -3.4), c + Vector2(3.4, 3.4), EYE_INK, 2.8, true)
			g.draw_line(c + Vector2(3.4, -3.4), c + Vector2(-3.4, 3.4), EYE_INK, 2.8, true)
		return
	var scare := _scare(i)
	var look := g._look_dir(i)
	for sx: float in [-6.5, 6.5]:
		var c := at + Vector2(sx, -2.0)
		g.draw_circle(c, 5.4 * (1.0 + 0.2 * scare), Color(1, 1, 1, alpha))
		g.draw_circle(c + look * 2.4, 2.8 - 0.6 * scare, EYE_INK)


## 最近一個會傷到自己的東西有多近：0 是沒事，1 是貼臉
func _scare(i: int) -> float:
	var nearest := 150.0
	for h in g.hazards:
		if h.delay > 0.0 or (h.owner != -1 and h.owner != i):
			continue
		nearest = minf(nearest, g.ppos[i].distance_to(h.pos))
	return clampf((150.0 - nearest) / 90.0, 0.0, 1.0)


# ---------- 共用的形狀 ----------

func _shield_points(p: Vector2) -> PackedVector2Array:
	return PackedVector2Array([
		p + Vector2(0, -9), p + Vector2(8, -6), p + Vector2(8, 1),
		p + Vector2(0, 10), p + Vector2(-8, 1), p + Vector2(-8, -6),
	])


## 道具中間的圖案：護盾、時鐘、放射線
func _item_icon(kind: int, p: Vector2, col: Color, w: float) -> void:
	match kind:
		Game.ItemKind.SHIELD:
			g.draw_colored_polygon(_shield_points(p), col)
		Game.ItemKind.SLOW:
			g.draw_line(p + Vector2(0, 1), p + Vector2(0, -9), col, w, true)
			g.draw_line(p + Vector2(-1, 0), p + Vector2(7, 0), col, w, true)
		Game.ItemKind.CLEAR:
			for k in 8:
				var ray := Vector2.from_angle(k * TAU / 8.0)
				g.draw_line(p + ray * 4.0, p + ray * 11.0, col, w, true)


## 道具出現時從小放大、快消失時閃爍。回傳這一格的透明度
func _item_begin(it: Game.Item) -> float:
	var grow := clampf((Game.ITEM_LIFE - it.life) / 0.15, 0.0, 1.0)
	g.draw_set_transform_matrix(g._world * Transform2D(0.0, Vector2(grow, grow), 0.0, it.pos))
	return 0.35 + 0.65 * absf(sin(g._pulse * 14.0)) if it.life < 1.5 else 1.0


func _hint(home: Vector2, col: Color) -> void:
	if g.touch_ui and g.state == Game.State.READY:
		var text := "按住這裡"
		var w := g._font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		g.draw_string(g._font, home + Vector2(-w * 0.5, Game.STICK_R + 34.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col)
