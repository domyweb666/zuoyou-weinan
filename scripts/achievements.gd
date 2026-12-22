class_name Achievements
## 成就：清單與判定。不碰畫面、不碰檔案。
## 加一個成就：LIST 加一行，stat 用 values() 裡算的名字，icon 用 badge.gd 認得的圖案或一小段數字。
## 順序就是成就頁的排法，一排 7 個：第一排是秒數，第二排看一局的表現，第三排是慢慢累積的。

const EARLY_SECONDS := 3.0       # 「還沒暖身」：這麼快就被打到
const NEAR_POINTS := 10          # 「就差一點」：離紀錄幾分以內
const NEAR_MIN_BEST := 150       # 紀錄太低時差一點很容易，不算
const EVEN_MIN := 10             # 「左右為難」：兩隻至少各先被打到幾次

const LIST: Array[Dictionary] = [
	{"id": "t10", "name": "暖身完成", "desc": "撐過 10 秒", "icon": "10", "stat": "best", "goal": 10},
	{"id": "t20", "name": "左右開弓", "desc": "撐過 20 秒", "icon": "20", "stat": "best", "goal": 20},
	{"id": "t30", "name": "一心二用", "desc": "撐過 30 秒", "icon": "30", "stat": "best", "goal": 30},
	{"id": "t45", "name": "雙手萬能", "desc": "撐過 45 秒", "icon": "45", "stat": "best", "goal": 45},
	{"id": "t60", "name": "撐過一分鐘", "desc": "撐過 60 秒", "icon": "60", "stat": "best", "goal": 60},
	{"id": "t90", "name": "左右腦分家", "desc": "撐過 90 秒", "icon": "90", "stat": "best", "goal": 90},
	{"id": "t120", "name": "這不是人類", "desc": "撐過 120 秒", "icon": "120", "stat": "best", "goal": 120},
	{"id": "block1", "name": "好險", "desc": "用護盾擋下一次", "icon": "shield", "stat": "run_blocks", "goal": 1},
	{"id": "graze10", "name": "擦身而過", "desc": "一局擦邊閃過 10 次", "icon": "graze", "stat": "run_grazes", "goal": 10},
	{"id": "items5", "name": "看到就撿", "desc": "一局撿 5 個道具", "icon": "gem", "stat": "run_items", "goal": 5},
	{"id": "both", "name": "雙重保護", "desc": "兩隻同時有護盾", "icon": "shields", "stat": "both", "goal": 1},
	{"id": "bare", "name": "不靠道具", "desc": "不撿道具撐過 30 秒", "icon": "bare", "stat": "bare_seconds", "goal": 30},
	{"id": "clear15", "name": "一掃而空", "desc": "清場一次清掉 15 個", "icon": "rays", "stat": "cleared", "goal": 15},
	{"id": "score1000", "name": "四位數", "desc": "一局拿到 1000 分", "icon": "1000", "stat": "best_score", "goal": 1000},
	{"id": "early", "name": "還沒暖身", "desc": "3 秒內就被打到", "icon": "dead", "stat": "early", "goal": 1},
	{"id": "near", "name": "就差一點", "desc": "差 10 分以內沒破紀錄", "icon": "near", "stat": "near", "goal": 1},
	{"id": "plays50", "name": "再一局就好", "desc": "玩了 50 局", "icon": "again", "stat": "plays", "goal": 50},
	{"id": "minutes10", "name": "停不下來", "desc": "加起來撐了 10 分鐘", "icon": "clock", "stat": "seconds", "goal": 600},
	{"id": "grazes300", "name": "擦邊高手", "desc": "加起來擦邊閃過 300 次", "icon": "graze2", "stat": "grazes", "goal": 300},
	{"id": "blocks20", "name": "硬碰硬", "desc": "護盾加起來擋下 20 次", "icon": "shield2", "stat": "blocks", "goal": 20},
	{"id": "even", "name": "左右為難", "desc": "兩隻先被打到的次數一樣，各 10 次以上", "icon": "halves", "stat": "even", "goal": 1},
]
## 會一局一局累積的，成就頁和「下一個成就」可以畫進度
const COUNTED := ["best", "best_score", "plays", "seconds", "grazes", "blocks"]


## 一局結束、progress 已經把這一局加進去之後呼叫。回傳這一局才拿到的成就 id，並記進 progress.got
static func check(progress: Progress, run: Dictionary) -> Array:
	var v := values(progress)
	var seconds: float = run.seconds
	v.run_blocks = run.blocks
	v.run_grazes = run.grazes
	v.run_items = run.items
	v.both = int(run.both)
	v.bare_seconds = seconds if run.items == 0 else 0.0
	v.cleared = run.cleared
	v.early = int(seconds < EARLY_SECONDS)
	v.near = int(run.old_best >= NEAR_MIN_BEST and not run.record and run.old_best - run.score <= NEAR_POINTS)
	v.even = int(progress.first_hit[0] == progress.first_hit[1] and progress.first_hit[0] >= EVEN_MIN)
	var got := []
	for a in LIST:
		if not progress.got.has(a.id) and float(v[a.stat]) >= float(a.goal):
			got.append(a.id)
			progress.got[a.id] = true
	return got


static func values(progress: Progress) -> Dictionary:
	return {"best": progress.best, "best_score": progress.best_score, "plays": progress.plays,
		"seconds": progress.seconds, "grazes": progress.grazes, "blocks": progress.blocks}


static func find(id: String) -> Dictionary:
	for a in LIST:
		if a.id == id:
			return a
	return {}


## 還沒拿到、數得出進度的成就裡，完成比例最高的那個；都拿完了回傳空的
static func next_goal(progress: Progress) -> Dictionary:
	var v := values(progress)
	var pick := {}
	var top := -1.0
	for a in LIST:
		if progress.got.has(a.id) or not a.stat in COUNTED:
			continue
		var share := float(v[a.stat]) / float(a.goal)
		if share > top:
			top = share
			pick = a
	return pick


## 加成就系統之前就有紀錄的人：秒數與分數的成就直接補給他，不跳通知
static func backfill(progress: Progress) -> void:
	var v := values(progress)
	for a in LIST:
		if (a.stat == "best" or a.stat == "best_score") and float(v[a.stat]) >= float(a.goal):
			progress.got[a.id] = true
