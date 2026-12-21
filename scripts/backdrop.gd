class_name Backdrop
extends RefCounted
## 背景：上下漸層、後面幾階方塊、直的光柱、慢慢往上飄的碎片。
## 顏色跟著成就走，每拿到一個就換一套，用一秒左右漸變過去。

# 每一套：上緣、下緣、光的顏色。底色都壓暗，角色兩色才會是畫面上最亮的東西
const PALETTES: Array = [
	[Color8(16, 30, 52), Color8(30, 52, 86), Color8(70, 150, 200)],     # 開局 深藍
	[Color8(22, 24, 60), Color8(44, 44, 100), Color8(110, 120, 230)],   # 10 秒 靛
	[Color8(40, 22, 60), Color8(86, 36, 86), Color8(200, 110, 210)],    # 20 秒 紫
	[Color8(12, 36, 34), Color8(24, 70, 58), Color8(80, 200, 150)],     # 30 秒 墨綠
	[Color8(34, 26, 24), Color8(72, 52, 46), Color8(205, 160, 140)],    # 45 秒 暖褐（不用金色，黃色道具才看得到）
	[Color8(46, 16, 28), Color8(88, 28, 44), Color8(235, 110, 130)],    # 60 秒 酒紅（偏玫瑰，跟橘紅角色分開）
	[Color8(50, 16, 44), Color8(100, 30, 80), Color8(255, 110, 170)],   # 90 秒 深莓
	[Color8(20, 28, 36), Color8(50, 62, 76), Color8(170, 200, 220)],    # 120 秒 鋼灰
]
const LOOP_FROM := 1          # 用完之後從第幾套開始輪，開局的深藍不再回來
const FADE_SPEED := 3.0       # 越大換色越快，3 大約一秒
const DUST_COUNT := 60        # 舊手機掉格先砍這個

# 光柱：位置（畫面寬的比例）、寬度（像素）、亮度、左右晃的速度
const BEAMS: Array = [
	[0.16, 90.0, 0.16, 0.11],
	[0.27, 26.0, 0.22, 0.17],
	[0.49, 300.0, 0.05, 0.07],
	[0.72, 140.0, 0.13, 0.13],
	[0.85, 18.0, 0.25, 0.19],
]

var top: Color = PALETTES[0][0]
var bottom: Color = PALETTES[0][1]
var beam: Color = PALETTES[0][2]

var boost := 0.0                   # 設成 1 光柱會亮一拍再退掉，拿到成就時用

var _stage := 0
var _t := 0.0
var _blocks: Array[Rect2] = []     # x、寬、高都是畫面的比例
var _dust: Array[Vector3] = []     # x、y 是畫面比例，z 是大小與速度的係數


func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var x := 0.0
	while x < 1.0:
		var w := rng.randf_range(0.07, 0.17)
		_blocks.append(Rect2(x, 0.0, w, rng.randf_range(0.17, 0.58)))
		x += w
	for i in DUST_COUNT:
		_dust.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.4, 1.0)))


static func palette(stage: int) -> Array:
	if stage < PALETTES.size():
		return PALETTES[stage]
	return PALETTES[LOOP_FROM + (stage - PALETTES.size()) % (PALETTES.size() - LOOP_FROM)]


## instant 給 true 就直接換，不漸變（重開一局時用）
func set_stage(stage: int, instant := false) -> void:
	_stage = stage
	if instant:
		var p := palette(stage)
		top = p[0]
		bottom = p[1]
		beam = p[2]


func update(dt: float) -> void:
	_t += dt
	boost = maxf(0.0, boost - dt * 2.2)
	var p := palette(_stage)
	var k := 1.0 - exp(-dt * FADE_SPEED)
	top = top.lerp(p[0], k)
	bottom = bottom.lerp(p[1], k)
	beam = beam.lerp(p[2], k)


func draw(c: CanvasItem, size: Vector2) -> void:
	c.draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
		PackedColorArray([top, top, bottom, bottom]))

	for b in _blocks:
		var h := b.size.y * size.y
		c.draw_rect(Rect2(b.position.x * size.x, size.y - h, b.size.x * size.x + 1.0, h), Color(beam, 0.07))

	for b: Array in BEAMS:
		var x: float = (b[0] + 0.015 * sin(_t * b[3] * TAU)) * size.x
		var w: float = b[1]
		var soft := minf(w * 0.5, 14.0)   # 兩邊淡出去，不要硬邊
		var a: float = b[2] * (0.85 + 0.15 * sin(_t * 0.9 + b[0] * 20.0)) * (1.0 + 1.6 * boost)
		var on := Color(beam, a)
		var off := Color(beam, 0.0)
		_quad(c, x, x + soft, size.y, off, on)
		_quad(c, x + soft, x + w - soft, size.y, on, on)
		_quad(c, x + w - soft, x + w, size.y, on, off)

	for d in _dust:
		var y := fposmod(d.y - _t * 0.012 * d.z, 1.0)
		var s := 2.0 + 2.5 * d.z
		c.draw_rect(Rect2(d.x * size.x, y * size.y, s, s), Color(beam, 0.18 + 0.4 * d.z * absf(sin(_t * d.z + d.x * 40.0))))


func _quad(c: CanvasItem, x0: float, x1: float, h: float, left: Color, right: Color) -> void:
	if x1 - x0 < 0.5:
		return
	c.draw_polygon(
		PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, h), Vector2(x0, h)]),
		PackedColorArray([left, right, right, left]))
