extends Node3D
## «كب الزوغة» — المرحلة 2: نظام اللعب الكامل.
## يدير حالة اللعبة، والسرعة، والكاميرا، وتجميع مقاطع الشارع (pooling)،
## والواجهة — إضافة: عقبات بأنماط مضمونة الحل، جنيهات، تصادم حقيقي،
## تعثّر وغفران مع الكارو الشاردة، وإحساس سرعة.
##
## الأرقام من وثيقة التصميم (الجزء الثاني يغلب):
##  - السرعة: v(t) = 26 - 17 * exp(-t/35) م/ث — ثابت زمني 35ث (أسرع من
##    القديم 80ث)، تبدأ 9 ولا تتجاوز 26.
##  - المضاعف: ×1 + floor(المسافة/500)، بحد أقصى ×5. النقاط =
##    المسافة × المضاعف + قيمة الجنيهات المجموعة.
##  - الكاميرا: ارتفاع 3.4 م وبعد 6.2 م، تنظر لنقطة أمام اللاعب بـ 9 م
##    وارتفاع 1.2 م. FOV ‏60 يتسع إلى 68 مع السرعة + قفزة لحظية عند القفز.
##  - ضباب بعيد يبدأ 60 م ويكتمل 110 م.
##  - مقاطع 30 م، 4 مقاطع أمام اللاعب ومقطع خلفه (6 مقاطع في التجميع).
##  - فجوة رد فعل 1.2ث كحد أدنى بين نمطين (المسافة = السرعة × 1.2)،
##    وفجوة صفوف داخل النمط = السرعة × 0.85 (≥ 8 م) — أطول من القفز
##    (0.62ث) والانزلاق (0.7ث) فلا يتداخل إجراءان أبداً.
##  - صناديق اصطدام مصغّرة 8% (عرضاً وعمقاً؛ وارتفاعاً للمنخفضة والعالية.
##    العريضة تُحفظ بارتفاعها الكامل حتى لا تُقفز فوقها أبداً — فهي
##    «تُتفادى بتغيير المسار فقط» حسب الوثيقة).
##  - التعثر: تباطؤ إلى 55% لـ 0.6ث ثم عودة تدريجية 1.5ث، اهتزاز 0.25ث،
##    وميض أحمر، حصانة 1.2ث (في player.gd). الاصطدام الثاني خلال 5 ثوانٍ
##    ينهي الجولة؛ وبعد 5 ثوانٍ بلا اصطدام تبتعد الكارو.

const PlayerScript := preload("res://scripts/player.gd")
const SegmentScript := preload("res://scripts/street_segment.gd")

const LANES: Array[float] = [-2.2, 0.0, 2.2]
const SEGMENT_COUNT := 4
const SEGMENT_LENGTH := 30.0
const MENU_CRUISE_SPEED := 3.0

const SPEED_START := 9.0
const SPEED_CAP := 26.0
const SPEED_TAU := 35.0
const MULT_STEP := 500.0
const MULT_CAP := 5
const SPAWN_Z := -105.0
const DESPAWN_Z := 20.0
const REACTION_GAP := 1.2
const CHASER_WINDOW := 5.0
const SAVE_PATH := "user://kab_save.json"

enum State { MENU, PLAYING, PAUSED, COUNTDOWN, ENDED }

## فتحة عقبة في التجميع (تُبنى مرة واحدة، لا إنشاء/حذف أثناء الجري).
class ObsSlot:
	var node: Node3D
	var subtype: String
	var kind: int
	var active := false
	var x := 0.0
	var half_w := 0.0
	var half_d := 0.0
	var low_top := 0.0
	var high_bottom := 0.0
	var wide_h := 0.0
	var vz_extra := 0.0
	var hit := false
	var passed := false
	var warn: MeshInstance3D
	var warn_phase := 0.0


class CoinSlot:
	var node: Node3D
	var active := false
	var value := 1
	var y := 0.9
	var phase := 0.0


var state: int = State.MENU
var run_time := 0.0
var distance := 0.0
var score := 0
var coin_score := 0
var coin_count := 0
var combo := 0
var multiplier := 1
var speed := 9.0
var speed_eff := 9.0
var best_score := 0
var best_distance := 0
var total_coins := 0

var player: Node3D
var camera: Camera3D
var segments: Array[Node3D] = []
var chaser: Chaser
var _factory: ObstacleFactory
var _cam_x := 0.0
var _rng := RandomNumberGenerator.new()
var _last_variant := -1
var _recycles := 0

# التعثر / المطاردة
var _slow_t := 0.0
var _chaser_active := false
var _chaser_timer := 0.0
var _prev_lane := 1
var _change_tracked := false
var _change_dir := 0
var _combo_timer := 0.0

# الكاميرا والإحساس
var _shake_t := 0.0
var _shake_dur := 0.25
var _shake_amp := 0.0
var _fov_kick := 0.0
var _was_grounded := true
var _was_jumping := false
var _was_sliding := false
var _vig_t := 0.0
var _mult_pulse := 0.0
var _streaks_root: Node3D
var _streaks: Array[MeshInstance3D] = []

# التجميع
var _obs_root: Node3D
var _coin_root: Node3D
var _obs_slots: Array[ObsSlot] = []
var _coin_slots: Array[CoinSlot] = []

# المولّد
var _dist_to_next_spawn := 25.0
var _hard_streak := 0
var _spawned_patterns := 0
var _spawned_obstacles := 0
var _spawned_coins := 0

# الصوت (مولّد محلياً، بلا أصول خارجية)
var _audio_coin: AudioStreamPlayer
var _audio_action: AudioStreamPlayer
var _audio_crash: AudioStreamPlayer
var _audio_ui: AudioStreamPlayer

# الواجهة
var _font: Font
var _menu_panel: Control
var _hud: Control
var _pause_panel: Control
var _end_panel: Control
var _score_label: Label
var _dist_label: Label
var _speed_label: Label
var _coins_label: Label
var _mult_label: Label
var _hint_label: Label
var _countdown_label: Label
var _end_stats_label: Label
var _record_label: Label
var _best_label: Label
var _vignette: TextureRect
var _float_labels: Array[Label] = []
var _float_t: Array[float] = []
var _last_hud_score := -1
var _last_hud_dist := -1
var _last_hud_speed := -1
var _last_hud_coins := -1
var _last_hud_mult := -1
var _countdown_t := 0.0

# اختبار آلي headless: -- --autotest
var _autotest := false
var _at_time := 0.0
var _at_fired := {}
var _at_checks := {}
# اختبار تحمّل: -- --soak (لاعب آلي بسيط يلعب 60 ثانية بالمولّد الحقيقي)
var _soak := false
var _soak_time := 0.0
var _soak_stumbles := 0
var _soak_ends := 0
var _soak_restarts := 0
var _soak_last_log := 0.0
# لقطات تحقق بصري: -- --shots
var _shots := false
var _shot_time := 0.0
var _shot_stage := 0
var _shot_obs: ObsSlot
var _shot_coin: CoinSlot
var _shot_wait := 0.0


func _ready() -> void:
	_rng.seed = 1234 if "--autotest" in OS.get_cmdline_user_args() or "--shots" in OS.get_cmdline_user_args() else int(Time.get_unix_time_from_system()) ^ 0x5EED
	_font = load("res://assets/fonts/Cairo.ttf")
	_load_data()
	_build_environment()
	_build_camera()
	player = PlayerScript.new()
	player.name = "Player"
	add_child(player)
	_build_segments()
	_factory = ObstacleFactory.new()
	_build_pools()
	_build_streaks()
	_build_sfx()
	chaser = Chaser.new()
	chaser.name = "Chaser"
	add_child(chaser)
	_build_ui()
	_to_menu()
	if "--autotest" in OS.get_cmdline_user_args():
		_autotest = true
		start_game()
	if "--soak" in OS.get_cmdline_user_args():
		_soak = true
		start_game()
	if "--shots" in OS.get_cmdline_user_args():
		_shots = true
		DirAccess.make_dir_recursive_absolute("/tmp/kab-shots")
		start_game()


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color.html("#7EC8E3")
	sky_mat.sky_horizon_color = Color.html("#CFE8F2")
	sky_mat.ground_bottom_color = Color.html("#D9B77E")
	sky_mat.ground_horizon_color = Color.html("#CFE8F2") # مثل لون الضباب حتى لا يظهر جدار رملي في الأفق
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.fog_enabled = true
	env.fog_light_color = Color.html("#CFE8F2")
	env.fog_light_energy = 0.5
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 60.0
	env.fog_depth_end = 110.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	# ظلال متعامدة (مسار واحد) بدل PSSM بأربع شرائح: كل مجسّم كان يُرسم
	# حتى 5 مرات، فتجاوز عدد الرسوم حدّ محرك التوافق على الويب وأسقط
	# الرسم ثلاثي الأبعاد كاملاً. المدى 90 م يكفي (الضباب حتى 110 م).
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 60.0
	camera.near = 0.1
	camera.far = 250.0
	camera.current = true
	camera.position = Vector3(0, 3.4, 6.2)
	add_child(camera)


func _build_segments() -> void:
	var centers := [15.0, -15.0, -45.0, -75.0]
	var initial_variants := [0, 1, 2, 3]
	for i in range(SEGMENT_COUNT):
		var seg = SegmentScript.new()
		seg.name = "Segment%d" % i
		add_child(seg)
		seg.setup(i)
		seg.position = Vector3(0, 0, centers[i])
		seg.show_variant(initial_variants[i])
		segments.append(seg)


# ---------- التجميع: عقبات وجنيهات تُبنى مرة واحدة ----------

func _build_pools() -> void:
	_obs_root = Node3D.new()
	_obs_root.name = "Obstacles"
	add_child(_obs_root)
	_coin_root = Node3D.new()
	_coin_root.name = "Coins"
	add_child(_coin_root)
	# أعداد الفتحات: تكفي ~3 أنماط على الشاشة (أفق الظهور 105 م).
	var pool_spec := {
		"barrier": 3, "bricks": 2, "crates": 2, "barrel": 2, "tires": 2,
		"laundry": 2, "sign": 2, "branch": 1,
		"rickshaw": 2, "van": 2, "taxi": 1, "truck": 1, "cart": 1, "kiosk": 1,
	}
	for subtype in pool_spec.keys():
		for i in range(int(pool_spec[subtype])):
			var node := _factory.build_obstacle(subtype)
			node.visible = false
			_obs_root.add_child(node)
			var slot := ObsSlot.new()
			slot.node = node
			slot.subtype = subtype
			slot.kind = _factory.kind_of(subtype)
			var dims: Vector3 = _factory.dims_of(subtype)
			slot.half_w = dims.x * 0.92 * 0.5
			slot.half_d = dims.z * 0.92 * 0.5
			slot.low_top = dims.y * 0.92
			slot.high_bottom = ObstacleFactory.HIGH_BOTTOM + 0.04 * dims.y
			slot.wide_h = dims.y
			slot.warn = node.get_node("Warn") as MeshInstance3D
			slot.warn_phase = _rng.randf() * TAU
			_obs_slots.append(slot)
	# الجنيهات: 32 بقيمة 1، 10 بقيمة 5، 6 بقيمة 10.
	var coin_spec := {1: 32, 5: 10, 10: 6}
	for value in coin_spec.keys():
		for i in range(int(coin_spec[value])):
			var node := _factory.build_coin(value)
			node.visible = false
			_coin_root.add_child(node)
			var slot := CoinSlot.new()
			slot.node = node
			slot.value = value
			slot.phase = _rng.randf() * TAU
			_coin_slots.append(slot)


func _build_streaks() -> void:
	# خطوط سرعة خفيفة على الأطراف (تظهر فوق 16 م/ث).
	_streaks_root = Node3D.new()
	_streaks_root.name = "SpeedStreaks"
	_streaks_root.visible = false
	add_child(_streaks_root)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 1, 1, 0.16)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in range(20):
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.03, 0.03, 1.4)
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = Vector3(_rng.randf_range(-9.0, 9.0), _rng.randf_range(0.3, 4.5), _rng.randf_range(-50.0, -5.0))
		_streaks_root.add_child(mi)
		_streaks.append(mi)


func _build_sfx() -> void:
	_audio_coin = AudioStreamPlayer.new()
	_audio_coin.name = "SfxCoin"
	add_child(_audio_coin)
	_audio_action = AudioStreamPlayer.new()
	_audio_action.name = "SfxAction"
	add_child(_audio_action)
	_audio_crash = AudioStreamPlayer.new()
	_audio_crash.name = "SfxCrash"
	add_child(_audio_crash)
	_audio_ui = AudioStreamPlayer.new()
	_audio_ui.name = "SfxUI"
	add_child(_audio_ui)


func _play_sfx(p: AudioStreamPlayer, stream: AudioStreamWAV) -> void:
	if stream == null:
		return
	p.stream = stream
	p.play()


# ---------- الحفظ المحلي ----------

func _load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		best_score = int(d.get("best_score", 0))
		best_distance = int(d.get("best_distance", 0))
		total_coins = int(d.get("total_coins", 0))


func _save_data() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"best_score": best_score,
		"best_distance": best_distance,
		"total_coins": total_coins,
	}))


# ---------- مولّد الأنماط ----------

func _next_variant() -> int:
	var v := _rng.randi_range(0, 7)
	if v == _last_variant:
		v = (v + 3) % 8
	_last_variant = v
	return v


func _xform_lane(lane: int, mode: int) -> int:
	match mode:
		1:
			return 2 - lane
		2:
			return (lane + 1) % 3
		3:
			return (lane + 2) % 3
	return lane


func _pick_subtype(kind: int) -> String:
	match kind:
		ObstacleFactory.KIND_LOW:
			# الحاجز الخرساني الأكثر شيوعاً (وزن عالٍ في الوثيقة).
			var r := _rng.randf()
			if r < 0.34:
				return "barrier"
			if r < 0.52:
				return "bricks"
			if r < 0.68:
				return "crates"
			if r < 0.84:
				return "barrel"
			return "tires"
		ObstacleFactory.KIND_HIGH:
			var r2 := _rng.randf()
			if r2 < 0.4:
				return "laundry"
			if r2 < 0.7:
				return "sign"
			return "branch"
		_:
			var r3 := _rng.randf()
			if r3 < 0.30:
				return "rickshaw"
			if r3 < 0.48:
				return "van"
			if r3 < 0.62:
				return "taxi"
			if r3 < 0.74:
				return "truck"
			if r3 < 0.87:
				return "cart"
			return "kiosk"
	return "barrier"


func _free_obs_slot(subtype: String) -> ObsSlot:
	for s in _obs_slots:
		if not s.active and s.subtype == subtype:
			return s
	return null


func _free_coin_slot(value: int) -> CoinSlot:
	for s in _coin_slots:
		if not s.active and s.value == value:
			return s
	return null


func _spawn_obstacle_at(subtype: String, lane: int, z: float, moving := false) -> ObsSlot:
	var slot := _free_obs_slot(subtype)
	if slot == null:
		push_warning("kab: no free obstacle slot for %s" % subtype)
		return null
	slot.active = true
	slot.hit = false
	slot.passed = false
	slot.x = LANES[lane]
	slot.vz_extra = 6.0 if moving else 0.0
	slot.node.position = Vector3(slot.x, 0, z)
	slot.node.visible = true
	slot.warn.visible = true
	_spawned_obstacles += 1
	return slot


func _spawn_coin_at(value: int, lane: int, y: float, z: float) -> CoinSlot:
	var slot := _free_coin_slot(value)
	if slot == null:
		push_warning("kab: no free coin slot for value %d" % value)
		return null
	slot.active = true
	slot.y = y
	slot.node.position = Vector3(LANES[lane], y, z)
	slot.node.visible = true
	_spawned_coins += 1
	return slot


func _spawn_pattern() -> void:
	# اختيار نمط حسب المسافة، مع قاعدة «لا ثلاثة أنماط متتالية بصعوبة 4+».
	var eligible: Array = []
	for p in Patterns.PATTERNS:
		if float(p["min"]) <= distance:
			if _hard_streak >= 2 and int(p["diff"]) >= 4:
				continue
			eligible.append(p)
	if eligible.is_empty():
		return
	# 18% فرصة استراحة: نمط جنيهات فقط (تنفّس إيقاعي).
	if _rng.randf() < 0.18:
		var breathers: Array = []
		for p in eligible:
			if String(p["id"]) == "coin_line" or String(p["id"]) == "zigzag_coins":
				breathers.append(p)
		if not breathers.is_empty():
			eligible = breathers
	var pattern: Dictionary = eligible[_rng.randi_range(0, eligible.size() - 1)]
	var mode := _rng.randi_range(0, 3)
	var spacing := clampf(speed * 0.85, 8.0, 22.0)
	var rows: Array = pattern["rows"]
	for r in range(rows.size()):
		var row: Array = rows[r]
		var z := SPAWN_Z - float(r) * spacing
		for lane in range(3):
			var cell := String(row[lane])
			var xlane := _xform_lane(lane, mode)
			match cell:
				"L":
					_spawn_obstacle_at(_pick_subtype(ObstacleFactory.KIND_LOW), xlane, z)
				"H":
					_spawn_obstacle_at(_pick_subtype(ObstacleFactory.KIND_HIGH), xlane, z)
				"W":
					_spawn_obstacle_at(_pick_subtype(ObstacleFactory.KIND_WIDE), xlane, z)
				"M":
					_spawn_obstacle_at("rickshaw", xlane, z, true)
	for c in pattern["coins"]:
		var row_i: int = int(c.get("row", 0))
		var z: float = SPAWN_Z - float(row_i) * spacing + float(c["dz"])
		_spawn_coin_at(int(c["v"]), _xform_lane(int(c["lane"]), mode), float(c["y"]), z)
	if int(pattern["diff"]) >= 4:
		_hard_streak += 1
	else:
		_hard_streak = 0
	_spawned_patterns += 1
	var pattern_len := float(rows.size() - 1) * spacing
	_dist_to_next_spawn = pattern_len + speed * REACTION_GAP + _rng.randf_range(0.0, 8.0)


# ---------- التصادم (رياضيات خالصة قابلة للاختبار) ----------

## هل يصطدم اللاعب (أسفله p_bottom وأعلاه p_top، عند px) بعقبة؟
## low_top: قمة المنخفضة المصغّرة. high_bottom: الحافة السفلية للعالية
## المصغّرة (ما فوقها يصطدم). wide_h: ارتفاع العريضة الكامل (بلا تصغير
## ارتفاع — لا تُقفز فوقها أبداً).
static func _would_collide(kind: int, half_w: float, half_d: float,
		obs_x: float, obs_z: float, px: float, p_bottom: float, p_top: float,
		low_top: float, high_bottom: float, wide_h: float) -> bool:
	if absf(obs_z) >= half_d + 0.35:
		return false
	if absf(px - obs_x) >= half_w + 0.28:
		return false
	match kind:
		ObstacleFactory.KIND_LOW:
			return p_bottom < low_top
		ObstacleFactory.KIND_HIGH:
			return p_top > high_bottom
		_:
			return p_bottom < wide_h
	return false


func _check_collisions() -> void:
	var p_bottom: float = player.jump_y
	var p_top: float = player.jump_y + (0.8 if player.sliding else 1.7)
	var px := player.position.x
	for s in _obs_slots:
		if not s.active:
			continue
		var oz: float = s.node.position.z
		if _would_collide(s.kind, s.half_w, s.half_d, s.x, oz, px,
				p_bottom, p_top, s.low_top, s.high_bottom, s.wide_h):
			_on_hit(s)
			return
		# مرور قريب من عريضة دون اصطدام: اهتزاز خفيف + قفزة FOV.
		if not s.passed and oz > 0.6:
			s.passed = true
			if s.kind == ObstacleFactory.KIND_WIDE and not s.hit:
				var gap := absf(px - s.x) - (s.half_w + 0.28)
				if gap >= 0.0 and gap < 0.9:
					_shake(0.10, 0.04)
					_fov_kick = maxf(_fov_kick, 1.5)


func _on_hit(slot: ObsSlot) -> void:
	if player.invulnerable or slot.hit:
		return
	slot.hit = true
	if _chaser_active:
		# الاصطدام الثاني خلال نافذة 5 ثوانٍ: الكارو تمسك باللاعب.
		chaser.catch()
		_play_sfx(_audio_crash, SfxBank.crash())
		end_run()
		return
	# الاصطدام الأول: تعثّر فقط.
	player.stumble()
	_slow_t = 2.1
	_shake(0.25, 0.14)
	_vig_t = 1.0
	_play_sfx(_audio_action, SfxBank.stumble())
	if _soak:
		_soak_stumbles += 1
	_chaser_active = true
	_chaser_timer = CHASER_WINDOW
	chaser.trigger()
	# اصطدام جانبي بعقبة عريضة أثناء تغيير المسار: ارتداد للمسار السابق.
	if slot.kind == ObstacleFactory.KIND_WIDE and player.lane_changing:
		_revert_lane()


func _revert_lane() -> void:
	player.lane_index = _prev_lane
	player.lane_from_x = player.position.x
	player.lane_to_x = LANES[_prev_lane]
	player.lane_timer = 0.0
	player.lane_changing = true
	player.lane_dir = -_change_dir


# ---------- جمع الجنيهات ----------

func _check_coins() -> void:
	var center_y: float = player.jump_y + 0.85
	var px := player.position.x
	for s in _coin_slots:
		if not s.active:
			continue
		var pos: Vector3 = s.node.position
		if absf(pos.z) < 0.9 and absf(pos.x - px) < 0.7 and absf(pos.y - center_y) < 1.0:
			_collect_coin(s)


func _collect_coin(s: CoinSlot) -> void:
	s.active = false
	s.node.visible = false
	coin_count += 1
	coin_score += s.value
	if _combo_timer > 0.0:
		combo += 1
	else:
		combo = 0
	_combo_timer = 1.5
	_play_sfx(_audio_coin, SfxBank.coin(combo))
	_spawn_float_text("+%d" % s.value, s.node.position)


func _spawn_float_text(text: String, world_pos: Vector3) -> void:
	for i in range(_float_labels.size()):
		if _float_t[i] <= 0.0:
			var l := _float_labels[i]
			var sp := camera.unproject_position(world_pos + Vector3(0, 1.2, 0))
			l.text = text
			l.position = sp + Vector2(_rng.randf_range(-30.0, 30.0), 0)
			l.modulate.a = 1.0
			l.visible = true
			_float_t[i] = 0.9
			return


# ---------- حركة العالم ----------

func _move_world(delta: float, spd: float) -> void:
	for seg in segments:
		seg.position.z += spd * delta
		if seg.position.z > 45.0:
			seg.position.z -= SEGMENT_COUNT * SEGMENT_LENGTH
			seg.show_variant(_next_variant())
			_recycles += 1
	for s in _obs_slots:
		if not s.active:
			continue
		s.node.position.z += (spd + s.vz_extra) * delta
		if s.node.position.z > DESPAWN_Z:
			s.active = false
			s.node.visible = false
			continue
		# إشارة التحذير: تومض فقط والعقبة بين 60 و 20 م.
		var oz: float = s.node.position.z
		if oz < -20.0 and oz > -60.0:
			s.warn.visible = true
			var pulse := 0.75 + 0.25 * sin(run_time * 8.0 + s.warn_phase)
			s.warn.scale = Vector3.ONE * pulse
		else:
			s.warn.visible = false
	for s in _coin_slots:
		if not s.active:
			continue
		s.node.position.z += spd * delta
		s.node.rotation.y += delta * 4.0
		s.node.position.y = s.y + sin(run_time * 3.0 + s.phase) * 0.05
		if s.node.position.z > DESPAWN_Z:
			s.active = false
			s.node.visible = false
	for st in _streaks:
		st.position.z += spd * 1.5 * delta
		if st.position.z > 8.0:
			st.position.z -= 58.0
			st.position.x = _rng.randf_range(-9.0, 9.0)
			st.position.y = _rng.randf_range(0.3, 4.5)


func _shake(dur: float, amp: float) -> void:
	_shake_t = dur
	_shake_dur = dur
	_shake_amp = amp


func _physics_process(delta: float) -> void:
	match state:
		State.MENU:
			_move_world(delta, MENU_CRUISE_SPEED)
			_update_camera(delta, MENU_CRUISE_SPEED)
		State.PLAYING:
			run_time += delta
			# السرعة: v(t) = 26 - 17*exp(-t/35)، تبدأ 9 وسقف 26.
			speed = minf(SPEED_START + (SPEED_CAP - SPEED_START) * (1.0 - exp(-run_time / SPEED_TAU)), SPEED_CAP)
			# التعثر: 55% لـ 0.6ث ثم عودة تدريجية 1.5ث.
			var slow_factor := 1.0
			if _slow_t > 0.0:
				_slow_t -= delta
				if _slow_t > 1.5:
					slow_factor = 0.55
				else:
					slow_factor = lerpf(1.0, 0.55, maxf(_slow_t, 0.0) / 1.5)
			speed_eff = speed * slow_factor
			player.set_speed(speed_eff)
			distance += speed_eff * delta
			multiplier = mini(1 + int(distance / MULT_STEP), MULT_CAP)
			score = int(distance * float(multiplier)) + coin_score
			if _combo_timer > 0.0:
				_combo_timer -= delta
				if _combo_timer <= 0.0:
					combo = 0
			# تتبّع المسار السابق لتغيير المسار (للارتداد عند الاصطدام الجانبي).
			if player.lane_changing:
				if not _change_tracked:
					_change_tracked = true
					_change_dir = player.lane_dir
			else:
				_change_tracked = false
				_prev_lane = player.lane_index
			# أحداث القفز/الانزلاق/الهبوط (صوت + كاميرا).
			if player.jumping and not _was_jumping:
				_fov_kick = 3.0
				_play_sfx(_audio_action, SfxBank.jump())
			if player.sliding and not _was_sliding:
				_play_sfx(_audio_action, SfxBank.slide())
			_was_jumping = player.jumping
			_was_sliding = player.sliding
			if player.grounded and not _was_grounded and run_time > 0.5:
				_shake(0.12, 0.05)
			_was_grounded = player.grounded
			# المولّد (معطّل في الاختبار الآلي واللقطات — توليد مكتوب).
			if not _autotest and not _shots:
				_dist_to_next_spawn -= speed_eff * delta
				if _dist_to_next_spawn <= 0.0:
					_spawn_pattern()
			if _soak:
				_run_soak_ai()
			_move_world(delta, speed_eff)
			_check_collisions()
			_check_coins()
			# المطاردة.
			if _chaser_active:
				_chaser_timer -= delta
				if _chaser_timer <= 0.0:
					_chaser_active = false
					chaser.retreat()
			chaser.update_chaser(delta, player.position.x, speed_eff)
			_streaks_root.visible = speed_eff > 16.0
			_update_camera(delta, speed_eff)
			_update_hud()
		State.COUNTDOWN, State.PAUSED, State.ENDED:
			_update_camera(delta, speed)


func _update_camera(delta: float, spd: float) -> void:
	# تنعيم أفقي 0.15 ثانية.
	var k := 1.0 - exp(-delta / 0.15)
	_cam_x = _cam_x + (player.position.x - _cam_x) * k
	# في القفز تتبع الكاميرا 60% فقط من الارتفاع.
	var cam_y: float = 3.4 + player.jump_y * 0.6
	var shake_off := Vector3.ZERO
	if _shake_t > 0.0:
		_shake_t -= delta
		var w := _shake_amp * clampf(_shake_t / _shake_dur, 0.0, 1.0)
		shake_off = Vector3(_rng.randf_range(-w, w), _rng.randf_range(-w, w), 0)
	camera.position = Vector3(_cam_x, cam_y, 6.2) + shake_off
	camera.look_at(Vector3(player.position.x * 0.3, 1.2, -9.0), Vector3.UP)
	camera.rotation.z = player.lane_roll
	# FOV ‏60 إلى 68 مع السرعة + قفزة لحظية عند القفز/المرور القريب.
	if _fov_kick > 0.0:
		_fov_kick = maxf(0.0, _fov_kick - delta * 8.0)
	var target_fov := 60.0 + 8.0 * clampf((spd - 9.0) / 15.0, 0.0, 1.0) + _fov_kick
	camera.fov = lerpf(camera.fov, target_fov, clampf(delta * 3.0, 0.0, 1.0))


func _process(delta: float) -> void:
	if state == State.COUNTDOWN:
		_countdown_t -= delta
		var n := int(ceil(_countdown_t / 0.5))
		_countdown_label.text = str(maxi(n, 1))
		if _countdown_t <= 0.0:
			_countdown_label.visible = false
			state = State.PLAYING
			player.running = true
	if state == State.PLAYING and _hint_label.visible:
		if run_time > 6.0:
			_hint_label.visible = false
	# وميض أحمر خفيف على الحواف بعد التعثر.
	if _vig_t > 0.0:
		_vig_t = maxf(0.0, _vig_t - delta / 0.6)
		_vignette.modulate.a = _vig_t * 0.6
		if _vig_t <= 0.0:
			_vignette.modulate.a = 0.0
	# نبض المضاعف عند الزيادة.
	if _mult_pulse > 0.0:
		_mult_pulse = maxf(0.0, _mult_pulse - delta * 2.5)
		var s := 1.0 + 0.45 * _mult_pulse
		_mult_label.scale = Vector2(s, s)
	# نصوص الجنيهات الطافية.
	for i in range(_float_labels.size()):
		if _float_t[i] > 0.0:
			_float_t[i] -= delta
			var l := _float_labels[i]
			l.position.y -= 55.0 * delta
			l.modulate.a = clampf(_float_t[i] / 0.9, 0.0, 1.0)
			if _float_t[i] <= 0.0:
				l.visible = false
	# نبض «رقم قياسي جديد!» في شاشة النهاية.
	if state == State.ENDED and _record_label.visible:
		var p := 1.0 + 0.08 * sin(Time.get_ticks_msec() / 150.0)
		_record_label.scale = Vector2(p, p)
	if _autotest:
		_run_autotest(delta)
	if _shots:
		_run_shots(delta)
	if _soak:
		_run_soak(delta)


# ---------- الاختبار الآلي ----------

func _test_spawn_obstacle(subtype: String, lane: int, z: float) -> ObsSlot:
	return _spawn_obstacle_at(subtype, lane, z)


func _test_spawn_coins(lane: int, z: float, count: int) -> CoinSlot:
	var first: CoinSlot = null
	for i in range(count):
		var s := _spawn_coin_at(1, lane, 0.9, z - float(i) * 2.4)
		if first == null:
			first = s
	return first


func _collision_unit_tests() -> Dictionary:
	# اختبارات خالصة لرياضيات التصادم (بلا توقيت): كلها يجب أن تنجح.
	var cases := [
		# [الاسم، النوع، half_w، half_d، obs_x، obs_z، px، bottom، top، low_top، high_bottom، wide_h، المتوقع]
		["قفز فوق منخفضة", ObstacleFactory.KIND_LOW, 0.78, 0.28, 0.0, 0.0, 0.0, 1.6, 3.3, 0.74, 0.0, 0.0, false],
		["وقوف في منخفضة", ObstacleFactory.KIND_LOW, 0.78, 0.28, 0.0, 0.0, 0.0, 0.0, 1.7, 0.74, 0.0, 0.0, true],
		["قفز منخفض (0.5م) في منخفضة", ObstacleFactory.KIND_LOW, 0.78, 0.28, 0.0, 0.0, 0.0, 0.5, 2.2, 0.74, 0.0, 0.0, true],
		["انزلاق تحت عالية", ObstacleFactory.KIND_HIGH, 0.97, 0.14, 0.0, 0.0, 0.0, 0.0, 0.8, 0.0, 1.24, 0.0, false],
		["وقوف في عالية", ObstacleFactory.KIND_HIGH, 0.97, 0.14, 0.0, 0.0, 0.0, 0.0, 1.7, 0.0, 1.24, 0.0, true],
		["قفز في عالية", ObstacleFactory.KIND_HIGH, 0.97, 0.14, 0.0, 0.0, 0.0, 1.6, 3.3, 0.0, 1.24, 0.0, true],
		["قفز فوق عريضة (ممنوع)", ObstacleFactory.KIND_WIDE, 0.97, 1.2, 0.0, 0.0, 0.0, 1.6, 3.3, 0.0, 0.0, 1.7, true],
		["وقوف في عريضة", ObstacleFactory.KIND_WIDE, 0.97, 1.2, 0.0, 0.0, 0.0, 0.0, 1.7, 0.0, 0.0, 1.7, true],
		["مسار مجاور آمن", ObstacleFactory.KIND_WIDE, 0.97, 1.2, 0.0, 0.0, 2.2, 0.0, 1.7, 0.0, 0.0, 1.7, false],
		["عقبة بعيدة في العمق", ObstacleFactory.KIND_LOW, 0.78, 0.28, 0.0, 5.0, 0.0, 0.0, 1.7, 0.74, 0.0, 0.0, false],
	]
	var passed := 0
	for c in cases:
		var got := _would_collide(int(c[1]), float(c[2]), float(c[3]), float(c[4]), float(c[5]),
			float(c[6]), float(c[7]), float(c[8]), float(c[9]), float(c[10]), float(c[11]))
		var ok: bool = got == bool(c[12])
		if ok:
			passed += 1
		print("[AUTOTEST] collision '%s': got=%s expected=%s %s" % [c[0], got, c[12], "PASS" if ok else "FAIL"])
	return {"passed": passed, "total": cases.size()}


func _run_autotest(delta: float) -> void:
	_at_time += delta
	if not _at_fired.has("validate"):
		_at_fired["validate"] = true
		var results := Patterns.validate_all()
		var ok_count := 0
		for r in results:
			if bool(r["ok"]):
				ok_count += 1
			else:
				print("[AUTOTEST] pattern %s INVALID: %s" % [r["id"], r["error"]])
		var sim := Patterns.simulate(1234, 200, 40)
		print("[AUTOTEST] patterns: %d/%d solvable; monte-carlo: %d sequences, %d patterns, %d failures %s" % [
			ok_count, results.size(), int(sim["sequences"]), int(sim["patterns"]), int(sim["failures"]), sim["failure_ids"]])
		_at_checks["patterns_ok"] = ok_count == results.size()
		_at_checks["sim_failures"] = int(sim["failures"])
		print("[AUTOTEST] chaser anim: '%s'" % chaser.get_anim_name())
	# خطة الأوامر: مسار، قفز، انزلاق — بعد مرور خط الجنيهات (1.8–2.8ث).
	var plan := {1.0: "left", 2.8: "jump", 3.2: "right", 3.6: "slide", 4.0: "jump"}
	for t in plan.keys():
		if _at_time >= t and not _at_fired.has(t):
			_at_fired[t] = true
			player.queue_command(plan[t])
			print("[AUTOTEST] t=%.1f cmd=%s lane=%d x=%.2f y=%.2f" % [t, plan[t], player.lane_index, player.position.x, player.jump_y])
	# خط جنيهات في المسار الأيسر قبل أمر «left».
	if _at_time >= 0.5 and not _at_fired.has("coins"):
		_at_fired["coins"] = true
		_test_spawn_coins(0, -12.0, 5)
		print("[AUTOTEST] coin line spawned (lane 0, 5 coins)")
	if _at_time >= 3.0 and not _at_fired.has("coins_check"):
		_at_fired["coins_check"] = true
		_at_checks["coins"] = coin_count
		print("[AUTOTEST] coins collected: %d (expected >=4) %s" % [coin_count, "PASS" if coin_count >= 4 else "FAIL"])
	if _at_time >= 4.4 and not _at_fired.has("coll_tests"):
		_at_fired["coll_tests"] = true
		var r := _collision_unit_tests()
		_at_checks["coll_math"] = int(r["passed"]) == int(r["total"])
	# الاصطدام الأول: حاجز في مسار اللاعب → تعثّر + كارو.
	if _at_time >= 4.6 and not _at_fired.has("hit1"):
		_at_fired["hit1"] = true
		_test_spawn_obstacle("barrier", player.lane_index, -6.0)
		print("[AUTOTEST] hit1 obstacle spawned in lane %d" % player.lane_index)
	if _at_time >= 5.8 and not _at_fired.has("hit1_check"):
		_at_fired["hit1_check"] = true
		var ok: bool = player.invulnerable and chaser.visible and state == State.PLAYING
		_at_checks["stumble"] = ok
		print("[AUTOTEST] stumble: invulnerable=%s chaser_visible=%s state=PLAYING %s" % [player.invulnerable, chaser.visible, "PASS" if ok else "FAIL"])
	# الاصطدام الثاني بعد انتهاء الحصانة → نهاية الجولة.
	if _at_time >= 6.4 and not _at_fired.has("hit2"):
		_at_fired["hit2"] = true
		if not player.invulnerable:
			_test_spawn_obstacle("rickshaw", player.lane_index, -4.0)
			print("[AUTOTEST] hit2 obstacle spawned in lane %d" % player.lane_index)
		else:
			_at_fired["hit2_retry"] = false
	if _at_fired.has("hit2") and not _at_fired.has("hit2_retry") and player.invulnerable:
		_at_fired["hit2_retry"] = true
		_test_spawn_obstacle("rickshaw", player.lane_index, -4.0)
		print("[AUTOTEST] hit2 obstacle spawned (retry after invulnerable)")
	if _at_time >= 7.4 and not _at_fired.has("end_check"):
		_at_fired["end_check"] = true
		var ok2 := state == State.ENDED and _end_panel.visible
		_at_checks["end"] = ok2
		_at_checks["run1_distance"] = distance
		_at_checks["run1_score"] = score
		_at_checks["run1_coins"] = coin_count
		_at_checks["run1_coin_score"] = coin_score
		print("[AUTOTEST] end: state=%d end_panel=%s %s" % [state, _end_panel.visible, "PASS" if ok2 else "FAIL"])
	# إعادة تشغيل فورية.
	if _at_time >= 7.8 and not _at_fired.has("restart"):
		_at_fired["restart"] = true
		start_game()
		var ok3 := state == State.PLAYING and distance < 1.0 and coin_count == 0
		_at_checks["restart"] = ok3
		print("[AUTOTEST] restart: state=%d distance=%.1f coins=%d %s" % [state, distance, coin_count, "PASS" if ok3 else "FAIL"])
	if _at_time >= 2.0 and not _at_fired.has("shot"):
		_at_fired["shot"] = true
		if DisplayServer.get_name() != "headless":
			var img := get_viewport().get_texture().get_image()
			img.save_png("/tmp/kab-al-zogha-shot.png")
			print("[AUTOTEST] screenshot saved /tmp/kab-al-zogha-shot.png")
	if _at_time >= 9.0:
		var all_ok: bool = bool(_at_checks.get("patterns_ok", false)) \
			and int(_at_checks.get("sim_failures", -1)) == 0 \
			and bool(_at_checks.get("coll_math", false)) \
			and int(_at_checks.get("coins", 0)) >= 4 \
			and bool(_at_checks.get("stumble", false)) \
			and bool(_at_checks.get("end", false)) \
			and bool(_at_checks.get("restart", false))
		print("[AUTOTEST] RESULT run1: distance=%.1f score=%d coins=%d coin_score=%d speed=%.2f mult=x%d lane=%d recycles=%d patterns=%d obstacles=%d spawned_coins=%d" % [
			float(_at_checks.get("run1_distance", 0.0)), int(_at_checks.get("run1_score", 0)),
			int(_at_checks.get("run1_coins", 0)), int(_at_checks.get("run1_coin_score", 0)), speed, multiplier, player.lane_index, _recycles,
			_spawned_patterns, _spawned_obstacles, _spawned_coins])
		print("[AUTOTEST] %s" % ("OK" if all_ok and float(_at_checks.get("run1_distance", 0.0)) > 30.0 else "FAIL"))
		get_tree().quit()


# ---------- اختبار التحمّل (-- --soak): لاعب آلي جشع بسيط ----------

func _lane_clear_of_wide(lane: int, z: float) -> bool:
	for s in _obs_slots:
		if not s.active or s.hit:
			continue
		if s.kind != ObstacleFactory.KIND_WIDE:
			continue
		if absf(s.x - LANES[lane]) < 1.1 and absf(s.node.position.z - z) < 9.0:
			return false
	return true


func _run_soak_ai() -> void:
	if player.lane_changing:
		return
	var best: ObsSlot = null
	var best_z := -100.0
	for s in _obs_slots:
		if not s.active or s.hit:
			continue
		var z: float = s.node.position.z
		if z < -30.0 or z > 0.0:
			continue
		if absf(s.x - player.position.x) > 1.1:
			continue
		if z > best_z:
			best = s
			best_z = z
	if best == null:
		return
	var t_hit := -best_z / maxf(speed_eff, 1.0)
	match best.kind:
		ObstacleFactory.KIND_LOW:
			if t_hit < 0.45 and player.grounded:
				player.queue_command("jump")
		ObstacleFactory.KIND_HIGH:
			if t_hit < 0.45 and player.grounded and not player.sliding:
				player.queue_command("slide")
		ObstacleFactory.KIND_WIDE:
			if t_hit < 0.9:
				for dl in [-1, 1]:
					var nl: int = player.lane_index + dl
					if nl < 0 or nl > 2:
						continue
					if _lane_clear_of_wide(nl, best_z):
						player.queue_command("left" if dl < 0 else "right")
						return


func _run_soak(delta: float) -> void:
	_soak_time += delta
	if state == State.ENDED:
		_soak_restarts += 1
		start_game()
	if _soak_time - _soak_last_log >= 10.0:
		_soak_last_log = _soak_time
		print("[SOAK] t=%.0fs distance=%.0fm score=%d coins=%d speed=%.1f mult=x%d stumbles=%d ends=%d patterns=%d" % [
			_soak_time, distance, score, coin_count, speed_eff, multiplier,
			_soak_stumbles, _soak_ends, _spawned_patterns])
	if _soak_time >= 60.0:
		print("[SOAK] RESULT t=60s distance=%.0fm score=%d coins=%d speed=%.1f mult=x%d stumbles=%d ends=%d restarts=%d patterns=%d obstacles=%d spawned_coins=%d" % [
			distance, score, coin_count, speed_eff, multiplier,
			_soak_stumbles, _soak_ends, _soak_restarts,
			_spawned_patterns, _spawned_obstacles, _spawned_coins])
		get_tree().quit()

func _save_shot(fname: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("/tmp/kab-shots/" + fname)
	print("[SHOTS] saved /tmp/kab-shots/" + fname)


func _clear_shot_obs() -> void:
	if _shot_obs != null:
		_shot_obs.active = false
		_shot_obs.node.visible = false
		_shot_obs = null


func _run_shots(delta: float) -> void:
	_shot_time += delta
	match _shot_stage:
		0:
			_shot_obs = _test_spawn_obstacle("barrier", 1, -40.0)
			_shot_stage = 1
			_shot_time = 0.0
		1:
			if _shot_obs != null and _shot_obs.node.position.z >= -20.0:
				_save_shot("01-low-barrier.png")
				_clear_shot_obs()
				_shot_obs = _test_spawn_obstacle("laundry", 0, -40.0)
				_shot_stage = 2
				_shot_time = 0.0
		2:
			if _shot_obs != null and _shot_obs.node.position.z >= -20.0:
				_save_shot("02-high-laundry.png")
				_clear_shot_obs()
				_shot_obs = _test_spawn_obstacle("rickshaw", 1, -40.0)
				_shot_stage = 3
				_shot_time = 0.0
		3:
			if _shot_obs != null and _shot_obs.node.position.z >= -20.0:
				_save_shot("03-rickshaw.png")
				_clear_shot_obs()
				_shot_coin = _test_spawn_coins(1, -40.0, 8)
				_shot_stage = 4
				_shot_time = 0.0
		4:
			if _shot_coin != null and _shot_coin.node.position.z >= -14.0:
				_save_shot("04-coins.png")
				_shot_coin = null
				_shot_obs = _test_spawn_obstacle("rickshaw", player.lane_index, -3.0)
				_shot_stage = 5
				_shot_time = 0.0
		5:
			# انتظر الاصطدام (تعثّر) ثم 1.2ث حتى تقترب الكارو.
			if _shot_time >= 1.2 and _chaser_active:
				_save_shot("05-stumble-chaser.png")
				_shot_stage = 6
				_shot_time = 0.0
		6:
			if not player.invulnerable:
				_test_spawn_obstacle("rickshaw", player.lane_index, -3.0)
				_shot_stage = 7
				_shot_time = 0.0
		7:
			if state == State.ENDED and _shot_time >= 0.6:
				_save_shot("06-end-screen.png")
				print("[SHOTS] done")
				get_tree().quit()
		_:
			pass
	if _shot_time > 25.0:
		print("[SHOTS] TIMEOUT at stage %d" % _shot_stage)
		get_tree().quit()


# ---------- حالات اللعبة ----------

func start_game() -> void:
	run_time = 0.0
	distance = 0.0
	score = 0
	coin_score = 0
	coin_count = 0
	combo = 0
	_combo_timer = 0.0
	multiplier = 1
	speed = SPEED_START
	speed_eff = SPEED_START
	_recycles = 0
	_slow_t = 0.0
	_chaser_active = false
	_chaser_timer = 0.0
	_dist_to_next_spawn = 25.0
	_hard_streak = 0
	_spawned_patterns = 0
	_spawned_obstacles = 0
	_spawned_coins = 0
	_fov_kick = 0.0
	_vig_t = 0.0
	_mult_pulse = 0.0
	for s in _obs_slots:
		s.active = false
		s.node.visible = false
	for s in _coin_slots:
		s.active = false
		s.node.visible = false
	chaser.reset_chaser()
	player.reset_run()
	player.set_speed(speed)
	var centers := [15.0, -15.0, -45.0, -75.0]
	var initial_variants := [0, 1, 2, 3]
	for i in range(SEGMENT_COUNT):
		segments[i].position = Vector3(0, 0, centers[i])
		segments[i].show_variant(initial_variants[i])
	_cam_x = 0.0
	_was_grounded = true
	_was_jumping = false
	_was_sliding = false
	_last_hud_score = -1
	_last_hud_dist = -1
	_last_hud_speed = -1
	_last_hud_coins = -1
	_last_hud_mult = -1
	_menu_panel.visible = false
	_pause_panel.visible = false
	_end_panel.visible = false
	_record_label.visible = false
	_hud.visible = true
	_hint_label.visible = true
	_countdown_label.visible = false
	state = State.PLAYING
	player.running = true
	player.controls_enabled = true
	_update_hud()


func pause_game() -> void:
	if state != State.PLAYING:
		return
	state = State.PAUSED
	player.running = false
	player.controls_enabled = false
	_pause_panel.visible = true


func resume_game() -> void:
	if state != State.PAUSED:
		return
	_pause_panel.visible = false
	_countdown_label.visible = true
	_countdown_t = 1.5
	state = State.COUNTDOWN


func end_run() -> void:
	if state != State.PLAYING and state != State.PAUSED:
		return
	if _soak:
		_soak_ends += 1
	var new_best := score > best_score
	if new_best:
		best_score = score
	if int(distance) > best_distance:
		best_distance = int(distance)
	total_coins += coin_count
	_save_data()
	state = State.ENDED
	player.running = false
	player.controls_enabled = false
	_chaser_active = false
	_pause_panel.visible = false
	_hud.visible = false
	_end_stats_label.text = "المسافة: %d م\nالنقاط: %d\nالجنيهات: %d\nأفضل نتيجة: %d" % [int(distance), score, coin_count, best_score]
	_record_label.visible = new_best
	if new_best:
		_play_sfx(_audio_ui, SfxBank.record())
	_end_panel.visible = true


func _to_menu() -> void:
	state = State.MENU
	player.running = false
	player.controls_enabled = false
	player.reset_run()
	chaser.reset_chaser()
	_best_label.text = "أفضل نتيجة: %d" % best_score
	_menu_panel.visible = true
	_hud.visible = false
	_pause_panel.visible = false
	_end_panel.visible = false
	_countdown_label.visible = false


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_ESCAPE or k.keycode == KEY_P:
				if state == State.PLAYING:
					pause_game()
				elif state == State.PAUSED:
					resume_game()


func _update_hud() -> void:
	var d := int(distance)
	var s := int(speed_eff)
	if score != _last_hud_score:
		_score_label.text = str(score)
		_last_hud_score = score
	if d != _last_hud_dist:
		_dist_label.text = "%d م" % d
		_last_hud_dist = d
	if s != _last_hud_speed:
		_speed_label.text = "%.0f م/ث" % speed_eff
		_last_hud_speed = s
	if coin_count != _last_hud_coins:
		_coins_label.text = "جنيه: %d" % coin_count
		_last_hud_coins = coin_count
	if multiplier != _last_hud_mult:
		_mult_label.text = "×%d" % multiplier
		_mult_pulse = 1.0
		_last_hud_mult = multiplier


# ---------- الواجهة (عربية RTL بخط Cairo) ----------

func _panel_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.11, 0.16, 0.2, 0.88)
	s.corner_radius_top_left = 18
	s.corner_radius_top_right = 18
	s.corner_radius_bottom_left = 18
	s.corner_radius_bottom_right = 18
	s.content_margin_left = 28
	s.content_margin_right = 28
	s.content_margin_top = 24
	s.content_margin_bottom = 24
	return s


func _button_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color.html("#F2A541")
	s.corner_radius_top_left = 14
	s.corner_radius_top_right = 14
	s.corner_radius_bottom_left = 14
	s.corner_radius_bottom_right = 14
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s


func _make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_color_override("font_color", Color.html("#1F2A33"))
	b.add_theme_stylebox_override("normal", _button_style())
	b.add_theme_stylebox_override("hover", _button_style())
	b.custom_minimum_size = Vector2(300, 68)
	return b


func _make_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _center_panel() -> CenterContainer:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	return c


func _vignette_texture() -> ImageTexture:
	# توهج أحمر شعاعي على الحواف (للتعثر): شفاف في الوسط، أحمر عند الأطراف.
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var dx := (float(x) / float(size - 1)) * 2.0 - 1.0
			var dy := (float(y) / float(size - 1)) * 2.0 - 1.0
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf((d - 0.45) / 0.55, 0.0, 1.0)
			a = a * a * 0.9
			img.set_pixel(x, y, Color(1.0, 0.12, 0.08, a))
	return ImageTexture.create_from_image(img)


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)

	# ---- القائمة الرئيسية ----
	_menu_panel = _center_panel()
	root.add_child(_menu_panel)
	var menu_box := PanelContainer.new()
	menu_box.custom_minimum_size = Vector2(600, 0)
	menu_box.add_theme_stylebox_override("panel", _panel_style())
	_menu_panel.add_child(menu_box)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 14)
	mv.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_box.add_child(mv)
	var title := _make_label("كب الزوغة", 72, Color.html("#F2A541"))
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	mv.add_child(title)
	mv.add_child(_make_label("جري لا نهائي في شوارع الخرطوم", 28, Color.WHITE))
	mv.add_child(_make_label("العمارات — شارع 15", 24, Color.html("#7EC8E3")))
	_best_label = _make_label("أفضل نتيجة: 0", 24, Color.html("#F1C40F"))
	mv.add_child(_best_label)
	var play_btn := _make_button("العب")
	play_btn.pressed.connect(start_game)
	mv.add_child(play_btn)
	var hint := _make_label("اسحب يمين / يسار لتغيير المسار\nاسحب لأعلى للقفز • لأسفل للانزلاق\nعلى الحاسوب: الأسهم أو WASD", 22, Color.html("#D9D9D9"))
	mv.add_child(hint)
	mv.add_child(_make_label("المرحلة 2 — العقبات والجنيهات والمطاردة", 20, Color.html("#9AA5AD")))

	# ---- HUD ----
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hud)
	_score_label = _make_label("0", 64, Color.WHITE)
	_score_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_score_label.offset_left = -200
	_score_label.offset_right = 200
	_score_label.offset_top = 16
	_score_label.offset_bottom = 100
	_score_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_score_label.add_theme_constant_override("shadow_offset_x", 2)
	_score_label.add_theme_constant_override("shadow_offset_y", 2)
	_hud.add_child(_score_label)
	_mult_label = _make_label("×1", 30, Color.html("#F1C40F"))
	_mult_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_mult_label.offset_left = -100
	_mult_label.offset_right = 100
	_mult_label.offset_top = 96
	_mult_label.offset_bottom = 136
	_hud.add_child(_mult_label)
	_dist_label = _make_label("0 م", 28, Color.WHITE)
	_dist_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_dist_label.offset_left = -200
	_dist_label.offset_right = 200
	_dist_label.offset_top = 138
	_dist_label.offset_bottom = 182
	_hud.add_child(_dist_label)
	_speed_label = _make_label("9 م/ث", 26, Color.WHITE)
	_speed_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_speed_label.offset_left = 16
	_speed_label.offset_top = 20
	_speed_label.offset_right = 180
	_speed_label.offset_bottom = 60
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hud.add_child(_speed_label)
	_coins_label = _make_label("جنيه: 0", 26, Color.html("#F1C40F"))
	_coins_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_coins_label.offset_left = 16
	_coins_label.offset_top = 62
	_coins_label.offset_right = 200
	_coins_label.offset_bottom = 102
	_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hud.add_child(_coins_label)
	var pause_btn := _make_button("إيقاف")
	pause_btn.custom_minimum_size = Vector2(130, 56)
	pause_btn.add_theme_font_size_override("font_size", 24)
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.offset_left = -146
	pause_btn.offset_top = 16
	pause_btn.offset_right = -16
	pause_btn.offset_bottom = 72
	pause_btn.pressed.connect(pause_game)
	_hud.add_child(pause_btn)
	_hint_label = _make_label("يمين / يسار: غيّر المسار • لأعلى: اقفز • لأسفل: انزلق", 20, Color.WHITE)
	_hint_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_label.offset_left = -350
	_hint_label.offset_right = 350
	_hint_label.offset_top = -90
	_hint_label.offset_bottom = -50
	_hud.add_child(_hint_label)
	# نصوص الجنيهات الطافية (+1/+5).
	for i in range(6):
		var fl := _make_label("", 30, Color.html("#F1C40F"))
		fl.visible = false
		fl.set_anchors_preset(Control.PRESET_TOP_LEFT)
		fl.offset_left = 0
		fl.offset_top = 0
		fl.offset_right = 120
		fl.offset_bottom = 50
		_hud.add_child(fl)
		_float_labels.append(fl)
		_float_t.append(0.0)
	_countdown_label = _make_label("3", 120, Color.html("#F2A541"))
	_countdown_label.set_anchors_preset(Control.PRESET_CENTER)
	_countdown_label.offset_left = -100
	_countdown_label.offset_right = 100
	_countdown_label.offset_top = -100
	_countdown_label.offset_bottom = 100
	_countdown_label.visible = false
	root.add_child(_countdown_label)
	# وميض أحمر على الحواف (تعثّر).
	_vignette = TextureRect.new()
	_vignette.texture = _vignette_texture()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	root.add_child(_vignette)

	# ---- الإيقاف ----
	_pause_panel = _center_panel()
	_pause_panel.visible = false
	root.add_child(_pause_panel)
	var pause_box := PanelContainer.new()
	pause_box.add_theme_stylebox_override("panel", _panel_style())
	_pause_panel.add_child(pause_box)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 14)
	pause_box.add_child(pv)
	pv.add_child(_make_label("إيقاف مؤقت", 44, Color.WHITE))
	var resume_btn := _make_button("استئناف")
	resume_btn.pressed.connect(resume_game)
	pv.add_child(resume_btn)
	var restart_btn := _make_button("إعادة من البداية")
	restart_btn.pressed.connect(start_game)
	pv.add_child(restart_btn)
	var finish_btn := _make_button("إنهاء الجولة")
	finish_btn.pressed.connect(end_run)
	pv.add_child(finish_btn)
	var menu_btn := _make_button("القائمة الرئيسية")
	menu_btn.pressed.connect(_to_menu)
	pv.add_child(menu_btn)

	# ---- نهاية الجولة ----
	_end_panel = _center_panel()
	_end_panel.visible = false
	root.add_child(_end_panel)
	var end_box := PanelContainer.new()
	end_box.add_theme_stylebox_override("panel", _panel_style())
	_end_panel.add_child(end_box)
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 14)
	end_box.add_child(ev)
	ev.add_child(_make_label("انتهت الجولة", 44, Color.html("#F2A541")))
	_record_label = _make_label("رقم قياسي جديد!", 32, Color.html("#F1C40F"))
	_record_label.visible = false
	ev.add_child(_record_label)
	_end_stats_label = _make_label("", 28, Color.WHITE)
	ev.add_child(_end_stats_label)
	var again_btn := _make_button("العب مجدداً")
	again_btn.pressed.connect(start_game)
	ev.add_child(again_btn)
	var end_menu_btn := _make_button("القائمة الرئيسية")
	end_menu_btn.pressed.connect(_to_menu)
	ev.add_child(end_menu_btn)
