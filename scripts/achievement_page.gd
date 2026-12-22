class_name AchievementPage
extends CanvasLayer
## 成就頁：一排 7 個、共三排的徽章牆，點一個在下面看條件和進度。
## 沒拿到的是暗的；這一局才拿到的右上角有一顆黃點。開始畫面與結算頁都能進來。

const BG := Color("0b2531")   # 跟授權頁同一個底色
const CREAM := Color("f5e8d1")
const YELLOW := Color("ffca52")
const COLS := 7
const SIDE := 0.08            # 左右各留這麼多，閃開瀏海
const GRID_TOP := 112.0
const CELL_H := 138.0

var progress: Progress
var fresh := {}               # 這一局才拿到的 id
var picked := 0
var _font: Font
var _board: Board


## 整頁的內容都畫在這一塊上，點徽章也是它在收
class Board extends Control:
	var page: AchievementPage

	func _draw() -> void:
		page._paint(self)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			page._pick_at(event.position, size)


func build(font: Font) -> void:
	_font = font
	layer = 5
	visible = false
	var back := ColorRect.new()
	back.color = BG
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_board = Board.new()
	_board.page = self
	_board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_board)

	var close := Button.new()
	close.name = "Back"
	close.text = "返回"
	close.focus_mode = Control.FOCUS_NONE
	close.anchor_left = SIDE
	close.anchor_right = SIDE
	close.offset_top = 20.0
	close.offset_bottom = 88.0
	close.offset_right = 140.0
	close.add_theme_font_override("font", font)
	close.add_theme_font_size_override("font_size", 28)
	close.add_theme_color_override("font_color", CREAM)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("1e3456")
	box.set_corner_radius_all(18)
	for style_name in ["normal", "hover", "pressed"]:
		close.add_theme_stylebox_override(style_name, box)
	close.pressed.connect(hide)
	add_child(close)


## new_ids：這一局才拿到的成就，從結算頁進來時會先選它
func open(save: Progress, new_ids: Array = []) -> void:
	progress = save
	fresh.clear()
	for id in new_ids:
		fresh[id] = true
	# 先選剛拿到的；沒有就選第一個還沒拿到的；都拿完選第一個
	picked = 0
	var found := false
	for want_fresh in [true, false]:
		for n in Achievements.LIST.size():
			var id: String = Achievements.LIST[n].id
			if not found and (fresh.has(id) if want_fresh else not progress.got.has(id)):
				picked = n
				found = true
	_board.queue_redraw()
	show()


func _cell(n: int, size: Vector2) -> Rect2:
	var left := size.x * SIDE
	var w := (size.x - left * 2.0) / COLS
	@warning_ignore("integer_division")
	return Rect2(left + w * (n % COLS), GRID_TOP + CELL_H * (n / COLS), w, CELL_H)


func _pick_at(at: Vector2, size: Vector2) -> void:
	for n in Achievements.LIST.size():
		if _cell(n, size).has_point(at):
			picked = n
			_board.queue_redraw()


func _paint(c: Control) -> void:
	if progress == null:
		return
	var size := c.size
	var cx := size.x * 0.5
	_text(c, "成就　%d / %d" % [progress.got.size(), Achievements.LIST.size()], Vector2(cx, 68.0), 36, CREAM)
	for n in Achievements.LIST.size():
		var a: Dictionary = Achievements.LIST[n]
		var has: bool = progress.got.has(a.id)
		var r := _cell(n, size)
		if n == picked:
			var frame := StyleBoxFlat.new()
			frame.bg_color = Color(CREAM, 0.06)
			frame.border_color = YELLOW if has else Color(CREAM, 0.6)
			frame.set_border_width_all(2)
			frame.set_corner_radius_all(16)
			c.draw_style_box(frame, r.grow(-4.0))
		var mid := Vector2(r.get_center().x, r.position.y + 52.0)
		Badge.draw(c, _font, mid, 36.0, a.icon, has)
		if fresh.has(a.id):
			c.draw_circle(mid + Vector2(30, -30), 9.0, BG)
			c.draw_circle(mid + Vector2(30, -30), 6.5, YELLOW)
		_text(c, a.name, Vector2(r.get_center().x, r.position.y + 118.0), 20, CREAM if has else Color(CREAM, 0.55))

	# 下面：選到的那一個的條件與進度
	var a: Dictionary = Achievements.LIST[picked]
	var has: bool = progress.got.has(a.id)
	var y := GRID_TOP + CELL_H * 3.0 + 40.0
	_text(c, "%s：%s" % [a.name, a.desc], Vector2(cx, y), 26, YELLOW if has else CREAM)
	if has:
		_text(c, "拿到了", Vector2(cx, y + 38.0), 22, YELLOW)
	elif a.stat in Achievements.COUNTED:
		_text(c, "現在 %d / %d" % [int(Achievements.values(progress)[a.stat]), a.goal], Vector2(cx, y + 38.0), 22, Color(CREAM, 0.7))
	else:
		_text(c, "還沒拿到", Vector2(cx, y + 38.0), 22, Color(CREAM, 0.7))
	_text(c, "分數：每秒 %d 分・撿道具 %d 分・護盾擋下 %d 分・擦邊閃過 %d 分（障礙物擦過身邊沒打到）" % [
		Game.SCORE_PER_SECOND, Game.SCORE_ITEM, Game.SCORE_BLOCK, Game.SCORE_GRAZE],
		Vector2(cx, size.y - 28.0), 18, Color(CREAM, 0.5))


func _text(c: Control, text: String, at: Vector2, px: int, color: Color) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	c.draw_string(_font, Vector2(at.x - w * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
