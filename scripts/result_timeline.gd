class_name ResultTimeline
extends Control
## 結算頁的成就時間線：一條線、每個成就一個點，黃線走到這一局撐到的位置。
## 拿過的成就是實心黃點，還沒拿到的是空心；這一局才第一次拿到的會多一圈光。

const YELLOW := Color("ffca52")
const CREAM := Color("f5e8d1")
const DOT_R := 12.0
const LINE_Y := 16.0

var font: Font
var marks: Array[float] = []     # 每個成就的秒數
var best := 0.0                  # 含這一局的最佳秒數
var prev_best := 0.0             # 這一局之前的最佳
var shown := 0.0:                # 黃線現在走到幾秒，結算頁滑進來時從 0 跑到這一局的秒數
	set(v):
		shown = v
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(860, 62)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 第幾秒在線上的哪裡。點是等距排的，所以要一段一段換算
func _x_at(seconds: float) -> float:
	var left := DOT_R + 4.0
	var step := (size.x - left * 2.0) / float(marks.size() - 1)
	var from := 0.0
	for n in marks.size():
		if seconds <= marks[n]:
			# 第一個成就之前的那段，從線的左邊外面一點開始算
			var x0 := left + step * (n - 1) if n > 0 else left - step * 0.5
			return maxf(0.0, lerpf(x0, left + step * n, (seconds - from) / (marks[n] - from)))
		from = marks[n]
	return size.x - left


func _draw() -> void:
	if marks.size() < 2:
		return
	var left := DOT_R + 4.0
	var step := (size.x - left * 2.0) / float(marks.size() - 1)
	draw_line(Vector2(0, LINE_Y), Vector2(size.x, LINE_Y), Color(CREAM, 0.2), 4.0, true)
	var reach := _x_at(shown)
	draw_line(Vector2(0, LINE_Y), Vector2(reach, LINE_Y), YELLOW, 6.0, true)
	for n in marks.size():
		var at := Vector2(left + step * n, LINE_Y)
		var got := marks[n] <= best
		var passed := marks[n] <= shown          # 黃線跑過了才亮，跟著動畫一顆一顆點起來
		var fresh := got and marks[n] > prev_best
		var on := got and (passed or not fresh)
		if on:
			if fresh:
				draw_circle(at, DOT_R + 7.0, Color(YELLOW, 0.25))
			draw_circle(at, DOT_R, YELLOW)
		else:
			draw_circle(at, DOT_R, Color("1b1626"))
			draw_arc(at, DOT_R, 0.0, TAU, 32, Color(CREAM, 0.45), 2.0, true)
		var text := "%d" % int(marks[n])
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string(font, Vector2(at.x - w * 0.5, LINE_Y + 40.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
			YELLOW if on else Color(CREAM, 0.5))
	draw_circle(Vector2(reach, LINE_Y), 6.0, CREAM)
