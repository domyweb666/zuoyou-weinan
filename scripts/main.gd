class_name Game
extends Node2D
## 左右為難：左手管藍色、右手管橘色，兩隻都要躲開四面八方飛來的障礙物。

const ARENA_R := 310.0
const PLAYER_R := 13.0
const HIT_SCALE := 0.8          # 判定比看到的小一點，擦邊不算
# 移動有兩種，開始畫面和結算頁可以切換：
# 拖曳：拇指移多少，角色就移多少（乘 DRAG_GAIN），拇指停角色就停。沒有死區、沒有中心點
# 搖桿：固定速度，只管方向。推了就走、放開就停、轉彎馬上轉（多米 2026-12-23 定的）
enum MoveBy { DRAG, STICK }
const CONTROL_NAMES: Array[String] = ["現在：直接拖", "現在：搖桿"]
const DRAG_GAIN := 1.5           # 越大拇指越省力，越小越細
const DRAG_MAX_STEP := 24.0      # 一格最多移這麼多，再快會直接穿過尖刺；沒走完的下一格補上
const PLAYER_SPEED := 375.0
# 搖桿的數字都是畫面單位。iPhone 橫拿時 1 單位約 0.09 公釐，所以 11 大概是 1 公釐
const STICK_R := 110.0            # 畫出來的大小（直徑約 2 公分，跟拇指差不多寬）
const STICK_KNOB_R := 40.0        # 拇指那顆
const STICK_THROW := STICK_R - STICK_KNOB_R   # 拇指在圈內時中心點不動，看到的方向就是走的方向；滑出圈外中心點才跟
const STICK_DEAD := 11.0          # 拇指離中心超過這麼多才走，手指放上去的抖動不到這個數
const STICK_KEEP := 7.0           # 已經在走的話，退到這麼近才停。跟上面差一點，拇指停在邊界才不會走走停停
const STICK_GRAB := 2.0          # 手指落在搖桿半徑的幾倍內算按到
const STICK_WIDE_TOP := 0.3       # 玩的時候左右半邊螢幕都能按，只有最上面這一段不算
const SAVE_PATH := "user://save.cfg"
const CONTROL_PATH := "user://control.cfg"
const TRAIL_LEN := 10            # 角色尾巴留幾格。舊手機掉格可以調小

const PLAYER_COLORS: Array[Color] = [Color("20a5a6"), Color("dd5639")]
const PLAYER_NAMES: Array[String] = ["藍綠（左手）", "橘紅（右手）"]
# 色票來自 Baldur - Neon Darkness，延伸出場地兩階與獎勵黃
const BG_COLOR := Color("0f1b26")
const CREAM := Color("f5e8d1")
# 奶油白＝兩隻都會傷；角色的顏色＝只跟那隻有關；黃色＝好東西
const SPIKE_COLOR := CREAM
const MINE_COLOR := CREAM
const DART_COLOR := CREAM
const SHIELD_COLOR := CREAM
const ITEM_COLOR := Color("ffca52")   # 兩隻都能撿的道具
const SLOW_COLOR := ITEM_COLOR

# 撐過這些秒數會跳成就提醒；超過最後一個之後每 30 秒再跳一次
const MILESTONES: Array = [
	[10, "暖身完成"],
	[20, "左右開弓"],
	[30, "一心二用"],
	[45, "雙手萬能"],
	[60, "撐過一分鐘"],
	[90, "左右腦分家"],
	[120, "這不是人類"],
]
const TOAST_TIME := 2.4
const TOAST_COLOR := ITEM_COLOR

# 各種東西幾秒後開始出現
const MINE_FROM := 3.0
const DART_FROM := 6.0
const COLORED_FROM := 10.0
const ITEM_FROM := 12.0
const WALL_FROM := 15.0

# 基準速度，實際速度再乘上難度表的 speed_permille
const DIFFICULTY_PATH := "res://data/difficulty.json"
const SPIKE_SPEED := 230.0
const MINE_SPEED := 90.0
const WALL_SPEED := 170.0
const DART_SPEED := 620.0   # 飛鏢靠預告時間變難，速度不變

const COLORED_CHANCE := 0.35
const ITEM_LIFE := 6.0
const ITEM_R := 18.0
const SLOW_TIME := 3.0
const SLOW_FACTOR := 0.4
const SHIELD_GRACE := 1.0       # 護盾破掉後的短暫保護

# 被打到的子彈時間：先整個停住一下，再用慢動作播完，鏡頭往被打到的地方推近
const HIT_FREEZE := 0.12
const DYING_TIME := 1.5
const DYING_SLOW := 0.12
const DYING_ZOOM := 0.32
const DEATH_VIBRATE_MS := 350
const SHIELD_SLOW_TIME := 0.3    # 護盾被打破也慢一下，比死掉短
const SHIELD_SLOW_FACTOR := 0.2

# 分數：撐著就有分，冒險再加分。每一項都換算得回「等於多撐幾秒」，結算頁會一列一列算給玩家看
const SCORE_PER_SECOND := 10     # 撐 1 秒（每 0.1 秒 1 分）
const SCORE_ITEM := 30           # 撿到一個道具。道具故意放得遠，要跑過去
const SCORE_BLOCK := 50          # 護盾擋下一次
const SCORE_GRAZE := 10          # 擦邊閃過：障礙物擦過身邊沒打到
const GRAZE_MARGIN := 18.0       # 離被打到只差這麼多以內算擦邊（畫面單位；兩個圖案之間大約還有一個尖刺的寬度）
const FLOAT_TIME := 0.8          # 加分的小字飄多久
# 結算頁的音效：一列分數、破紀錄、一張成就。後面是音量（dB）
const RESULT_SOUNDS := {"tick": ["item_appear", -12.0], "record": ["record", 0.0], "card": ["milestone", -3.0]}

# 音樂：soft 給開始與結束畫面，game 給遊戲中
# 後面的數字是量到的響度（LUFS），用來把兩首音量拉齊
const MUSIC_DIR := "res://assets/music/"
const MUSIC_LOUDNESS := {"soft": -23.3, "game": -14.6}
const MUSIC_TARGET := -24.0
const SFX_DIR := "res://assets/sfx/"
const SFX_NAMES := ["start", "death", "shield_get", "shield_break", "slow", "clear",
	"milestone", "record", "dart_warn", "dart_fire", "item_appear", "wall"]
const SFX_VOICES := 8
const FONT_PATH := "res://assets/fonts/NotoSansTC-Bold-subset.otf"

enum State { READY, PLAYING, DYING, OVER }
enum Kind { SPIKE, MINE, DART }
enum ItemKind { SHIELD, SLOW, CLEAR }


class Hazard:
	var kind: int
	var pos: Vector2
	var vel: Vector2
	var r: float
	var owner := -1    # -1 兩隻都會傷；0 或 1 只傷那一隻
	var delay := 0.0   # 還在預告、還沒射出去的秒數
	var rot := 0.0
	var spin := 0.0
	var dead := false
	var near := 0      # 哪一隻擦到過（第 0 位元藍綠、第 1 位元橘紅）
	var grazed := 0    # 哪一隻已經算過擦邊，一個障礙物一隻只算一次


class Item:
	var kind: int
	var owner := -1    # 護盾只有同色的那隻能撿
	var pos: Vector2
	var life := ITEM_LIFE


class Stick:
	var touch := -1
	var origin := Vector2.ZERO   # 搖桿的中心點：手指落下的地方，拇指滑過頭會被拖著走，畫面上的搖桿跟著它畫
	var vec := Vector2.ZERO
	var active := false          # 有沒有在推（過了死區）
	var last := Vector2.ZERO     # 拇指現在的位置
	var drag := Vector2.ZERO     # 拖曳：角色還欠多少沒走
	var shown := Vector2.ZERO    # 畫出來的位置，慢一點點跟上 origin，放開就滑回原位


var state: int = State.READY
var time := 0.0
var progress := Progress.new()   # 最佳紀錄、累計數字、拿到的成就
var run := {}                    # 剛結束的那一局，結算頁照這個畫（_finish_run 整理的）
var save_path := SAVE_PATH       # 自動測試會換成別的檔
var ppos: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var pvel: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var hazards: Array[Hazard] = []
var items: Array[Item] = []
var sticks: Array[Stick] = [Stick.new(), Stick.new()]
var override_moves: Array = []   # 自動試玩用：塞兩個 Vector2 就不讀搖桿
var diff := Difficulty.new()
var look: Look = LookSplit.new()   # 畫面怎麼畫（樣式「一分為二」）
var touch_ui := OS.has_feature("mobile")   # 手機才提示「按住這裡」；電腦用鍵盤
var control: int = MoveBy.DRAG
var save_enabled := true         # 自動試玩會關掉，免得蓋掉真的紀錄

var _rng := RandomNumberGenerator.new()
var _speed := 1.0
var _spawn_t := 0.0
var _wall_t := 0.0
var _item_t := 0.0
var _aim_turn := 0
var _shield_turn := 0
var _slow_t := 0.0
var _blast_t := 0.0
var _blast_pos := Vector2.ZERO
var _shield: Array[bool] = [false, false]
var _grace: Array[float] = [0.0, 0.0]
var _dead_index := -1
var _death_text := ""
var _dying_t := 0.0
var _shake := 0.0
var _armed := true
var _run_items := 0              # 這一局撿了幾個道具
var _run_blocks := 0             # 護盾擋下幾次
var _run_grazes := 0             # 擦邊閃過幾次
var _run_cleared := 0            # 清場一次最多清掉幾個
var _run_both := false           # 兩隻同時有過護盾
var _floaters: Array[Dictionary] = []   # 加分的小字
var _particles: Array[Dictionary] = []
var _pulse := 0.0
var _milestone_i := 0
var _trail: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]   # 角色走過的位置，畫尾巴用
var _mile_fx := 0.0              # 拿到成就後從 1 退到 0，畫那一下的效果用
var _stage := 0                  # 拿到幾個成就了，背景照這個換色
var _font: Font
var _world := Transform2D.IDENTITY   # 這一格場地畫在畫面的哪裡
var _next_extra := 150
var _toast_t := 0.0
var _hit_pos := Vector2.ZERO
var _hit_slow_t := 0.0
var _flash := 0.0
var _zoom := 1.0
var _result_ready := false
var _touches := {}               # 現在按在螢幕上的手指

var _music: AudioStreamPlayer
var _music_name := ""
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_streams := {}
var _sfx_next := 0

var _license: LicensePage
var _license_button: Button
var _time_label: Label
var _toast_label: Label
var _title_label: RichTextLabel
var _sub_label: Label
var _badges: AchievementPage
var _badge_button: Button
var _control_button: Button
var _result: Control
var _res_dim: ColorRect
var _res_page: ResultPage
var _res_button: Button


func _ready() -> void:
	RenderingServer.set_default_clear_color(BG_COLOR)
	_build_ui()
	_build_audio()
	diff.load_file(DIFFICULTY_PATH)
	_load_best()
	look.enter(self)
	_reset_field()
	_show_ready()
	_play_music("soft")
	Ads.start()


# ---------- 輸入 ----------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _on_button(event.position):
				return
			_touches[event.index] = true
			if state == State.OVER:
				_res_page.skip()   # 結算頁的動畫還在跑就點一下：直接跳到最後
			# 搖桿位置固定，手指要按在搖桿附近才抓得到
			_grab_stick(event.index, event.position)
			# 同一根手指重複送「按下」時當成滑動，不然那一次的位置會漏掉
			for s in sticks:
				if s.touch == event.index:
					_push_stick(s, event.position)
		else:
			_touches.erase(event.index)
			for s in sticks:
				if s.touch == event.index:
					s.touch = -1
					s.vec = Vector2.ZERO
					s.active = false
	elif event is InputEventScreenDrag:
		var held := false
		for s in sticks:
			if s.touch == event.index:
				held = true
				_push_stick(s, event.position)
		# 按偏了再滑進來也要抓得到，不用抬手重按
		if not held and state == State.PLAYING:
			_grab_stick(event.index, event.position)


## 這一點算不算按到第 i 支搖桿
func _in_stick_zone(i: int, at: Vector2) -> bool:
	if at.distance_to(_stick_home(i)) <= STICK_R * STICK_GRAB:
		return true
	if state != State.PLAYING:
		return false
	var size := get_viewport_rect().size
	return at.y >= size.y * STICK_WIDE_TOP and (at.x < size.x * 0.5) == (i == 0)


func _grab_stick(index: int, at: Vector2) -> void:
	for i in 2:
		var s: Stick = sticks[i]
		if s.touch == -1 and _in_stick_zone(i, at):
			s.touch = index
			# 手指落在哪，哪裡就是中心：放上去不會動，推出去才走
			s.origin = at
			s.last = at
			s.vec = Vector2.ZERO
			s.active = false


## 拇指滑過頭時中心點跟上去，往回滑才會馬上轉向，不用先滑回搖桿中間
func _push_stick(s: Stick, at: Vector2) -> void:
	s.drag += (at - s.last) * DRAG_GAIN
	s.last = at
	var d := at - s.origin
	if d.length() > STICK_THROW:
		d = d.limit_length(STICK_THROW)
		s.origin = at - d
	s.active = d.length() > (STICK_KEEP if s.active else STICK_DEAD)
	s.vec = d / STICK_THROW


func _keyboard(i: int) -> Vector2:
	var keys := [KEY_A, KEY_D, KEY_W, KEY_S] if i == 0 else [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(keys[0]): v.x -= 1.0
	if Input.is_physical_key_pressed(keys[1]): v.x += 1.0
	if Input.is_physical_key_pressed(keys[2]): v.y -= 1.0
	if Input.is_physical_key_pressed(keys[3]): v.y += 1.0
	return v.normalized()


func _move(i: int) -> Vector2:
	if override_moves.size() == 2:
		return (override_moves[i] as Vector2).limit_length(1.0)
	if not sticks[i].active:
		return _keyboard(i)
	return sticks[i].vec.normalized()


func _stick_home(i: int) -> Vector2:
	var size := get_viewport_rect().size
	return Vector2(size.x * (0.14 if i == 0 else 0.86), size.y * 0.68)


func _any_input() -> bool:
	return not _touches.is_empty() or Input.is_physical_key_pressed(KEY_SPACE)


## 按在授權鈕上、或授權頁開著的時候，這一下不算放上搖桿
func _on_button(at: Vector2) -> bool:
	if _license.visible or _badges.visible:
		return true
	for b: Button in [_license_button, _badge_button, _control_button, _res_page.badges]:
		if b.is_visible_in_tree() and b.get_global_rect().has_point(at):
			return true
	return false


## 背景換到第幾套。instant 給 true 就直接換，不做過場
func _set_stage(stage: int, instant := false) -> void:
	_stage = stage
	look.set_stage(stage, instant)


## 不等下一格，馬上照現在的狀態重畫（截圖測試把 _process 停掉時用）
func refresh() -> void:
	look.update(0.0)
	queue_redraw()


func _wants_start() -> bool:
	if _license.visible or _badges.visible:
		return false
	if Input.is_physical_key_pressed(KEY_SPACE):
		return true
	# 開始畫面和結算頁都要兩根拇指放上搖桿才開始（結算頁也能按按鈕），手一放上去就是玩的姿勢
	return sticks[0].touch != -1 and sticks[1].touch != -1


# ---------- 流程 ----------

func _process(dt: float) -> void:
	_pulse += dt
	for i in 2:
		var s: Stick = sticks[i]
		var held := s.touch != -1
		var to := s.origin if held else _stick_home(i)
		s.shown = to if held or s.shown == Vector2.ZERO else s.shown.lerp(to, 1.0 - exp(-dt * 30.0))
	var world_dt := dt
	var zoom_to := 1.0
	_music.pitch_scale = lerpf(_music.pitch_scale, 0.8 if _slow_t > 0.0 and state == State.PLAYING else 1.0, minf(1.0, dt * 6.0))
	match state:
		State.READY, State.OVER:
			if state == State.READY:
				_idle_orbit()
			if not _armed and not _any_input():
				_armed = true
			if _armed and _wants_start() and (state == State.READY or _result_ready):
				start_game()
		State.PLAYING:
			if _hit_slow_t > 0.0:
				# 慢動作期間計時照常走，不吃玩家的秒數
				_hit_slow_t -= dt
				_step(dt * SHIELD_SLOW_FACTOR)
				if state == State.PLAYING:
					time += dt * (1.0 - SHIELD_SLOW_FACTOR)
			else:
				_step(dt)
		State.DYING:
			_dying_t -= dt
			world_dt = 0.0 if DYING_TIME - _dying_t < HIT_FREEZE else dt * DYING_SLOW
			zoom_to = 1.0 + DYING_ZOOM
			_move_hazards(world_dt)
			if _dying_t <= 0.0:
				state = State.OVER
				_show_over()
				_play_music("soft")
	_update_toast(dt)
	_update_particles(world_dt * 3.0 if state == State.DYING else dt)
	_update_floaters(dt)
	_blast_t = maxf(0.0, _blast_t - dt)
	_shake = maxf(0.0, _shake - dt * (26.0 if state == State.DYING else 40.0))
	_flash = maxf(0.0, _flash - dt * 4.0)
	_mile_fx = maxf(0.0, _mile_fx - dt * 1.8)
	_zoom = lerpf(_zoom, zoom_to, 1.0 - exp(-dt * 7.0))
	look.update(dt)
	_time_label.self_modulate = look.top_color()
	queue_redraw()


## 開始畫面上兩隻角色各自在自己那一邊慢慢晃，讓畫面是活的（藍綠永遠在左、橘紅在右）
func _idle_orbit() -> void:
	for i in 2:
		var a := _pulse * 0.9 + i * 2.1
		var to := Vector2((-110.0 if i == 0 else 110.0) + cos(a) * 24.0, sin(a * 1.3) * 16.0)
		pvel[i] = (to - ppos[i]).limit_length(1.0) * PLAYER_SPEED
		ppos[i] = to
		_trail[i].append(to)
		if _trail[i].size() > TRAIL_LEN:
			_trail[i].remove_at(0)


## run_seed 給數字就會每次生成一樣的局（跑存活表用），不給就隨機
func start_game(run_seed := -1) -> void:
	_license_button.visible = false
	_badge_button.visible = false
	_control_button.visible = false
	if run_seed < 0:
		_rng.randomize()
	else:
		_rng.seed = run_seed
	_reset_field()
	state = State.PLAYING
	_title_label.text = ""
	_sub_label.text = ""
	_time_label.visible = true
	_result.visible = false
	_result_ready = false
	Ads.hide_banner()
	_sfx("start")
	_play_music("game")


func _reset_field() -> void:
	time = 0.0
	hazards.clear()
	items.clear()
	_particles.clear()
	ppos = [Vector2(-90, 0), Vector2(90, 0)]
	pvel = [Vector2.ZERO, Vector2.ZERO]
	for s in sticks:
		s.drag = Vector2.ZERO
	_trail = [PackedVector2Array(), PackedVector2Array()]
	_spawn_t = 1.5
	_wall_t = WALL_FROM * _rng.randf_range(1.0, 1.6)   # 第一排牆的時間打散，不讓大家死在同一秒
	_item_t = ITEM_FROM
	_slow_t = 0.0
	_blast_t = 0.0
	_shield = [false, false]
	_grace = [0.0, 0.0]
	_dead_index = -1
	_run_items = 0
	_run_blocks = 0
	_run_grazes = 0
	_run_cleared = 0
	_run_both = false
	_floaters.clear()
	_milestone_i = 0
	_next_extra = 150
	_toast_t = 0.0
	_mile_fx = 0.0
	_set_stage(0, true)
	_update_top_line()


## 拖曳：把拇指移動的量搬到角色身上
func _drag_player(i: int, dt: float) -> void:
	var s: Stick = sticks[i]
	# 頂到牆的那一段不記帳，拇指一往回角色就跟著回
	s.drag = (ppos[i] + s.drag).limit_length(ARENA_R - PLAYER_R) - ppos[i]
	var step := s.drag.limit_length(DRAG_MAX_STEP)
	s.drag -= step
	ppos[i] += step
	# pvel 只給畫面用（身體朝向、彈跳）。手指訊號有時一格來兩次、有時沒來，抹平才不會亂彈
	var seen := (step / dt).limit_length(PLAYER_SPEED) if dt > 0.0 else Vector2.ZERO
	pvel[i] = pvel[i].lerp(seen, 1.0 - exp(-dt * 30.0))
	if pvel[i].length() < 8.0:
		pvel[i] = Vector2.ZERO


func _step(dt: float) -> void:
	time += dt
	_check_milestone()

	for i in 2:
		if control == MoveBy.DRAG and override_moves.is_empty() and _keyboard(i) == Vector2.ZERO:
			_drag_player(i, dt)
		else:
			pvel[i] = _move(i) * PLAYER_SPEED
			ppos[i] = (ppos[i] + pvel[i] * dt).limit_length(ARENA_R - PLAYER_R)
		_grace[i] = maxf(0.0, _grace[i] - dt)
		_trail[i].append(ppos[i])
		if _trail[i].size() > TRAIL_LEN:
			_trail[i].remove_at(0)

	# 兩隻不能疊在一起當一隻玩，碰到會互相頂開
	var between := ppos[1] - ppos[0]
	var overlap := PLAYER_R * 2.0 - between.length()
	if overlap > 0.0:
		var push := (between.normalized() if between.length() > 0.01 else Vector2.RIGHT) * overlap * 0.5
		ppos[0] -= push
		ppos[1] += push
		for i in 2:
			ppos[i] = ppos[i].limit_length(ARENA_R - PLAYER_R)

	# 慢動作只拖慢障礙物，角色和計時照常
	_slow_t = maxf(0.0, _slow_t - dt)
	var hdt := dt * (SLOW_FACTOR if _slow_t > 0.0 else 1.0)

	_speed = diff.value("speed_permille", time) / 1000.0
	_spawn_t -= hdt
	if _spawn_t <= 0.0:
		_spawn_one()
		# 間隔抖 ±40%，不讓人靠固定節奏閉著眼睛玩
		_spawn_t = diff.value("spawn_interval_ms", time) / 1000.0 * _rng.randf_range(0.6, 1.4)
	_wall_t -= hdt
	if _wall_t <= 0.0:
		_spawn_wall()
		_wall_t = diff.value("wall_interval_ms", time) / 1000.0 * _rng.randf_range(0.8, 1.2)
	_item_t -= dt
	if _item_t <= 0.0:
		_spawn_item()
		_item_t = _rng.randf_range(12.0, 15.0)

	_move_hazards(hdt)
	_update_items(dt)

	for h in hazards:
		if h.delay > 0.0 or h.dead:
			continue
		for i in 2:
			if h.owner != -1 and h.owner != i:
				continue
			var d := h.pos.distance_to(ppos[i])
			var reach := h.r + PLAYER_R * HIT_SCALE
			if d < reach:
				if _grace[i] > 0.0:
					h.grazed |= 1 << i   # 護盾剛破的保護時間裡穿過去，不算擦邊
					continue
				if _shield[i]:
					_break_shield(i)
					h.dead = true
					break
				_kill(i, ppos[i], "%s先被打到" % PLAYER_NAMES[i])
				return
			# 擦邊閃過：靠到只差一點、又離開了，才算一次
			if d < reach + GRAZE_MARGIN:
				h.near |= 1 << i
			elif h.near & (1 << i) and not h.grazed & (1 << i):
				h.grazed |= 1 << i
				_run_grazes += 1
				_gain(ppos[i], SCORE_GRAZE)


func _move_hazards(dt: float) -> void:
	var keep: Array[Hazard] = []
	for h in hazards:
		if h.dead:
			continue
		h.rot += h.spin * dt
		if h.delay > 0.0:
			h.delay -= dt
			if h.delay <= 0.0 and h.kind == Kind.DART:
				_sfx("dart_fire", -6.0)
		else:
			h.pos += h.vel * dt
		var gone := h.pos.length() > ARENA_R + 220.0 and h.pos.dot(h.vel) > 0.0
		if not gone:
			keep.append(h)
	hazards = keep


func _break_shield(i: int) -> void:
	_shield[i] = false
	_grace[i] = SHIELD_GRACE
	_run_blocks += 1
	_gain(ppos[i], SCORE_BLOCK)
	_shake = 10.0
	_hit_slow_t = SHIELD_SLOW_TIME
	_flash = 0.25
	Input.vibrate_handheld(80, 0.6)
	_sfx("shield_break")
	_burst(ppos[i], SHIELD_COLOR, 12, 260.0)


func _kill(i: int, at: Vector2, text: String) -> void:
	_dead_index = i
	_death_text = text
	state = State.DYING
	_dying_t = DYING_TIME
	_hit_pos = at
	_hit_slow_t = 0.0
	_shake = 26.0
	_flash = 0.7
	_armed = false
	Input.vibrate_handheld(DEATH_VIBRATE_MS, 1.0)
	_sfx("death")
	_music.stop()
	_music_name = ""
	_burst(at, PLAYER_COLORS[i], 26, 420.0)
	_finish_run()
	_save_best()


## 這一局的分數，四項：秒數、道具、護盾擋下、擦邊。秒數只算到 0.1 秒，跟畫面上看到的一樣
func run_parts() -> Array[int]:
	@warning_ignore("integer_division")
	var from_time: int = floori(time * 10.0 + 0.0001) * SCORE_PER_SECOND / 10
	return [from_time, _run_items * SCORE_ITEM, _run_blocks * SCORE_BLOCK, _run_grazes * SCORE_GRAZE]


## 一局結束：算分、加進累計、看拿到哪些成就，整理成 run 給結算頁
func _finish_run() -> void:
	var parts := run_parts()
	var score: int = parts[0] + parts[1] + parts[2] + parts[3]
	run = {
		"seconds": floori(time * 10.0 + 0.0001) / 10.0, "items": _run_items, "blocks": _run_blocks,
		"grazes": _run_grazes, "cleared": _run_cleared, "both": _run_both, "dead": _dead_index,
		"parts": parts, "score": score, "old_best": progress.best_score, "record": score > progress.best_score,
	}
	progress.add_run(run)
	run.got = Achievements.check(progress, run)


## 加分的那一下：在旁邊飄一個黃色小字（黃色＝好東西）
func _gain(at: Vector2, points: int) -> void:
	_floaters.append({"pos": at, "text": "+%d" % points, "life": FLOAT_TIME})


func _update_floaters(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for f in _floaters:
		f.life -= dt
		if f.life > 0.0:
			keep.append(f)
	_floaters = keep


func _burst(at: Vector2, color: Color, count: int, speed: float) -> void:
	for n in count:
		_particles.append({
			"pos": at,
			"vel": Vector2.from_angle(randf() * TAU) * randf_range(speed * 0.2, speed),
			"life": randf_range(0.4, 0.9),
			"color": color,
		})


# ---------- 成就提醒 ----------

func _check_milestone() -> void:
	if _milestone_i < MILESTONES.size():
		var m: Array = MILESTONES[_milestone_i]
		if time >= m[0]:
			_milestone_i += 1
			_toast("%d 秒　%s" % [m[0], m[1]], TOAST_COLOR)
			_next_stage()
	elif time >= _next_extra:
		_toast("%d 秒　還在撐" % _next_extra, TOAST_COLOR)
		_next_extra += 30
		_next_stage()


func _next_stage() -> void:
	_sfx("milestone")
	_mile_fx = 1.0
	_set_stage(_stage + 1)
	_update_top_line()


## 上一個成就與下一個成就的秒數，外圈黃弧照這段畫進度
func _milestone_span() -> Vector2:
	if _milestone_i < MILESTONES.size():
		var from: float = MILESTONES[_milestone_i - 1][0] if _milestone_i > 0 else 0.0
		return Vector2(from, MILESTONES[_milestone_i][0])
	return Vector2(_next_extra - 30, _next_extra)


func _update_top_line() -> void:
	var text := ""
	if progress.best_score > 0:
		text = "最佳 %d 分　　" % progress.best_score
	if _milestone_i < MILESTONES.size():
		var m: Array = MILESTONES[_milestone_i]
		text += "下一個　%d 秒 %s" % [m[0], m[1]]
	else:
		text += "下一個　%d 秒" % _next_extra
	_time_label.text = text


func _toast(text: String, color: Color) -> void:
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", color)
	_toast_t = TOAST_TIME
	Input.vibrate_handheld(30)


func _update_toast(dt: float) -> void:
	_time_label.modulate.a = 1.0
	if _toast_t <= 0.0:
		_toast_label.visible = false
		return
	if state == State.PLAYING:
		_toast_t -= dt
	var age := TOAST_TIME - _toast_t
	# 跳出來時放大一下，最後半秒淡掉
	var pop := 1.0 + 0.35 * maxf(0.0, 1.0 - age / 0.18)
	_toast_label.visible = state == State.PLAYING or state == State.DYING
	_time_label.modulate.a = 0.0   # 成就名稱跳出來的時候蓋掉上方那行小字
	_toast_label.pivot_offset = _toast_label.size * 0.5
	_toast_label.scale = Vector2(pop, pop)
	_toast_label.modulate.a = clampf(_toast_t / 0.5, 0.0, 1.0)


# ---------- 障礙物 ----------

func _edge_point(extra: float) -> Vector2:
	return Vector2.from_angle(_rng.randf() * TAU) * (ARENA_R + extra)


func _next_target() -> Vector2:
	# 輪流瞄兩隻角色，兩隻手都不能閒著
	_aim_turn = 1 - _aim_turn
	return ppos[_aim_turn]


func _spawn_one() -> void:
	var roll := _rng.randf()
	if time > DART_FROM and roll < 0.22:
		_spawn_dart()
	elif time > MINE_FROM and roll < 0.45:
		_spawn_mine()
	elif time > COLORED_FROM and _rng.randf() < COLORED_CHANCE:
		_aim_turn = 1 - _aim_turn
		_spawn_spike(_aim_turn)
	else:
		_spawn_spike()


## whose 給 0 或 1 就是認色尖刺：只傷同色那隻，另一隻可以直接穿過去
func _spawn_spike(whose := -1) -> void:
	var h := Hazard.new()
	h.kind = Kind.SPIKE
	h.r = 8.0
	h.owner = whose
	h.pos = _edge_point(90.0)
	var target: Vector2
	if whose != -1:
		target = ppos[whose] + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, 50.0)
	elif _rng.randf() < 0.5:
		target = _next_target() + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, 70.0)
	else:
		target = Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * ARENA_R * 0.75
	h.vel = (target - h.pos).normalized() * SPIKE_SPEED * _speed * _rng.randf_range(0.9, 1.1)
	hazards.append(h)


func _spawn_mine() -> void:
	var h := Hazard.new()
	h.kind = Kind.MINE
	h.r = 18.0
	h.pos = _edge_point(100.0)
	var target := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * ARENA_R * 0.7
	h.vel = (target - h.pos).normalized() * MINE_SPEED * _speed
	h.spin = _rng.randf_range(-2.0, 2.0)
	hazards.append(h)


func _spawn_dart() -> void:
	var h := Hazard.new()
	h.kind = Kind.DART
	h.r = 7.0
	h.pos = _edge_point(30.0)
	h.delay = diff.value("dart_warn_ms", time) / 1000.0
	h.vel = (_next_target() - h.pos).normalized() * DART_SPEED
	hazards.append(h)
	_sfx("dart_warn", -8.0)


func _spawn_wall() -> void:
	# 一整排尖刺掃過去，中間留一個缺口
	var a := _rng.randf() * TAU
	var dir := -Vector2.from_angle(a)
	var side := dir.orthogonal()
	var gap_slots := roundi(diff.value("wall_gap_slots", time))
	var gap := _rng.randi_range(1, 14 - gap_slots)
	var speed := WALL_SPEED * _speed
	_sfx("wall", -4.0)
	for slot in 15:
		if slot >= gap and slot < gap + gap_slots:
			continue
		var h := Hazard.new()
		h.kind = Kind.SPIKE
		h.r = 8.0
		h.pos = -dir * (ARENA_R + 90.0) + side * (slot - 7) * 40.0
		h.vel = dir * speed
		hazards.append(h)


# ---------- 道具 ----------

func _spawn_item(kind := -1) -> void:
	var it := Item.new()
	if kind == -1:
		var roll := _rng.randf()
		if roll < 0.5:
			kind = ItemKind.SHIELD
		elif roll < 0.75 or time < 30.0:
			kind = ItemKind.SLOW
		else:
			kind = ItemKind.CLEAR
	it.kind = kind
	if kind == ItemKind.SHIELD:
		_shield_turn = 1 - _shield_turn
		it.owner = _shield_turn
	# 故意放遠一點，要撿就得冒險跑過去
	var best_pos := Vector2.ZERO
	var best_score := -1.0
	for n in 12:
		var p := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * ARENA_R * 0.8
		var score: float
		if it.owner != -1:
			score = p.distance_to(ppos[it.owner])
		else:
			score = minf(p.distance_to(ppos[0]), p.distance_to(ppos[1]))
		if score > best_score:
			best_score = score
			best_pos = p
	it.pos = best_pos
	items.append(it)
	_sfx("item_appear", -4.0)


func _update_items(dt: float) -> void:
	var keep: Array[Item] = []
	for it in items:
		it.life -= dt
		if it.life <= 0.0:
			continue
		var taken := false
		for i in 2:
			if it.owner != -1 and it.owner != i:
				continue
			if it.pos.distance_to(ppos[i]) < ITEM_R + PLAYER_R:
				_pick(it, i)
				taken = true
				break
		if not taken:
			keep.append(it)
	items = keep


func _pick(it: Item, i: int) -> void:
	Input.vibrate_handheld(30)
	_run_items += 1
	_gain(it.pos, SCORE_ITEM)
	match it.kind:
		ItemKind.SHIELD:
			_shield[i] = true
			_run_both = _run_both or (_shield[0] and _shield[1])
			_sfx("shield_get")
			_burst(it.pos, PLAYER_COLORS[i], 8, 160.0)
		ItemKind.SLOW:
			_slow_t = SLOW_TIME
			_sfx("slow")
			_burst(it.pos, SLOW_COLOR, 8, 160.0)
		ItemKind.CLEAR:
			for h in hazards:
				_burst(h.pos, SPIKE_COLOR, 3, 140.0)
			_run_cleared = maxi(_run_cleared, hazards.size())
			hazards.clear()
			_blast_t = 0.5
			_sfx("clear")
			_blast_pos = it.pos
			_shake = 8.0


# ---------- 聲音 ----------

func _build_audio() -> void:
	_music = AudioStreamPlayer.new()
	add_child(_music)
	for n in SFX_VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_players.append(p)
	for sfx_name in SFX_NAMES:
		var path: String = SFX_DIR + sfx_name + ".wav"
		if ResourceLoader.exists(path):
			_sfx_streams[sfx_name] = load(path)


func _sfx(sfx_name: String, volume_db := 0.0) -> void:
	if not _sfx_streams.has(sfx_name):
		return
	var p := _sfx_players[_sfx_next]
	_sfx_next = (_sfx_next + 1) % SFX_VOICES
	p.stream = _sfx_streams[sfx_name]
	p.volume_db = volume_db - 6.0
	p.play()


func _play_music(track: String) -> void:
	if track == _music_name:
		return
	var path := MUSIC_DIR + track + ".ogg"
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStreamOggVorbis
	stream.loop = true
	_music_name = track
	_music.stream = stream
	_music.volume_db = MUSIC_TARGET - float(MUSIC_LOUDNESS.get(track, -18.0))
	_music.play()


# ---------- 畫面 ----------

func _update_particles(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for p in _particles:
		p.life -= dt
		if p.life > 0.0:
			p.pos += p.vel * dt
			p.vel *= 1.0 - minf(1.0, dt * 3.0)
			keep.append(p)
	_particles = keep


## 畫面怎麼畫都在 look.gd 與 look_split.gd，這支只管遊戲本身
func _draw() -> void:
	look.draw()


## 眼睛看最近一個會傷到自己的東西；附近沒有就看前進的方向
func _look_dir(i: int) -> Vector2:
	var best_d := 220.0
	var dir := pvel[i] / PLAYER_SPEED
	for h in hazards:
		if h.delay > 0.0 or (h.owner != -1 and h.owner != i):
			continue
		var d := ppos[i].distance_to(h.pos)
		if d < best_d:
			best_d = d
			dir = (h.pos - ppos[i]) / maxf(d, 0.01)
	return dir.limit_length(1.0)


# ---------- 文字 ----------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	# 字型內嵌：iPhone 的蘋方從 iOS 18 起換了格式，Godot 可能畫不出來。加新的字要重跑 tools/font/subset_font.py
	var font: Font = load(FONT_PATH)
	_font = font

	# 上方一行小字：最佳紀錄與下一個成就。秒數本身畫在場地中間
	_time_label = _make_label(font, 22)
	_time_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))   # 實際顏色每格跟著背景的光色走
	_time_label.add_theme_constant_override("outline_size", 0)
	_time_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_time_label.offset_top = 14
	layer.add_child(_time_label)

	_toast_label = _make_label(font, 30)
	_toast_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_toast_label.offset_top = 6
	_toast_label.visible = false
	layer.add_child(_toast_label)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(box)

	# 「左」用左手那隻的顏色、「右」用右手那隻的，四個字就講完玩法
	_title_label = RichTextLabel.new()
	_title_label.bbcode_enabled = true
	_title_label.fit_content = true
	_title_label.scroll_active = false
	_title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.add_theme_font_override("normal_font", font)
	_title_label.add_theme_font_size_override("normal_font_size", 92)
	_title_label.add_theme_color_override("default_color", CREAM)
	box.add_child(_title_label)
	var gap := Control.new()   # 中間留空，不擋住兩隻角色
	gap.custom_minimum_size = Vector2(0, 110)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(gap)
	_sub_label = _make_label(font, 28)
	box.add_child(_sub_label)
	_build_result(layer, font)
	_build_license(layer, font)
	_build_badges(layer, font)
	_build_control(layer, font)


func _build_license(layer: CanvasLayer, font: Font) -> void:
	_license = LicensePage.new()
	_license.build(font)
	add_child(_license)
	# 放在右邊搖桿正下方，閃開瀏海、圓角和中間那條橫線
	_license_button = _corner_button(layer, font, "授權", 0.86, Color(CREAM, 0.6))
	_license_button.pressed.connect(_license.open)


## 換移動方式的鈕，正中間最下面。選了會記住
func _build_control(layer: CanvasLayer, font: Font) -> void:
	if save_enabled:
		var cfg := ConfigFile.new()
		if cfg.load(CONTROL_PATH) == OK:
			control = clampi(int(cfg.get_value("control", "id", control)), 0, 1)
	_control_button = _corner_button(layer, font, CONTROL_NAMES[control], 0.5, ITEM_COLOR)
	_control_button.pressed.connect(func() -> void:
		control = 1 - control
		_control_button.text = CONTROL_NAMES[control]
		if save_enabled:
			var cfg := ConfigFile.new()
			cfg.set_value("control", "id", control)
			cfg.save(CONTROL_PATH))


## 成就頁，還有開始畫面左邊搖桿正下方的成就鈕（結算頁自己另外有一顆）
func _build_badges(layer: CanvasLayer, font: Font) -> void:
	_badges = AchievementPage.new()
	_badges.build(font)
	add_child(_badges)
	_badge_button = _corner_button(layer, font, "成就", 0.14, ITEM_COLOR)
	_badge_button.pressed.connect(_open_badges)
	_badges.visibility_changed.connect(func() -> void:
		# 成就頁蓋住整個畫面，橫幅廣告先收起來，關掉再放回去
		if _badges.visible:
			Ads.hide_banner()
		elif state == State.OVER and _result_ready:
			Ads.show_banner())


func _open_badges() -> void:
	if state == State.READY or (state == State.OVER and _result_ready):
		_badges.open(progress, run.get("got", []) if state == State.OVER else [])


## 開始畫面搖桿正下方的小字鈕
func _corner_button(layer: CanvasLayer, font: Font, text: String, x: float, color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 22)
	for style_name in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(color_name, color)
	_under_stick(b, x, 60.0)
	layer.add_child(b)
	return b


func _under_stick(b: Button, x: float, half_w: float) -> void:
	b.anchor_left = x
	b.anchor_right = x
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.offset_left = -half_w
	b.offset_right = half_w
	b.offset_top = -96.0
	b.offset_bottom = -20.0


# ---------- 結算頁 ----------

func _build_result(layer: CanvasLayer, font: Font) -> void:
	_result = Control.new()
	_result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result.visible = false
	layer.add_child(_result)

	_res_dim = ColorRect.new()
	_res_dim.color = Color(Color("0a0812"), 0.86)
	_res_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_res_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result.add_child(_res_dim)

	# 畫面怎麼排、動畫怎麼跑都在 result_page.gd，這裡只接按鈕、聲音和橫幅廣告
	_res_page = ResultPage.new()
	_res_page.build(font)
	_result.add_child(_res_page)
	_res_button = _res_page.retry
	_res_button.pressed.connect(func() -> void:
		if state == State.OVER and _result_ready:
			start_game())
	_res_page.badges.pressed.connect(_open_badges)
	_res_page.cue.connect(func(sound: String) -> void:
		_sfx(RESULT_SOUNDS[sound][0], RESULT_SOUNDS[sound][1])
		if sound != "tick":
			Input.vibrate_handheld(40))
	# 停好才能按再玩一次，免得死掉那一下手還按著就直接重開
	_res_page.arrived.connect(func() -> void:
		_result_ready = true
		_control_button.visible = true
		_res_button.disabled = false
		if not _badges.visible:
			Ads.show_banner())


func _fill_result() -> void:
	_result.visible = true
	_result_ready = false
	_res_button.disabled = true
	_res_page.touch = touch_ui
	_res_page.show_run(run, progress, _death_text)
	_res_dim.modulate.a = 0.0
	create_tween().tween_property(_res_dim, "modulate:a", 1.0, 0.2)


func _make_label(font: Font, font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", CREAM)
	l.add_theme_color_override("font_outline_color", BG_COLOR)
	l.add_theme_constant_override("outline_size", 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _show_ready() -> void:
	_license_button.visible = true
	_badge_button.visible = true
	_time_label.visible = false
	_title_label.text = "[center][color=#%s]左[/color][color=#%s]右[/color]為難[/center]" % [
		PLAYER_COLORS[0].lightened(0.15).to_html(false), PLAYER_COLORS[1].lightened(0.1).to_html(false)]
	var text := "兩根拇指各管一隻\n兩邊都按住就開始"
	if not touch_ui:
		text = "WASD 管藍綠，方向鍵管橘紅\n按空白鍵開始"
	if progress.best_score > 0:
		text += "\n最佳 %d 分" % progress.best_score
	_sub_label.text = text


func _show_over() -> void:
	_time_label.visible = false
	_title_label.text = ""
	_sub_label.text = ""
	_fill_result()


# ---------- 存檔 ----------

func _load_best() -> void:
	progress = Progress.new()
	progress.load_file(save_path)


func _save_best() -> void:
	if save_enabled:
		progress.save_file(save_path)
