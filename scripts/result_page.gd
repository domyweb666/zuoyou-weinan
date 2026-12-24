class_name ResultPage
extends Control
## 結算頁。字直接畫在壓暗的場景上，分三塊：
##   左上：這一局的分數怎麼來的，一列一列跳出來，加進中間的大分數
##   中間：誰先被打到、大分數（旁邊兩隻角色）、跟紀錄比、兩隻各先被打到幾次、再玩一次、成就
##   右上：這一局才拿到的成就，一張一張彈出來；沒有就放「下一個成就」的進度
## 正上方留給橫幅廣告，左右兩邊下面是放拇指的圈，都不放東西。
## 全部照 t（打開後過了幾秒）畫，沒有另外存動畫狀態；點一下畫面就跳到最後。

signal cue(sound: String)        # 該播哪個音效：tick 一列分數、record 破紀錄、card 一張成就
signal arrived                   # 滑到定位了，從這時候才收「再玩一次」

const CREAM := Color("f5e8d1")
const YELLOW := Color("ffca52")
const INK := Color("0f1b26")
const EYE_INK := Color("0b1a22")

const SLIDE := 0.45              # 整頁滑進來要多久
const ROWS_FROM := 0.5
const ROW_EVERY := 0.22          # 分數一列一列出來
const ROW_COUNT := 0.2           # 一列的數字從 0 跑到定位
const POP := 0.3                 # 破紀錄時大分數彈一下
const CARDS_AFTER := 0.35
const CARD_EVERY := 0.35         # 成就一張一張出來
const CARD_POP := 0.25

const BODY_TOP := 150.0          # 中間那塊的上緣，上面是橫幅廣告
const BODY_H := 456.0
const BODY_W := 640.0
const BANNER_HALF := 345.0       # 橫幅廣告的一半寬，再加一點空隙
const SIDE_TOP := 34.0
const SIDE_W := 330.0            # 左右兩塊照這個寬度設計，螢幕窄就整塊縮小
const SIDE_H := 320.0
const CARD_H := 88.0
const CARD_GAP := 8.0
const MAX_CARDS := 3

var font: Font
var run := {}                    # Game._finish_run() 整理好的這一局
var progress: Progress
var death_text := ""
var touch := false
var retry: Button
var badges: Button
var t := 0.0:
	set(v):
		t = v
		_place()
		queue_redraw()

var _burst: Burst
var _rows_seen := 0
var _cards_seen := 0
var _popped := false
var _arrived := false
var _card_box: Array[StyleBoxFlat] = []
var _tag_box: StyleBoxFlat
var _draw_base := Transform2D.IDENTITY


func build(ui_font: Font) -> void:
	font = ui_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_burst = Burst.new()
	_burst.show_behind_parent = true
	add_child(_burst)

	retry = Button.new()
	retry.text = "再玩一次"
	retry.focus_mode = Control.FOCUS_NONE
	retry.size = Vector2(340, 64)
	retry.add_theme_font_override("font", font)
	retry.add_theme_font_size_override("font_size", 30)
	for style_name in ["normal", "hover", "pressed", "disabled"]:
		var fill := Game.PLAYER_COLORS[0].darkened(0.15) if style_name == "pressed" else Game.PLAYER_COLORS[0]
		retry.add_theme_stylebox_override(style_name, _box(fill, 32, fill, 0))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		retry.add_theme_color_override(color_name, INK)
	add_child(retry)

	# 成就鈕是次要的：只有外框，不跟「再玩一次」搶
	badges = Button.new()
	badges.focus_mode = Control.FOCUS_NONE
	badges.size = Vector2(340, 50)
	badges.add_theme_font_override("font", font)
	badges.add_theme_font_size_override("font_size", 24)
	for style_name in ["normal", "hover", "pressed", "disabled"]:
		badges.add_theme_stylebox_override(style_name,
			_box(Color(YELLOW, 0.16 if style_name == "pressed" else 0.0), 25, Color(YELLOW, 0.8), 2))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		badges.add_theme_color_override(color_name, YELLOW)
	add_child(badges)

	_tag_box = _box(YELLOW, 14, YELLOW, 0)
	_card_box = [_box(Color(INK, 0.6), 16, Color(CREAM, 0.28), 2), _box(Color(INK, 0.72), 16, YELLOW, 2)]
	resized.connect(_place)


func show_run(result: Dictionary, save: Progress, text: String) -> void:
	run = result
	progress = save
	death_text = text
	_rows_seen = 0
	_cards_seen = 0
	_popped = false
	_arrived = false
	_burst.t = 1.0
	badges.text = "成就　%d / %d" % [progress.got.size(), Achievements.LIST.size()]
	t = 0.0
	set_process(true)


func is_settled() -> bool:
	return t >= _cards_at() + CARD_EVERY * maxi(_new().size(), 1)


## 動畫直接跳到最後
func skip() -> void:
	if not run.is_empty() and not is_settled():
		t = _cards_at() + CARD_EVERY * maxi(_new().size(), 1)


## 中間那塊停好之後占的範圍（自動測試拿來量離橫幅廣告多遠）
func body_rect() -> Rect2:
	return Rect2(size.x * 0.5 - BODY_W * 0.5, BODY_TOP, BODY_W, BODY_H)


## 左上、右上兩塊停好之後占的範圍
func side_rects() -> Array[Rect2]:
	var k := _side_scale()
	var m := _margin()
	return [Rect2(m, SIDE_TOP, SIDE_W * k, SIDE_H * k), Rect2(size.x - m - SIDE_W * k, SIDE_TOP, SIDE_W * k, SIDE_H * k)]


func _process(delta: float) -> void:
	# 重開之後整頁被收起來，就不要再往下跑：不然玩到一半會聽到上一局結算頁的音效
	if not is_visible_in_tree() or run.is_empty():
		return
	t += delta
	if not _arrived and t >= SLIDE:
		_arrived = true
		arrived.emit()
	var rows := clampi(int((t - ROWS_FROM) / ROW_EVERY) + 1, 0, 4) if t >= ROWS_FROM else 0
	while _rows_seen < rows:
		if int(run.parts[_rows_seen]) > 0:
			cue.emit("tick")
		_rows_seen += 1
	if not _popped and t >= _score_at():
		_popped = true
		if run.record:
			cue.emit("record")
	var cards := _cards_now()
	if cards > _cards_seen:
		_cards_seen = cards
		cue.emit("card")


# ---------- 時間 ----------

func _score_at() -> float:
	return ROWS_FROM + ROW_EVERY * 3.0 + ROW_COUNT


func _cards_at() -> float:
	return _score_at() + CARDS_AFTER + (0.3 if run.get("record", false) else 0.0)


func _new() -> Array:
	return run.get("got", [])


func _cards_now() -> int:
	return clampi(int((t - _cards_at()) / CARD_EVERY) + 1, 0, _new().size()) if t >= _cards_at() else 0


func _row_share(k: int) -> float:
	return clampf((t - ROWS_FROM - ROW_EVERY * k) / ROW_COUNT, 0.0, 1.0)


func _back_out(x: float) -> float:
	var c := 1.70158
	return 1.0 + (c + 1.0) * pow(x - 1.0, 3.0) + c * pow(x - 1.0, 2.0)


func _slide_y() -> float:
	return (1.0 - _back_out(clampf(t / SLIDE, 0.0, 1.0))) * size.y


func _side_in() -> float:
	return pow(1.0 - clampf((t - 0.1) / SLIDE, 0.0, 1.0), 3.0) * 620.0


# ---------- 版面 ----------

## 左右留多少：有瀏海的長螢幕多留一點
func _margin() -> float:
	return size.x * 0.065 if size.x / maxf(size.y, 1.0) > 1.95 else 36.0


func _side_scale() -> float:
	return clampf((size.x * 0.5 - BANNER_HALF - _margin()) / SIDE_W, 0.7, 1.0)


func _place() -> void:
	if retry == null:
		return
	var top := BODY_TOP + _slide_y()
	retry.position = Vector2(size.x * 0.5 - 170.0, top + 290.0)
	badges.position = Vector2(size.x * 0.5 - 170.0, top + 366.0)


func _draw() -> void:
	if run.is_empty():
		return
	var k := _side_scale()
	_draw_center(size.x * 0.5, BODY_TOP + _slide_y())
	_xf(Vector2(_margin() - _side_in(), SIDE_TOP), k)
	_draw_rows()
	_xf(Vector2(size.x - _margin() - SIDE_W * k + _side_in(), SIDE_TOP), k)
	_draw_cards()
	_xf()


# ---------- 中間 ----------

func _draw_center(cx: float, top: float) -> void:
	var settled := t >= _score_at()
	var record: bool = run.record and settled
	_text(death_text, Vector2(cx, top + 26.0), 26, Game.PLAYER_COLORS[run.dead].lightened(0.1), 0)

	# 大分數：照最後的寬度置中，數字跑的時候靠右，才不會左右晃
	var shown := 0.0
	for n in 4:
		shown += float(run.parts[n]) * _row_share(n)
	var final_w := font.get_string_size(str(int(run.score)), HORIZONTAL_ALIGNMENT_LEFT, -1, 124).x
	var unit_w := font.get_string_size("分", HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	var total_w := final_w + 10.0 + unit_w
	var base := top + 150.0
	var mid := Vector2(cx, base - 44.0)
	var pop := 1.0
	if run.record and settled:
		pop += 0.12 * sin(PI * clampf((t - _score_at()) / POP, 0.0, 1.0))
		_burst.position = mid
		_burst.t = clampf((t - _score_at()) / 0.7, 0.01, 1.0)
	_xf(mid * (1.0 - pop), pop)
	var col := YELLOW if record else CREAM
	_text(str(int(round(shown))), Vector2(cx - total_w * 0.5 + final_w, base), 124, col, 1)
	_text("分", Vector2(cx + total_w * 0.5 - unit_w, base), 44, col, -1)
	_xf()

	# 兩隻角色站在分數兩邊：被打到的那隻扁掉、另一隻看著牠；破紀錄就一起跳
	for i in 2:
		var at := Vector2(cx + (total_w * 0.5 + 72.0) * (-1.0 if i == 0 else 1.0), base - 40.0)
		if record:
			var hop := absf(sin((t - _score_at()) * 6.0 + i * 1.3)) * 16.0
			_buddy(at - Vector2(0, hop), i, "happy")
		else:
			_buddy(at, i, "dead" if i == run.dead else "look")

	_draw_record_line(cx, top + 196.0, settled)
	_draw_hands(cx, top + 238.0)
	_text("或是兩根拇指放上去" if touch else "或是按空白鍵", Vector2(cx, top + 446.0), 20, Color(CREAM, 0.7), 0)


## 分數下面那一行：平常寫離紀錄多遠，破紀錄換成黃色標籤
func _draw_record_line(cx: float, base: float, settled: bool) -> void:
	var old: int = run.old_best
	if not run.record:
		var text := "最佳 %d 分　還差 %d 分" % [old, old - int(run.score)]
		if old == int(run.score):
			text = "最佳 %d 分　跟紀錄一樣" % old
		_text(text, Vector2(cx, base), 24, CREAM, 0)
		return
	if not settled:
		if old > 0:
			_text("最佳 %d 分" % old, Vector2(cx, base), 24, Color(CREAM, 0.7), 0)
		return
	var note := "比之前多 %d 分" % (int(run.score) - old) if old > 0 else "第一個紀錄"
	var tag_w := font.get_string_size("新紀錄", HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 32.0
	var note_w := font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var x := cx - (tag_w + 14.0 + note_w) * 0.5
	var grow := _back_out(clampf((t - _score_at()) / POP, 0.0, 1.0))
	var tag_mid := Vector2(x + tag_w * 0.5, base - 9.0)
	_xf(tag_mid, grow)
	draw_style_box(_tag_box, Rect2(-tag_w * 0.5, -18.0, tag_w, 36.0))
	_text("新紀錄", Vector2(0, 9.0), 24, INK, 0)
	_xf()
	_text(note, Vector2(x + tag_w + 14.0, base), 24, YELLOW, -1)


## 兩隻各先被打到幾次，一條兩個顏色的橫條。看得出哪一隻手比較弱
func _draw_hands(cx: float, base: float) -> void:
	var left: int = progress.first_hit[0]
	var right: int = progress.first_hit[1]
	var bar := Rect2(cx - 90.0, base - 13.0, 180.0, 8.0)
	var share := float(left) / maxf(1.0, left + right)
	draw_rect(bar, Color(Game.PLAYER_COLORS[1], 0.9))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y)), Game.PLAYER_COLORS[0])
	_text("左手 %d 次" % left, Vector2(bar.position.x - 14.0, base), 20, Game.PLAYER_COLORS[0].lightened(0.2), 1)
	_text("右手 %d 次" % right, Vector2(bar.end.x + 14.0, base), 20, Game.PLAYER_COLORS[1].lightened(0.15), -1)
	_text("哪一隻先被打到", Vector2(cx, base + 24.0), 16, Color(CREAM, 0.55), 0)


func _buddy(at: Vector2, i: int, mood: String) -> void:
	var r := 30.0
	var col := Game.PLAYER_COLORS[i]
	if mood == "dead":
		at += Vector2(0, r * 0.3)
		draw_set_transform(at, 0.0, Vector2(1.4, 0.78))
		draw_circle(Vector2.ZERO, r, col)
		_xf()
		for sx: float in [-16.0, 16.0]:
			var e := at + Vector2(sx, -2.0)
			draw_line(e + Vector2(-7, -7), e + Vector2(7, 7), EYE_INK, 5.5, true)
			draw_line(e + Vector2(7, -7), e + Vector2(-7, 7), EYE_INK, 5.5, true)
		return
	draw_circle(at, r, col)
	for sx: float in [-13.0, 13.0]:
		var e := at + Vector2(sx, -4.0)
		if mood == "happy":
			draw_arc(e + Vector2(0, 4.0), 8.0, PI * 1.1, PI * 1.9, 12, EYE_INK, 5.0, true)
		else:
			# 看著中間那隻扁掉的同伴
			draw_circle(e, 11.5, Color.WHITE)
			draw_circle(e + Vector2(5.0 if i == 0 else -5.0, 2.0), 5.6, EYE_INK)


# ---------- 左上：這一局 ----------

func _draw_rows() -> void:
	var dim := Color(CREAM, 0.6)
	_text("這一局", Vector2(0, 26.0), 22, dim, -1)
	_text("第 %d 局" % progress.plays, Vector2(SIDE_W, 26.0), 22, dim, 1)
	var labels := [
		"撐了 %.1f 秒" % run.seconds,
		"撿道具 %d 個" % run.items,
		"護盾擋下 %d 次" % run.blocks,
		"擦邊閃過 %d 次" % run.grazes,
	]
	var total := 0.0
	for n in 4:
		var share := _row_share(n)
		total += float(run.parts[n]) * share
		if t < ROWS_FROM + ROW_EVERY * n:
			continue
		var has: bool = int(run.parts[n]) > 0
		var a := (1.0 if has else 0.45) * minf(1.0, share * 2.0)
		var at := Vector2(-18.0 * (1.0 - share), 74.0 + 42.0 * n)
		_text(labels[n], at, 24, Color(CREAM, a), -1)
		var value := int(round(float(run.parts[n]) * share))
		_text(str(value) if n == 0 else "+%d" % value, Vector2(SIDE_W, at.y + 1.0), 26,
			Color(YELLOW if n > 0 and has else CREAM, a), 1)
	draw_rect(Rect2(0, 222.0, SIDE_W, 2.0), Color(CREAM, 0.25))
	var settled: bool = t >= _score_at()
	_text("分數", Vector2(0, 268.0), 24, CREAM, -1)
	_text(str(int(round(total))), Vector2(SIDE_W, 272.0), 40, YELLOW if run.record and settled else CREAM, 1)
	_text("每秒 %d 分・道具 %d・擋下 %d・擦邊 %d" % [Game.SCORE_PER_SECOND, Game.SCORE_ITEM, Game.SCORE_BLOCK, Game.SCORE_GRAZE],
		Vector2(0, 306.0), 16, Color(CREAM, 0.5), -1)


# ---------- 右上：成就 ----------

func _draw_cards() -> void:
	var got := _new()
	if got.is_empty():
		_draw_next()
		return
	if t < _cards_at():
		return
	_text("拿到成就！" if got.size() == 1 else "拿到 %d 個成就！" % got.size(), Vector2(SIDE_W * 0.5, 26.0), 22, YELLOW, 0)
	# 放不下三張以上：前兩張照放，第三格寫還有幾個
	var fit := MAX_CARDS if got.size() <= MAX_CARDS else MAX_CARDS - 1
	for n in mini(_cards_now(), fit):
		var grow := _back_out(clampf((t - _cards_at() - CARD_EVERY * n) / CARD_POP, 0.0, 1.0))
		_card(Achievements.find(got[n]), 44.0 + (CARD_H + CARD_GAP) * n, true, grow)
	if got.size() > fit and _cards_now() > fit:
		_text("還有 %d 個，按成就看" % (got.size() - fit),
			Vector2(SIDE_W * 0.5, 44.0 + (CARD_H + CARD_GAP) * fit + 50.0), 22, YELLOW, 0)


## 這一局沒有新成就：放最接近的那一個和它的進度
func _draw_next() -> void:
	if t < _score_at():
		return
	var a := Achievements.next_goal(progress)
	if a.is_empty():
		_text("成就 %d / %d" % [progress.got.size(), Achievements.LIST.size()], Vector2(SIDE_W * 0.5, 26.0), 22, Color(CREAM, 0.6), 0)
		return
	_text("下一個成就", Vector2(SIDE_W * 0.5, 26.0), 22, Color(CREAM, 0.6), 0)
	_card(a, 44.0, false, 1.0)
	var now := minf(float(Achievements.values(progress)[a.stat]), float(a.goal))
	var bar := Rect2(0, 44.0 + CARD_H + 14.0, SIDE_W, 8.0)
	draw_rect(bar, Color(CREAM, 0.2))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * now / float(a.goal), bar.size.y)), YELLOW)
	_text("%d / %d" % [int(now), a.goal], Vector2(SIDE_W, bar.end.y + 28.0), 20, Color(CREAM, 0.7), 1)


## 一張成就卡：左邊徽章，右邊名字和條件。grow 是彈出來的大小，1 是定位
func _card(a: Dictionary, top: float, on: bool, grow: float) -> void:
	var base := _draw_base
	var mid := Vector2(SIDE_W * 0.5, top + CARD_H * 0.5)
	draw_set_transform_matrix(base * Transform2D(0.0, Vector2(grow, grow), 0.0, mid))
	draw_style_box(_card_box[1 if on else 0], Rect2(-SIDE_W * 0.5, -CARD_H * 0.5, SIDE_W, CARD_H))
	Badge.draw(self, font, Vector2(-SIDE_W * 0.5 + 46.0, 0), 28.0, a.icon, on)
	var x := -SIDE_W * 0.5 + 88.0
	_text(a.name, Vector2(x, -8.0), 24, YELLOW if on else CREAM, -1)
	draw_multiline_string(font, Vector2(x, 16.0), a.desc, HORIZONTAL_ALIGNMENT_LEFT, SIDE_W - 100.0, 17, 2, Color(CREAM, 0.75))
	draw_set_transform_matrix(base)


# ---------- 小工具 ----------

## 之後畫的東西都移到 at、放大 zoom 倍。順便記下來，_card 要在這上面再疊一層
func _xf(at := Vector2.ZERO, zoom := 1.0) -> void:
	_draw_base = Transform2D(0.0, Vector2(zoom, zoom), 0.0, at)
	draw_set_transform_matrix(_draw_base)


## at 是字的基線。align：-1 靠左、0 置中、1 靠右
func _text(text: String, at: Vector2, px: int, color: Color, align := -1) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := at.x if align < 0 else (at.x - w * 0.5 if align == 0 else at.x - w)
	draw_string(font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _box(fill: Color, radius: int, border: Color, border_w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	return sb
