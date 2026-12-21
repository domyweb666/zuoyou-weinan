class_name Burst
extends Control
## 一圈往外噴的小方塊，破紀錄時放在秒數後面。把 t 從 0 推到 1 就是噴一次。

const COUNT := 22

var color := Color("ffca52")
var reach := 260.0
var t := 1.0:
	set(v):
		t = v
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if t <= 0.0 or t >= 1.0:
		return
	var out := 1.0 - pow(1.0 - t, 3.0)   # 一開始衝很快，後面慢下來
	for k in COUNT:
		var a := TAU * k / COUNT + (0.3 if k % 2 == 0 else 0.0)
		var far := reach * (0.55 + 0.45 * fposmod(k * 0.618, 1.0))
		# 橫的噴遠一點，秒數本身是扁的
		var at := Vector2(cos(a) * far * 1.5, sin(a) * far * 0.7) * out
		var s := (6.0 + 6.0 * fposmod(k * 0.37, 1.0)) * (1.0 - t)
		draw_rect(Rect2(at - Vector2(s, s) * 0.5, Vector2(s, s)), Color(color, 1.0 - t))
