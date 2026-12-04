extends Node3D
## «كب الزوغة» — المرحلة 1: النواة.
## يدير حالة اللعبة، والسرعة، والكاميرا، وتجميع مقاطع الشارع (pooling)، والواجهة.
## الأرقام من وثيقة التصميم (الجزء الثاني يغلب):
##  - السرعة: v(t) = 24 - 15 * exp(-t/80) م/ث، تبدأ 9 ولا تتجاوز 26
##  - الكاميرا: ارتفاع 3.4 م وبعد 6.2 م، تنظر لنقطة أمام اللاعب بـ 9 م وارتفاع 1.2 م
##  - FOV ‏60 يتسع إلى 68 مع السرعة، تنعيم أفقي 0.15 ثانية
##  - ضباب بعيد يبدأ 60 م ويكتمل 110 م
##  - مقاطع 30 م، 4 مقاطع أمام اللاعب ومقطع خلفه (6 مقاطع في التجميع)

const PlayerScript := preload("res://scripts/player.gd")
const SegmentScript := preload("res://scripts/street_segment.gd")

const SEGMENT_COUNT := 6
const SEGMENT_LENGTH := 30.0
const MENU_CRUISE_SPEED := 3.0

enum State { MENU, PLAYING, PAUSED, COUNTDOWN, ENDED }

var state: int = State.MENU
var run_time := 0.0
var distance := 0.0
var score := 0
var speed := 9.0
var best_score := 0

var player: Node3D
var camera: Camera3D
var segments: Array[Node3D] = []
var _cam_x := 0.0
var _rng := RandomNumberGenerator.new()
var _last_variant := -1
var _recycles := 0

# الواجهة
var _font: Font
var _menu_panel: Control
var _hud: Control
var _pause_panel: Control
var _end_panel: Control
var _score_label: Label
var _dist_label: Label
var _speed_label: Label
var _hint_label: Label
var _countdown_label: Label
var _end_stats_label: Label
var _last_hud_score := -1
var _last_hud_dist := -1
var _last_hud_speed := -1
var _countdown_t := 0.0

# اختبار آلي headless: -- --autotest
var _autotest := false
var _at_time := 0.0
var _at_fired := {}
# لقطتا تحقق بصري: القائمة + مقطع المحلات عن قرب: -- --signshot
var _signshot := false
var _shot_time := 0.0
var _shot_stage := 0


func _ready() -> void:
	_rng.seed = 1234
	_font = load("res://assets/fonts/Cairo.ttf")
	_build_environment()
	_build_camera()
	player = PlayerScript.new()
	player.name = "Player"
	add_child(player)
	_build_segments()
	_build_ui()
	_to_menu()
	if "--autotest" in OS.get_cmdline_user_args():
		_autotest = true
		start_game()
	if "--signshot" in OS.get_cmdline_user_args():
		_signshot = true
		# قرّب مقطع المحلات (اللافتات) من الكاميرا للتحقق البصري.
		segments[1].show_variant(4)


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
	sun.directional_shadow_max_distance = 150.0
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
	var centers := [15.0, -15.0, -45.0, -75.0, -105.0, -135.0]
	var initial_variants := [0, 1, 2, 3, 4, 0]
	for i in range(SEGMENT_COUNT):
		var seg = SegmentScript.new()
		seg.name = "Segment%d" % i
		add_child(seg)
		seg.setup(i)
		seg.position = Vector3(0, 0, centers[i])
		seg.show_variant(initial_variants[i])
		segments.append(seg)


func _next_variant() -> int:
	var v := _rng.randi_range(0, 4)
	if v == _last_variant:
		v = (v + 2) % 5
	_last_variant = v
	return v


func _move_world(delta: float, spd: float) -> void:
	for seg in segments:
		seg.position.z += spd * delta
		if seg.position.z > 45.0:
			seg.position.z -= SEGMENT_COUNT * SEGMENT_LENGTH
			seg.show_variant(_next_variant())
			_recycles += 1


func _physics_process(delta: float) -> void:
	match state:
		State.MENU:
			_move_world(delta, MENU_CRUISE_SPEED)
			_update_camera(delta, MENU_CRUISE_SPEED)
		State.PLAYING:
			run_time += delta
			speed = minf(24.0 - 15.0 * exp(-run_time / 80.0), 26.0)
			player.set_speed(speed)
			distance += speed * delta
			score = int(distance)
			_move_world(delta, speed)
			_update_camera(delta, speed)
			_update_hud()
		State.COUNTDOWN, State.PAUSED, State.ENDED:
			_update_camera(delta, speed)


func _update_camera(delta: float, spd: float) -> void:
	# تنعيم أفقي 0.15 ثانية.
	var k := 1.0 - exp(-delta / 0.15)
	_cam_x = _cam_x + (player.position.x - _cam_x) * k
	# في القفز تتبع الكاميرا 60% فقط من الارتفاع.
	var cam_y: float = 3.4 + player.jump_y * 0.6
	camera.position = Vector3(_cam_x, cam_y, 6.2)
	camera.look_at(Vector3(player.position.x * 0.3, 1.2, -9.0), Vector3.UP)
	camera.rotation.z = player.lane_roll
	# FOV ‏60 إلى 68 مع السرعة.
	var target_fov := 60.0 + 8.0 * clampf((spd - 9.0) / 15.0, 0.0, 1.0)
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
	if _autotest:
		_run_autotest(delta)
	if _signshot:
		_run_signshot(delta)


func _run_signshot(delta: float) -> void:
	_shot_time += delta
	if _shot_stage == 0 and _shot_time >= 0.6:
		_shot_stage = 1
		get_viewport().get_texture().get_image().save_png("/tmp/kab-menu-shot.png")
		print("[SIGNSHOT] menu screenshot saved")
		start_game()
		segments[1].show_variant(4) # start_game يعيد المقاطع للوضع الأولي
	elif _shot_stage == 1 and _shot_time >= 1.8:
		_shot_stage = 2
		get_viewport().get_texture().get_image().save_png("/tmp/kab-shops-shot.png")
		print("[SIGNSHOT] shops screenshot saved")
		get_tree().quit()


func _run_autotest(delta: float) -> void:
	_at_time += delta
	var plan := {1.0: "left", 1.5: "jump", 2.0: "right", 2.5: "slide", 3.0: "jump"}
	for t in plan.keys():
		if _at_time >= t and not _at_fired.has(t):
			_at_fired[t] = true
			player.queue_command(plan[t])
			print("[AUTOTEST] t=%.1f cmd=%s lane=%d x=%.2f y=%.2f" % [t, plan[t], player.lane_index, player.position.x, player.jump_y])
	if _at_time >= 2.0 and not _at_fired.has("shot"):
		_at_fired["shot"] = true
		var img := get_viewport().get_texture().get_image()
		img.save_png("/tmp/kab-al-zogha-shot.png")
		print("[AUTOTEST] screenshot saved /tmp/kab-al-zogha-shot.png")
	if _at_time >= 4.0:
		print("[AUTOTEST] RESULT distance=%.1f score=%d speed=%.2f lane=%d x=%.2f recycles=%d physics_frames=%d fps=%d" % [
			distance, score, speed, player.lane_index, player.position.x, _recycles,
			Engine.get_physics_frames(), Engine.get_frames_per_second()])
		print("[AUTOTEST] OK" if distance > 30.0 and score > 30 and _recycles >= 0 else "[AUTOTEST] FAIL")
		get_tree().quit()


# ---------- حالات اللعبة ----------

func start_game() -> void:
	run_time = 0.0
	distance = 0.0
	score = 0
	speed = 9.0
	_recycles = 0
	player.reset_run()
	player.set_speed(speed)
	# إعادة المقاطع لمواضعها الأولى (إعادة بدء خلال أقل من ثانية، بلا تحميل).
	var centers := [15.0, -15.0, -45.0, -75.0, -105.0, -135.0]
	var initial_variants := [0, 1, 2, 3, 4, 0]
	for i in range(SEGMENT_COUNT):
		segments[i].position = Vector3(0, 0, centers[i])
		segments[i].show_variant(initial_variants[i])
	_cam_x = 0.0
	_last_hud_score = -1
	_last_hud_dist = -1
	_last_hud_speed = -1
	_menu_panel.visible = false
	_pause_panel.visible = false
	_end_panel.visible = false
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
	if score > best_score:
		best_score = score
	state = State.ENDED
	player.running = false
	player.controls_enabled = false
	_pause_panel.visible = false
	_hud.visible = false
	_end_stats_label.text = "المسافة: %d م\nالنقاط: %d\nأفضل نتيجة (هذه الجلسة): %d" % [int(distance), score, best_score]
	_end_panel.visible = true


func _to_menu() -> void:
	state = State.MENU
	player.running = false
	player.controls_enabled = false
	player.reset_run()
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
	var s := int(speed)
	if score != _last_hud_score:
		_score_label.text = str(score)
		_last_hud_score = score
	if d != _last_hud_dist:
		_dist_label.text = "%d م" % d
		_last_hud_dist = d
	if s != _last_hud_speed:
		_speed_label.text = "%.0f م/ث" % speed
		_last_hud_speed = s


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
	var play_btn := _make_button("العب")
	play_btn.pressed.connect(start_game)
	mv.add_child(play_btn)
	var hint := _make_label("اسحب يمين / يسار لتغيير المسار\nاسحب لأعلى للقفز • لأسفل للانزلاق\nعلى الحاسوب: الأسهم أو WASD", 22, Color.html("#D9D9D9"))
	mv.add_child(hint)
	mv.add_child(_make_label("المرحلة 1 — النواة", 20, Color.html("#9AA5AD")))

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
	_dist_label = _make_label("0 م", 28, Color.WHITE)
	_dist_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_dist_label.offset_left = -200
	_dist_label.offset_right = 200
	_dist_label.offset_top = 96
	_dist_label.offset_bottom = 140
	_hud.add_child(_dist_label)
	_speed_label = _make_label("9 م/ث", 26, Color.WHITE)
	_speed_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_speed_label.offset_left = 16
	_speed_label.offset_top = 20
	_speed_label.offset_right = 180
	_speed_label.offset_bottom = 60
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hud.add_child(_speed_label)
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
	_countdown_label = _make_label("3", 120, Color.html("#F2A541"))
	_countdown_label.set_anchors_preset(Control.PRESET_CENTER)
	_countdown_label.offset_left = -100
	_countdown_label.offset_right = 100
	_countdown_label.offset_top = -100
	_countdown_label.offset_bottom = 100
	_countdown_label.visible = false
	root.add_child(_countdown_label)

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
	_end_stats_label = _make_label("", 28, Color.WHITE)
	ev.add_child(_end_stats_label)
	var again_btn := _make_button("العب مجدداً")
	again_btn.pressed.connect(start_game)
	ev.add_child(again_btn)
	var end_menu_btn := _make_button("القائمة الرئيسية")
	end_menu_btn.pressed.connect(_to_menu)
	ev.add_child(end_menu_btn)
