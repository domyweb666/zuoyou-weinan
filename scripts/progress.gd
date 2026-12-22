class_name Progress
extends RefCounted
## 玩家留下來的東西：最佳紀錄、局數、累計數字、拿到的成就。讀寫存檔只在這支。
## 舊存檔只有 score/best（秒）與 score/plays，其他欄位沒有就從 0 開始，最佳分數用最佳秒數換算。

const NUM_MAX := 1000000000     # 超過這個數字只可能是檔案被改過

var best := 0.0                  # 最久撐了幾秒
var best_score := 0              # 最高分
var plays := 0
var seconds := 0.0               # 加起來撐了幾秒
var grazes := 0
var blocks := 0
var items := 0
var first_hit: Array[int] = [0, 0]   # 藍綠、橘紅各先被打到幾次
var got := {}                    # 拿到的成就 id -> true


func load_file(path: String) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	best = _float(cfg, "score", "best")
	plays = _int(cfg, "score", "plays")
	# 分數是後來才加的：沒存過就用最佳秒數換算（一秒 10 分），舊玩家的紀錄才不會歸零
	best_score = _int(cfg, "score", "best_score") if cfg.has_section_key("score", "best_score") \
		else roundi(best * Game.SCORE_PER_SECOND)
	seconds = _float(cfg, "totals", "seconds")
	grazes = _int(cfg, "totals", "grazes")
	blocks = _int(cfg, "totals", "blocks")
	items = _int(cfg, "totals", "items")
	first_hit = [_int(cfg, "first_hit", "left"), _int(cfg, "first_hit", "right")]
	for a in Achievements.LIST:
		if cfg.get_value("got", a.id, false) is bool and cfg.get_value("got", a.id, false):
			got[a.id] = true
	Achievements.backfill(self)


func save_file(path: String) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("score", "best", best)
	cfg.set_value("score", "plays", plays)
	cfg.set_value("score", "best_score", best_score)
	cfg.set_value("totals", "seconds", seconds)
	cfg.set_value("totals", "grazes", grazes)
	cfg.set_value("totals", "blocks", blocks)
	cfg.set_value("totals", "items", items)
	cfg.set_value("first_hit", "left", first_hit[0])
	cfg.set_value("first_hit", "right", first_hit[1])
	for id in got:
		cfg.set_value("got", id, true)
	cfg.save(path)


## 把一局加進來。run 是 Game._finish_run() 整理好的那一局
func add_run(run: Dictionary) -> void:
	plays += 1
	seconds += run.seconds
	grazes += run.grazes
	blocks += run.blocks
	items += run.items
	first_hit[run.dead] += 1
	best = maxf(best, run.seconds)
	best_score = maxi(best_score, run.score)


func _int(cfg: ConfigFile, section: String, key: String) -> int:
	var v: Variant = cfg.get_value(section, key, 0)
	return int(v) if (v is int or v is float) and v >= 0 and v <= NUM_MAX else 0


func _float(cfg: ConfigFile, section: String, key: String) -> float:
	var v: Variant = cfg.get_value(section, key, 0.0)
	return float(v) if (v is int or v is float) and v >= 0.0 and v <= NUM_MAX else 0.0
