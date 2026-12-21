extends Node2D
## 左右為難：左手管藍色、右手管橘色，兩隻都要躲開四面八方飛來的障礙物。

const ARENA_R := 310.0
const PLAYER_R := 13.0
const HIT_SCALE := 0.8          # 判定比看到的小一點，擦邊不算
const PLAYER_SPEED := 375.0        # 勻速：一推就是這個速度，放開就停，沒有加減速
const STICK_R := 70.0             # 畫出來的大小
const STICK_THROW := 24.0         # 中心點離拇指最遠這麼多，越小往回滑越快轉向
const DEAD_ZONE := 0.2            # 拇指離中心不到這個比例不算推（約 5 像素）
const STICK_GRAB := 2.2          # 手指落在搖桿半徑的幾倍內算按到
const SAVE_PATH := "user://save.cfg"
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
const RESULT_SLIDE_TIME := 0.45
const RESULT_DOWN := 50.0        # 結算頁往下移，上面留給橫幅廣告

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


class Item:
	var kind: int
	var owner := -1    # 護盾只有同色的那隻能撿
	var pos: Vector2
	var life := ITEM_LIFE


class Stick:
	var touch := -1
	var origin := Vector2.ZERO   # 拇指的中心點。畫面上的搖桿不動，這個會跟著滑出去的拇指走
	var vec := Vector2.ZERO


var state: int = State.READY
var time := 0.0
var best := 0.0
var ppos: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var pvel: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var hazards: Array[Hazard] = []
var items: Array[Item] = []
var sticks: Array[Stick] = [Stick.new(), Stick.new()]
var override_moves: Array = []   # 自動試玩用：塞兩個 Vector2 就不讀搖桿
var diff := Difficulty.new()
var backdrop := Backdrop.new()
var touch_ui := OS.has_feature("mobile")   # 手機才提示「按住這裡」；電腦用鍵盤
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
var _new_record := false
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
var _prev_best := 0.0
var _plays := 0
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
var _result: Control
var _res_dim: ColorRect
var _res_slide: CenterContainer
var _res_death: Label
var _res_time: Label
var _res_tag: PanelContainer
var _res_burst: Burst
var _res_best: Label
var _res_line: ResultTimeline
var _res_next: Label
var _res_button: Button


func _ready() -> void:
	RenderingServer.set_default_clear_color(BG_COLOR)
	_build_ui()
	_build_audio()
	diff.load_file(DIFFICULTY_PATH)
	_load_best()
	_reset_field()
	_show_ready()
	_play_music("soft")
	Ads.start()


# ---------- 輸入 ----------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _on_license(event.position):
				return
			_touches[event.index] = true
			# 搖桿位置固定，手指要按在搖桿附近才抓得到
			_grab_stick(event.index, event.position)
		else:
			_touches.erase(event.index)
			for s in sticks:
				if s.touch == event.index:
					s.touch = -1
					s.vec = Vector2.ZERO
	elif event is InputEventScreenDrag:
		var held := false
		for s in sticks:
			if s.touch == event.index:
				held = true
				_push_stick(s, event.position)
		# 按偏了再滑進來也要抓得到，不用抬手重按
		if not held and state == State.PLAYING:
			_grab_stick(event.index, event.position)


func _grab_stick(index: int, at: Vector2) -> void:
	for i in 2:
		var s: Stick = sticks[i]
		if s.touch == -1 and at.distance_to(_stick_home(i)) <= STICK_R * STICK_GRAB:
			s.touch = index
			s.origin = _stick_home(i)
			_push_stick(s, at)


## 拇指滑過頭時中心點跟上去，往回滑才會馬上轉向，不用先滑回搖桿中間
func _push_stick(s: Stick, at: Vector2) -> void:
	var d := at - s.origin
	if d.length() > STICK_THROW:
		d = d.limit_length(STICK_THROW)
		s.origin = at - d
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
	var v := sticks[i].vec
	if v.length() < DEAD_ZONE:
		return _keyboard(i)
	# 推多推少都是同一個速度，搖桿只管方向
	return v.normalized()


func _stick_home(i: int) -> Vector2:
	var size := get_viewport_rect().size
	return Vector2(size.x * (0.12 if i == 0 else 0.88), size.y * 0.68)


func _any_input() -> bool:
	return not _touches.is_empty() or Input.is_physical_key_pressed(KEY_SPACE)


## 按在授權鈕上、或授權頁開著的時候，這一下不算點畫面開始
func _on_license(at: Vector2) -> bool:
	return _license.visible or (_license_button.visible and _license_button.get_global_rect().has_point(at))


func _wants_start() -> bool:
	if _license.visible:
		return false
	if Input.is_physical_key_pressed(KEY_SPACE):
		return true
	# 開始畫面和結算頁都要兩根拇指放上搖桿才開始（結算頁也能按按鈕），手一放上去就是玩的姿勢
	return sticks[0].touch != -1 and sticks[1].touch != -1


# ---------- 流程 ----------

func _process(dt: float) -> void:
	_pulse += dt
	backdrop.update(dt)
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
				if _new_record:
					_sfx("record")
	_update_toast(dt)
	_update_particles(world_dt * 3.0 if state == State.DYING else dt)
	_blast_t = maxf(0.0, _blast_t - dt)
	_shake = maxf(0.0, _shake - dt * (26.0 if state == State.DYING else 40.0))
	_flash = maxf(0.0, _flash - dt * 4.0)
	_mile_fx = maxf(0.0, _mile_fx - dt * 1.8)
	_time_label.self_modulate = backdrop.beam.lerp(Color.WHITE, 0.45)
	_zoom = lerpf(_zoom, zoom_to, 1.0 - exp(-dt * 7.0))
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
	_trail = [PackedVector2Array(), PackedVector2Array()]
	_spawn_t = 1.5
	_wall_t = WALL_FROM * _rng.randf_range(1.0, 1.6)   # 第一排牆的時間打散，不讓大家死在同一秒
	_item_t = ITEM_FROM
	_slow_t = 0.0
	_blast_t = 0.0
	_shield = [false, false]
	_grace = [0.0, 0.0]
	_dead_index = -1
	_new_record = false
	_milestone_i = 0
	_next_extra = 150
	_toast_t = 0.0
	_stage = 0
	_mile_fx = 0.0
	backdrop.set_stage(0)
	_update_top_line()


func _step(dt: float) -> void:
	time += dt
	_check_milestone()

	for i in 2:
		pvel[i] = _move(i) * PLAYER_SPEED
		ppos[i] += pvel[i] * dt
		ppos[i] = ppos[i].limit_length(ARENA_R - PLAYER_R)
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
			if h.pos.distance_to(ppos[i]) < h.r + PLAYER_R * HIT_SCALE:
				if _grace[i] > 0.0:
					continue
				if _shield[i]:
					_break_shield(i)
					h.dead = true
					break
				_kill(i, ppos[i], "%s先被打到" % PLAYER_NAMES[i])
				return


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
	_prev_best = best
	_plays += 1
	Input.vibrate_handheld(DEATH_VIBRATE_MS, 1.0)
	_sfx("death")
	_music.stop()
	_music_name = ""
	_burst(at, PLAYER_COLORS[i], 26, 420.0)
	if time > best:
		best = time
		_new_record = true
	_save_best()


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
	backdrop.boost = 1.0
	_stage += 1
	backdrop.set_stage(_stage)
	_update_top_line()


## 上一個成就與下一個成就的秒數，外圈黃弧照這段畫進度
func _milestone_span() -> Vector2:
	if _milestone_i < MILESTONES.size():
		var from: float = MILESTONES[_milestone_i - 1][0] if _milestone_i > 0 else 0.0
		return Vector2(from, MILESTONES[_milestone_i][0])
	return Vector2(_next_extra - 30, _next_extra)


func _update_top_line() -> void:
	var text := ""
	if best > 0.0:
		text = "最佳 %.1f　　" % best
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
	match it.kind:
		ItemKind.SHIELD:
			_shield[i] = true
			_sfx("shield_get")
			_burst(it.pos, PLAYER_COLORS[i], 8, 160.0)
		ItemKind.SLOW:
			_slow_t = SLOW_TIME
			_sfx("slow")
			_burst(it.pos, SLOW_COLOR, 8, 160.0)
		ItemKind.CLEAR:
			for h in hazards:
				_burst(h.pos, SPIKE_COLOR, 3, 140.0)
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


# ---------- 畫面 ----------# ---------- 畫面 ----------

func _update_particles(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for p in _particles:
		p.life -= dt
		if p.life > 0.0:
			p.pos += p.vel * dt
			p.vel *= 1.0 - minf(1.0, dt * 3.0)
			keep.append(p)
	_particles = keep


func _draw() -> void:
	var size := get_viewport_rect().size
	backdrop.draw(self, size)
	var center := size * 0.5 + Vector2(0, 16)
	if _shake > 0.0:
		center += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	# 推近時讓被打到的那一點留在原地，不是往畫面中間拉
	center -= _hit_pos * (_zoom - 1.0)
	_world = Transform2D(0.0, Vector2(_zoom, _zoom), 0.0, center)
	draw_set_transform_matrix(_world)

	_draw_arena()

	for it in items:
		_draw_item(it)
	for h in hazards:
		_draw_hazard(h)
	for i in 2:
		if i != _dead_index:
			_draw_player(i)
	for p in _particles:
		var ps := 7.0 * clampf(p.life * 2.0, 0.0, 1.0)
		draw_rect(Rect2(p.pos - Vector2(ps, ps) * 0.5, Vector2(ps, ps)), p.color)
	if _blast_t > 0.0:
		var k := 1.0 - _blast_t / 0.5
		draw_arc(_blast_pos, maxf(1.0, k * ARENA_R * 2.0), 0.0, TAU, 96,
			Color(ITEM_COLOR, 1.0 - k), 6.0, true)

	if state == State.DYING:
		# 被打到的位置往外擴一圈，慢動作裡看得出是哪裡中的
		var k := clampf((DYING_TIME - _dying_t) / DYING_TIME, 0.0, 1.0)
		draw_arc(_hit_pos, PLAYER_R + 70.0 * sqrt(k), 0.0, TAU, 48,
			Color(CREAM, 1.0 - k), 3.0, true)

	draw_set_transform(Vector2.ZERO)
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(CREAM, minf(_flash, 0.6)))
	_draw_sticks(size)


## 場地是一塊被光打亮的圓，裡面不畫紋路，免得尖刺看不清楚
func _draw_arena() -> void:
	var light := backdrop.beam.lerp(SLOW_COLOR, 0.25) if _slow_t > 0.0 else backdrop.beam
	draw_circle(Vector2.ZERO, ARENA_R, Color(light, 0.13))
	# 中間再亮一點，往外淡掉
	for k in 6:
		draw_circle(Vector2(0, -18), ARENA_R * (0.62 - k * 0.08), Color(light, 0.016))
	# 奶油白只留給會痛的東西，場地邊線和大秒數用背景那套的光色
	draw_arc(Vector2.ZERO, ARENA_R, 0.0, TAU, 128, Color(light, 0.4), 2.0, true)
	if state != State.PLAYING and state != State.DYING:
		return
	_draw_big_time()
	# 外圈黃弧＝離下一個成就還多久，繞滿一圈就是拿到
	var span := _milestone_span()
	var k := clampf((time - span.x) / (span.y - span.x), 0.0, 1.0)
	if k > 0.002:
		var to := -PI * 0.5 + TAU * k
		draw_arc(Vector2.ZERO, ARENA_R, -PI * 0.5, to, 128, Color(ITEM_COLOR, 0.2), 13.0, true)
		draw_arc(Vector2.ZERO, ARENA_R, -PI * 0.5, to, 128, ITEM_COLOR, 5.0, true)
		draw_circle(Vector2.from_angle(to) * ARENA_R, 5.0, ITEM_COLOR.lightened(0.5))
	# 拿到成就的那一下：整圈閃黃、往外擴一圈
	if _mile_fx > 0.0:
		var f := 1.0 - _mile_fx
		draw_arc(Vector2.ZERO, ARENA_R, 0.0, TAU, 128, Color(ITEM_COLOR, _mile_fx * 0.9), 5.0 + 6.0 * _mile_fx, true)
		draw_arc(Vector2.ZERO, ARENA_R + 90.0 * sqrt(f), 0.0, TAU, 128, Color(ITEM_COLOR, _mile_fx * 0.6), 4.0, true)


## 場地中間的半透明大秒數。每個數字占一樣寬，跳動時才不會左右晃
func _draw_big_time() -> void:
	var text := "%.1f" % time
	# 拿到成就時彈大一下
	var px := int((240 if time < 100.0 else 190) * (1.0 + 0.16 * _mile_fx * _mile_fx))
	var digit_w := _font.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var dot_w := digit_w * 0.5
	var x := -(digit_w * (text.length() - 1) + dot_w) * 0.5
	var col := Color(backdrop.beam.lerp(Color.WHITE, 0.35).lerp(ITEM_COLOR, _mile_fx), 0.2 + 0.3 * _mile_fx)
	for ch in text:
		var cell := dot_w if ch == "." else digit_w
		var glyph_w := _font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(_font, Vector2(x + (cell - glyph_w) * 0.5, px * 0.36), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
		x += cell


func _draw_hazard(h: Hazard) -> void:
	var dir := h.vel.normalized()
	var n := dir.orthogonal()
	match h.kind:
		Kind.SPIKE:
			var col := SPIKE_COLOR if h.owner == -1 else PLAYER_COLORS[h.owner]
			# 後面拖殘影，飛越快拖越長，一眼看得出往哪飛
			_tail(h.pos - dir * h.r * 1.2, dir, n, h.r, h.r * 5.0 * clampf(h.vel.length() / SPIKE_SPEED, 0.6, 1.8), col)
			_spike(h.pos, dir, n, h.r, col)
		Kind.DART:
			if h.delay > 0.0:
				# 預告是一道光，越接近射出越亮
				var k := clampf(1.0 - h.delay / 0.8, 0.2, 1.0)
				var to := h.pos + dir * (ARENA_R * 2.0 + 60.0)
				draw_line(h.pos, to, Color(DART_COLOR, 0.07 * k), 14.0, true)
				draw_line(h.pos, to, Color(DART_COLOR, 0.2 + 0.35 * k), 2.0, true)
			else:
				_tail(h.pos - dir * h.r * 0.6, dir, n, h.r * 0.9, h.r * 14.0, DART_COLOR)
			_dart(h.pos, dir, n, h.r, DART_COLOR)
		Kind.MINE:
			draw_circle(h.pos, h.r * 2.2, Color(MINE_COLOR, 0.05))
			draw_circle(h.pos, h.r * 1.7, Color(MINE_COLOR, 0.07))
			var pts := PackedVector2Array()
			for k in 16:
				var rad := h.r * (1.35 if k % 2 == 0 else 0.85)
				pts.append(h.pos + Vector2.from_angle(h.rot + k * TAU / 16.0) * rad)
			draw_colored_polygon(pts, MINE_COLOR)
			draw_circle(h.pos, h.r * 0.45, backdrop.bottom)


## 一道往後淡出去的殘影，從 at 往後拖 length 這麼長
func _tail(at: Vector2, dir: Vector2, n: Vector2, half_w: float, length: float, col: Color) -> void:
	var off := Color(col, 0.0)
	draw_polygon(
		PackedVector2Array([at + n * half_w, at - n * half_w, at - dir * length]),
		PackedColorArray([Color(col, 0.32), Color(col, 0.32), off]))


func _spike(at: Vector2, dir: Vector2, n: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		at + dir * r * 2.2,
		at - dir * r * 1.2 + n * r,
		at - dir * r * 1.2 - n * r,
	]), col)


func _dart(at: Vector2, dir: Vector2, n: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		at + dir * r * 3.2,
		at - dir * r * 1.6 + n * r * 0.9,
		at - dir * r * 0.6,
		at - dir * r * 1.6 - n * r * 0.9,
	]), col)


func _draw_item(it: Item) -> void:
	var col := ITEM_COLOR if it.owner == -1 else PLAYER_COLORS[it.owner]
	if it.life < 1.5:   # 快消失時閃爍
		col.a = 0.35 + 0.65 * absf(sin(_pulse * 14.0))
	var p := it.pos
	# 出現時從小放大
	var grow := clampf((ITEM_LIFE - it.life) / 0.15, 0.0, 1.0)
	draw_set_transform_matrix(_world * Transform2D(0.0, Vector2(grow, grow), 0.0, p))
	p = Vector2.ZERO
	var breath := 0.5 + 0.5 * sin(_pulse * 3.0)
	draw_circle(p, ITEM_R * (1.9 + 0.3 * breath), Color(col, (0.05 + 0.05 * breath) * col.a))
	draw_circle(p, ITEM_R, Color(col, 0.2 * col.a))
	draw_arc(p, ITEM_R + 2.0 * sin(_pulse * 5.0), 0.0, TAU, 40, col, 3.0, true)
	match it.kind:
		ItemKind.SHIELD:
			draw_colored_polygon(PackedVector2Array([
				p + Vector2(0, -9), p + Vector2(8, -6), p + Vector2(8, 1),
				p + Vector2(0, 10), p + Vector2(-8, 1), p + Vector2(-8, -6),
			]), col)
		ItemKind.SLOW:
			draw_arc(p, 9.0, 0.0, TAU, 24, col, 2.5, true)
			draw_line(p, p + Vector2(0, -7), col, 2.5, true)
			draw_line(p, p + Vector2(5, 0), col, 2.5, true)
		ItemKind.CLEAR:
			for k in 8:
				var ray := Vector2.from_angle(k * TAU / 8.0)
				draw_line(p + ray * 4.0, p + ray * 11.0, col, 2.5, true)
	draw_set_transform_matrix(_world)


func _draw_player(i: int) -> void:
	var p := ppos[i]
	var col := PLAYER_COLORS[i]
	if _grace[i] > 0.0 and sin(_pulse * 40.0) > 0.0:
		col.a = 0.35
	# 尾巴：走過的位置越舊越小越淡
	var count := _trail[i].size()
	for k in count:
		var f := float(k + 1) / float(count + 1)
		draw_circle(_trail[i][k], PLAYER_R * (0.35 + 0.6 * f), Color(col, 0.22 * f * col.a))
	# 沒有外框，自己發光
	draw_circle(p, PLAYER_R * 3.0, Color(col, 0.05 * col.a))
	draw_circle(p, PLAYER_R * 2.2, Color(col, 0.09 * col.a))
	draw_circle(p, PLAYER_R * 1.6, Color(col, 0.14 * col.a))
	draw_circle(p, PLAYER_R, col)
	var look := _look_dir(i) * 3.5
	for sx in [-1.0, 1.0]:
		draw_circle(p + look + Vector2(sx * 4.5, -2.0), 2.6, BG_COLOR)
	if _shield[i]:
		draw_arc(p, PLAYER_R + 7.0, 0.0, TAU, 40, SHIELD_COLOR, 3.0, true)
	if _slow_t > 0.0:
		# 慢動作還剩多久，畫在角色身上
		draw_arc(p, PLAYER_R + 13.0, -PI * 0.5, -PI * 0.5 + TAU * _slow_t / SLOW_TIME,
			32, SLOW_COLOR, 3.0, true)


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


func _draw_sticks(size: Vector2) -> void:
	for i in 2:
		var s := sticks[i]
		var col := PLAYER_COLORS[i]
		var home := _stick_home(i)
		if s.touch != -1:
			# 底盤很淡，拇指那顆是實心的；有在推的時候外圈亮起來
			var pushing := s.vec.length() >= DEAD_ZONE
			draw_circle(home, STICK_R, Color(col, 0.1))
			draw_arc(home, STICK_R, 0.0, TAU, 48, Color(col, 0.75 if pushing else 0.35), 2.5, true)
			var knob := home + s.vec.limit_length(1.0) * (STICK_R - 26.0)
			draw_circle(knob, 34.0, Color(col, 0.18))
			draw_circle(knob, 26.0, Color(col, 0.9))
		else:
			# 手沒放上去時閃一閃，告訴你拇指放哪
			var a := 0.3 + 0.15 * sin(_pulse * 4.0)
			draw_circle(home, STICK_R, Color(col, 0.06))
			draw_arc(home, STICK_R, 0.0, TAU, 48, Color(col, a), 2.5, true)
			draw_circle(home, 26.0, Color(col, a * 0.6))
			if touch_ui and state == State.READY:
				var hint := "按住這裡"
				var w := _font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
				draw_string(_font, home + Vector2(-w * 0.5, STICK_R + 34.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(col, 0.55 + a))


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


func _build_license(layer: CanvasLayer, font: Font) -> void:
	_license = LicensePage.new()
	_license.build(font)
	add_child(_license)
	_license_button = Button.new()
	_license_button.text = "授權"
	_license_button.focus_mode = Control.FOCUS_NONE
	_license_button.add_theme_font_override("font", font)
	_license_button.add_theme_font_size_override("font_size", 22)
	for style_name in ["normal", "hover", "pressed"]:
		_license_button.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
		_license_button.add_theme_color_override(color_name, Color(CREAM, 0.6))
	# 放在右邊搖桿正下方，閃開瀏海、圓角和中間那條橫線
	_license_button.anchor_left = 0.88
	_license_button.anchor_right = 0.88
	_license_button.anchor_top = 1.0
	_license_button.anchor_bottom = 1.0
	_license_button.offset_left = -60.0
	_license_button.offset_right = 60.0
	_license_button.offset_top = -96.0
	_license_button.offset_bottom = -20.0
	_license_button.pressed.connect(_license.open)
	layer.add_child(_license_button)


# ---------- 結算頁 ----------

func _build_result(layer: CanvasLayer, font: Font) -> void:
	_result = Control.new()
	_result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result.visible = false
	layer.add_child(_result)

	_res_dim = ColorRect.new()
	_res_dim.color = Color(Color("0a0812"), 0.78)
	_res_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_res_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result.add_child(_res_dim)

	_res_slide = CenterContainer.new()
	_res_slide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_res_slide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result.add_child(_res_slide)

	var panel := PanelContainer.new()
	# 沒有卡片框，字直接放在壓暗的場景上
	panel.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, 40, 6))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_res_slide.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(col)

	_res_death = _plain_label(font, 26, CREAM)
	col.add_child(_res_death)

	var time_row := HBoxContainer.new()
	time_row.alignment = BoxContainer.ALIGNMENT_CENTER
	time_row.add_theme_constant_override("separation", 20)
	time_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(time_row)
	_res_time = _plain_label(font, 124, CREAM)
	_res_burst = Burst.new()
	_res_burst.show_behind_parent = true
	_res_time.add_child(_res_burst)
	_res_time.add_theme_constant_override("line_spacing", -20)
	time_row.add_child(_res_time)
	_res_tag = PanelContainer.new()
	_res_tag.add_theme_stylebox_override("panel", _box(ITEM_COLOR, 14, ITEM_COLOR, 0, 16, 4))
	_res_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_res_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_res_tag.add_child(_plain_label(font, 26, BG_COLOR, "新紀錄"))
	time_row.add_child(_res_tag)

	_res_best = _plain_label(font, 24, CREAM)
	col.add_child(_res_best)

	# 成就：一條時間線，七個點，這一局走到哪一目了然
	_res_line = ResultTimeline.new()
	_res_line.font = font
	_res_line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for m in MILESTONES:
		_res_line.marks.append(float(m[0]))
	col.add_child(_res_line)
	_res_next = _plain_label(font, 22, ITEM_COLOR)
	col.add_child(_res_next)

	_res_button = Button.new()
	_res_button.text = "再玩一次"
	_res_button.focus_mode = Control.FOCUS_NONE
	_res_button.custom_minimum_size = Vector2(340, 64)
	_res_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_res_button.add_theme_font_override("font", font)
	_res_button.add_theme_font_size_override("font_size", 30)
	for style_name in ["normal", "hover", "pressed", "disabled"]:
		var fill := PLAYER_COLORS[0].darkened(0.15) if style_name == "pressed" else PLAYER_COLORS[0]
		_res_button.add_theme_stylebox_override(style_name, _box(fill, 32, fill, 0, 24, 8))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		_res_button.add_theme_color_override(color_name, BG_COLOR)
	_res_button.pressed.connect(func() -> void:
		if state == State.OVER and _result_ready:
			start_game())
	col.add_child(_res_button)
	var touch := OS.has_feature("mobile")
	col.add_child(_plain_label(font, 20, Color(CREAM, 0.7),
		"或是兩根拇指放上去" if touch else "或是按空白鍵"))


func _box(fill: Color, radius: int, border: Color, border_w: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.anti_aliasing = true
	return sb


func _plain_label(font: Font, font_size: int, color: Color, text := "") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _fill_result() -> void:
	_res_death.text = _death_text
	_res_death.add_theme_color_override("font_color", PLAYER_COLORS[_dead_index])
	_res_tag.visible = _new_record
	if not _new_record:
		_res_best.text = "最佳 %.1f 秒　第 %d 局" % [best, _plays]
	elif _prev_best > 0.0:
		_res_best.text = "比之前的 %.1f 秒多撐了 %.1f 秒　第 %d 局" % [_prev_best, time - _prev_best, _plays]
	else:
		_res_best.text = "第一個紀錄　第 %d 局" % _plays

	# 成就看最佳秒數：撐過就算拿到
	var next_text := "七個成就都拿到了"
	for n in MILESTONES.size():
		var need := float(MILESTONES[n][0])
		if need > best:
			next_text = "下一個：撐過 %d 秒拿「%s」，這一局差 %.1f 秒" % [MILESTONES[n][0], MILESTONES[n][1], need - time]
			break
	_res_next.text = next_text
	_res_line.best = best
	_res_line.prev_best = _prev_best
	_res_line.shown = 0.0

	# 整塊從下面滑上來，停好才能按再玩一次，免得死掉那一下手還按著就直接重開
	_result.visible = true
	_result_ready = false
	_res_button.disabled = true
	_res_dim.modulate.a = 0.0
	_res_slide.position.y = get_viewport_rect().size.y
	var tw := create_tween()
	tw.tween_property(_res_dim, "modulate:a", 1.0, 0.2)
	tw.parallel().tween_property(_res_slide, "position:y", RESULT_DOWN, RESULT_SLIDE_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(v: float) -> void: _res_time.text = "%.1f 秒" % v,
		0.0, time, RESULT_SLIDE_TIME + 0.25)
	tw.parallel().tween_property(_res_line, "shown", time, RESULT_SLIDE_TIME + 0.25)
	tw.tween_callback(func() -> void:
		_result_ready = true
		Ads.show_banner()
		_res_button.disabled = false)
	if _new_record:
		# 破紀錄：秒數彈一下、周圍噴一圈黃色碎片、標籤彈出來
		_res_tag.scale = Vector2.ZERO
		_res_burst.t = 1.0
		tw.tween_callback(func() -> void:
			_res_tag.pivot_offset = _res_tag.size * 0.5
			_res_time.pivot_offset = _res_time.size * 0.5
			_res_burst.position = _res_time.size * 0.5
			Input.vibrate_handheld(40))
		tw.tween_property(_res_time, "scale", Vector2(1.12, 1.12), 0.08)
		tw.parallel().tween_property(_res_burst, "t", 1.0, 0.7).from(0.01)
		tw.parallel().tween_property(_res_tag, "scale", Vector2.ONE, 0.3) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_res_time, "scale", Vector2.ONE, 0.22).set_delay(0.08)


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
	_time_label.visible = false
	_title_label.text = "[center][color=#%s]左[/color][color=#%s]右[/color]為難[/center]" % [
		PLAYER_COLORS[0].lightened(0.15).to_html(false), PLAYER_COLORS[1].lightened(0.1).to_html(false)]
	var text := "兩根拇指各管一隻\n兩邊都按住就開始"
	if not touch_ui:
		text = "WASD 管藍綠，方向鍵管橘紅\n按空白鍵開始"
	if best > 0.0:
		text += "\n最佳 %.1f 秒" % best
	_sub_label.text = text


func _show_over() -> void:
	_time_label.visible = false
	_title_label.text = ""
	_sub_label.text = ""
	_fill_result()


# ---------- 存檔 ----------

func _load_best() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best = float(cfg.get_value("score", "best", 0.0))
		_plays = int(cfg.get_value("score", "plays", 0))


func _save_best() -> void:
	if not save_enabled:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("score", "best", best)
	cfg.set_value("score", "plays", _plays)
	cfg.save(SAVE_PATH)
