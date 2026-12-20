class_name Difficulty
extends RefCounted
## 難度表：每顆旋鈕是一串 [秒數, 值, 秒數, 值, ...]，中間直線內插，超過最後一點持平。
## 做法來自 E:\無限難度研究：開局就難、秒數照倍數排、最後一點放在硬下限上。
## 表上任何一點超出硬下限／上限，整份不讀，改用內建的 DEFAULT。

# 人撐不住的界線，寫死在程式裡，難度表不能越過
const FLOORS := {
	"spawn_interval_ms": 150,   # 兩顆障礙之間最短間隔
	"dart_warn_ms": 450,        # 飛鏢預告線最短時間（反應下限 350 加上要判斷瞄的是哪一隻）
	"wall_interval_ms": 4000,   # 兩排尖刺牆之間最短間隔
	"wall_gap_slots": 4,        # 牆的缺口最少幾格（一格 40，兩隻都要鑽得過）
}
const CEILINGS := {
	"speed_permille": 2000,     # 障礙物速度最多到基準的兩倍
}

const DEFAULT := {
	"spawn_interval_ms": [0, 700, 6, 600, 15, 500, 40, 400, 100, 320, 250, 250, 1000, 180],
	"speed_permille": [0, 1000, 6, 1080, 15, 1180, 40, 1320, 100, 1480, 250, 1650, 1000, 1900],
	"dart_warn_ms": [0, 900, 15, 800, 40, 700, 100, 600, 250, 520, 1000, 450],
	"wall_interval_ms": [0, 12000, 40, 10000, 100, 8000, 250, 6500, 1000, 5000],
	"wall_gap_slots": [0, 7, 40, 6, 100, 5, 250, 4],
}

var knobs: Dictionary = DEFAULT.duplicate(true)
var error := ""


func load_file(path: String) -> bool:
	error = _read(path)
	if error != "":
		push_error("難度表 %s 不能用：%s，改用內建的表" % [path, error])
		knobs = DEFAULT.duplicate(true)
		return false
	return true


func _read(path: String) -> String:
	if not FileAccess.file_exists(path):
		return "找不到檔案"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary) or not (parsed.get("knobs") is Dictionary):
		return "格式不對，要有 knobs"
	var loaded: Dictionary = parsed["knobs"]
	for knob in DEFAULT:
		if not loaded.has(knob):
			return "少了 %s" % knob
		var points: Array = loaded[knob]
		if points.size() < 2 or points.size() % 2 != 0 or float(points[0]) != 0.0:
			return "%s 要成對，而且從第 0 秒開始" % knob
		for i in range(0, points.size(), 2):
			if i > 0 and float(points[i]) <= float(points[i - 2]):
				return "%s 的秒數要越來越大" % knob
			var v := float(points[i + 1])
			if FLOORS.has(knob) and v < FLOORS[knob]:
				return "%s 在第 %d 秒是 %d，低於下限 %d" % [knob, points[i], v, FLOORS[knob]]
			if CEILINGS.has(knob) and v > CEILINGS[knob]:
				return "%s 在第 %d 秒是 %d，高於上限 %d" % [knob, points[i], v, CEILINGS[knob]]
	knobs = loaded
	return ""


func value(knob: String, t: float) -> float:
	var points: Array = knobs[knob]
	var last := points.size() - 2
	if t >= float(points[last]):
		return float(points[last + 1])
	for i in range(0, last, 2):
		var t0 := float(points[i])
		var t1 := float(points[i + 2])
		if t < t1:
			return lerpf(float(points[i + 1]), float(points[i + 3]), (t - t0) / (t1 - t0))
	return float(points[last + 1])


## 難度表最後一點在第幾秒
func ramp_end() -> int:
	var end := 0
	for knob in knobs:
		var points: Array = knobs[knob]
		end = maxi(end, int(points[points.size() - 2]))
	return end
