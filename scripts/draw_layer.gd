class_name DrawLayer
extends Node2D
## 一層可以另外掛著色器的畫布。要畫什麼由 painter 決定，每次重畫會把自己傳進去。

var painter: Callable


func _draw() -> void:
	if painter.is_valid():
		painter.call(self)
