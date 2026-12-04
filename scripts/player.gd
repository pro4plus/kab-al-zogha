extends Node3D
## لاعب «كب الزوغة» — عثمان، إعادة بناء الشخصية (المرحلة 1.5).
##
## الواجهة العامة التي يستخدمها main.gd محفوظة كما هي تماماً:
##   reset_run(), set_speed(s), queue_command(cmd)
##   running, controls_enabled, lane_index, lane_roll, jumping, jump_y,
##   grounded, sliding, lane_changing, command_buffer, position
## جديد (ستستخدمه main.gd لاحقاً للاصطدام): stumble() + invulnerable.
##
## الأرقام من وثيقة التصميم (الجزء الثاني يغلب عند التعارض):
##  - 3 مسارات مراكزها x = -2.2 و 0 و +2.2، عرض المسار 2.2 م
##  - تغيير المسار 0.12 ثانية بمنحنى easeOutCubic، ميلان الجسم 12 درجة
##  - القفز: ارتفاع 1.6 م ومدة 0.62 ثانية بقوس قطع مكافئ
##  - نافذة قفز مبكر 120ms، وcoyote time ‏80ms
##  - الانزلاق: 0.7 ثانية، ويمكن قطعه بالقفز
##  - كبسولة اللاعب: عرض 0.6 م، ارتفاع 1.7 م، وأثناء الانزلاق 0.8 م
##
## الشخصية: primitives بمفاصل منفصلة ونسب بشرية (طول 1.7 م، الرأس ~1/5
## الطول)، جلابية بيضاء #F5F1E6، عمة بيضاء بطرف متدلٍ، مركوب #7A4A21،
## حقيبة زيتية #5E7B3A. دورة جري إجرائية بحلّ IK تحليلي لرجلين
## (تثبيت قدم تقريبي أثناء الملامسة + ارتداد ورك طبيعي)، مع
## Squash & Stretch وغبار جري/هبوط/انزلاق وتعثّر ووميض حصانة.
##
## ملاحظة عن Vuena Blocky Characters (CC0): نُزّلت العينة المجانية مباشرة
## (بلا حساب) وفُحصت — الهيكل chibi (الرجلان 28% فقط من الطول، الرأس
## ~39% منه)، شبكة واحدة ثابتة بوجه مرسوم، وبلا حركتي انزلاق/تعثّر —
## فلا تصلح جسماً لعثمان. استُخدمت أرقامها مرجعاً للتوقيت فقط
## (ارتداد ورك 9 سم، دورة جري 0.6 ث، انحناء قفز 10 سم).

const LANES: Array[float] = [-2.2, 0.0, 2.2]
const LANE_CHANGE_TIME := 0.12
const JUMP_HEIGHT := 1.6
const JUMP_TIME := 0.62
const JUMP_BUFFER := 0.12
const COYOTE_TIME := 0.08
const SLIDE_TIME := 0.7
const SWIPE_THRESHOLD := 40.0
const BODY_TILT_DEG := 12.0
const CAMERA_TILT_DEG := 3.0

# أبعاد الشخصية (متر) — نسب بشرية، الطول الكلي 1.7 م.
const HIP_HEIGHT := 0.85
const THIGH_LEN := 0.42
const SHIN_LEN := 0.38
const ANKLE_HEIGHT := 0.05 # ارتفاع الكاحل عن الأرض عندما تكون القدم مسطحة
const STANCE_FRAC := 0.42 # نسبة دورة الخطوة التي تكون فيها القدم على الأرض

var running := false
var controls_enabled := false

var lane_index := 1
var lane_from_x := 0.0
var lane_to_x := 0.0
var lane_timer := 0.0
var lane_changing := false
var lane_dir := 0
## ميلان الكاميرا الحالي بالراديان (يقرأه main.gd)، حتى 3 درجات.
var lane_roll := 0.0

var jumping := false
var jump_elapsed := 0.0
var jump_y := 0.0
var fast_fall := false
var slide_after_land := false
var jump_buffered := false
var jump_buffer_timer := 0.0
var coyote_timer := 0.0
var grounded := true

var sliding := false
var slide_timer := 0.0

## حصانة بعد التعثر (1.2 ثانية مع وميض)، يقرأها main.gd لاحقاً.
var invulnerable := false

var command_buffer: Array[String] = []

# الإدخال باللمس/الفأرة
var _drag_accum := Vector2.ZERO
var _dragging := false
var _touch_id := -1

# ---- حالة التحريك ----
var _speed := 9.0
var _speed_norm := 0.0 # 0 عند 9 م/ث، 1 عند 24 م/ث
var _run_phase := 0.0 # دورات كاملة (خطوتان لكل دورة)
var _hip_world := HIP_HEIGHT # ارتفاع الورك الفعلي (يتذبذب مع الخطوات)
var _idle_phase := 0.0
var _facing_y := PI # في القائمة يواجه الكاميرا، وأثناء الجري يدير ظهره لها
var _sq := 1.0 # Squash & Stretch: مقياس Y الحالي
var _sq_vel := 0.0
var _slide_blend := 0.0 # 0 جري، 1 انزلاق كامل
var _air_blend := 0.0 # 0 أرض، 1 هواء كامل
var _land_blend := 0.0 # امتصاص الهبوط، يتلاشى بعد الهبوط
var _stumble_timer := 0.0
var _invuln_timer := 0.0

# ---- مراجع النموذج ----
var _model: Node3D
var _root: Node3D # ارتداد + ميلان + ميلان مسار
var _torso: Node3D
var _head_pivot: Node3D
var _tail_pivot: Node3D
var _skirt_pivot: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D
var _foot_l: Node3D
var _foot_r: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _elbow_l: Node3D
var _elbow_r: Node3D
var _run_dust: GPUParticles3D
var _land_dust: GPUParticles3D
var _slide_dust: GPUParticles3D
var _mats := {}


func _ready() -> void:
	_build_model()
	_build_dust()
	position = Vector3(0.0, 0.0, 0.0)


func reset_run() -> void:
	lane_index = 1
	lane_from_x = 0.0
	lane_to_x = 0.0
	lane_timer = 0.0
	lane_changing = false
	lane_dir = 0
	lane_roll = 0.0
	jumping = false
	jump_elapsed = 0.0
	jump_y = 0.0
	fast_fall = false
	slide_after_land = false
	jump_buffered = false
	sliding = false
	slide_timer = 0.0
	command_buffer.clear()
	grounded = true
	invulnerable = false
	_stumble_timer = 0.0
	_invuln_timer = 0.0
	_run_phase = 0.0
	_hip_world = HIP_HEIGHT
	_sq = 1.0
	_sq_vel = 0.0
	_slide_blend = 0.0
	_air_blend = 0.0
	_land_blend = 0.0
	position = Vector3(0.0, 0.0, 0.0)
	if _model:
		_model.visible = true
		_model.rotation = Vector3.ZERO
		_model.scale = Vector3.ONE
		_reset_pose()


## تعثّر (الاصطدام الأول): تأرجح ذراعين واهتزاز جسم + حصانة 1.2 ث مع وميض.
## تستدعيها main.gd عند الاصطدام (المرحلة 2)؛ إعادة الاستدعاء خلال
## أول 150ms تُتجاهل حتى لا يتراكم المؤقت من حدث اصطدام واحد.
func stumble() -> void:
	if _stumble_timer > 0.45:
		return
	_stumble_timer = 0.6
	_invuln_timer = 1.2
	invulnerable = true


func set_speed(s: float) -> void:
	_speed = s


## أمر خارجي (يستخدمه الاختبار الآلي، ويستخدمه الإدخال داخلياً).
func queue_command(cmd: String) -> void:
	if not controls_enabled:
		return
	# تجاهل تكرار الأمر نفسه مباشرة (اهتزاز إصبع أو حدث مزدوج).
	if not command_buffer.is_empty() and command_buffer[command_buffer.size() - 1] == cmd:
		return
	if command_buffer.size() >= 2:
		command_buffer.pop_front() # يُهمل الأقدم، المخزن يسع أمرين فقط
	command_buffer.append(cmd)


func _input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_LEFT, KEY_A:
					queue_command("left")
				KEY_RIGHT, KEY_D:
					queue_command("right")
				KEY_UP, KEY_W, KEY_SPACE:
					queue_command("jump")
				KEY_DOWN, KEY_S:
					queue_command("slide")
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_touch_id = t.index
			_drag_accum = Vector2.ZERO
			_dragging = true
		elif t.index == _touch_id:
			_dragging = false
			_drag_accum = Vector2.ZERO
		return
	if event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _touch_id:
			_accumulate_drag(d.relative)
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			_drag_accum = Vector2.ZERO
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_accumulate_drag(mm.relative)


func _accumulate_drag(relative: Vector2) -> void:
	_drag_accum += relative
	if _drag_accum.length() < SWIPE_THRESHOLD:
		return
	# يُقرأ الاتجاه فور تجاوز العتبة، دون انتظار رفع الإصبع.
	var cmd := ""
	if absf(_drag_accum.x) > absf(_drag_accum.y):
		cmd = "right" if _drag_accum.x > 0.0 else "left"
	else:
		cmd = "jump" if _drag_accum.y < 0.0 else "slide"
	_drag_accum = Vector2.ZERO
	if cmd != "":
		queue_command(cmd)


func _physics_process(delta: float) -> void:
	if not running:
		return
	# تنفيذ أمر واحد من المخزن إذا لم يكن تغيير مسار قائماً.
	if not lane_changing and not command_buffer.is_empty():
		_execute_command(command_buffer.pop_front())
	# تغيير المسار.
	if lane_changing:
		lane_timer += delta
		var t := clampf(lane_timer / LANE_CHANGE_TIME, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - t, 3.0) # easeOutCubic
		position.x = lerpf(lane_from_x, lane_to_x, e)
		var tilt := sin(PI * t) * deg_to_rad(BODY_TILT_DEG)
		_root.rotation.z = -float(lane_dir) * tilt
		lane_roll = -float(lane_dir) * sin(PI * t) * deg_to_rad(CAMERA_TILT_DEG)
		if t >= 1.0:
			lane_changing = false
			position.x = lane_to_x
			_root.rotation.z = 0.0
			lane_roll = 0.0
	# مؤقتات القفز.
	if jump_buffer_timer > 0.0:
		jump_buffer_timer -= delta
		if jump_buffer_timer <= 0.0:
			jump_buffered = false
	if coyote_timer > 0.0:
		coyote_timer -= delta
	# القفز بقوس قطع مكافئ: y = 4h * p * (1-p).
	if jumping:
		var rate := 3.0 if fast_fall else 1.0
		jump_elapsed += delta * rate
		var p := clampf(jump_elapsed / JUMP_TIME, 0.0, 1.0)
		jump_y = 4.0 * JUMP_HEIGHT * p * (1.0 - p)
		position.y = jump_y
		if p >= 1.0:
			_land()
	# الانزلاق.
	if sliding:
		slide_timer -= delta
		if slide_timer <= 0.0:
			sliding = false


func _execute_command(cmd: String) -> void:
	match cmd:
		"left", "right":
			var dir := -1 if cmd == "left" else 1
			var target := clampi(lane_index + dir, 0, 2)
			if target == lane_index:
				return
			lane_index = target
			lane_dir = dir
			lane_from_x = position.x
			lane_to_x = LANES[lane_index]
			lane_timer = 0.0
			lane_changing = true
		"jump":
			if sliding:
				sliding = false
			if grounded or coyote_timer > 0.0:
				_start_jump()
			elif jumping:
				# قفز مبكر: إن كان الهبوط خلال 120ms يُنفذ القفز فور الهبوط.
				var remaining := JUMP_TIME - jump_elapsed
				if remaining <= JUMP_BUFFER:
					jump_buffered = true
					jump_buffer_timer = JUMP_BUFFER
		"slide":
			if jumping:
				# السحب لأسفل أثناء الهواء: هبوط سريع ثم انزلاق تلقائي.
				fast_fall = true
				slide_after_land = true
			elif grounded and not sliding:
				sliding = true
				slide_timer = SLIDE_TIME


func _start_jump() -> void:
	jumping = true
	jump_elapsed = 0.0
	fast_fall = false
	grounded = false
	coyote_timer = 0.0
	# تمدد لحظة الإقلاع (Squash & Stretch).
	_sq = 1.14
	_sq_vel = 0.4
	# ملاحظة: coyote time محفوظ كأمان لمن يغادر الأرض دون قفز (لا يحدث في
	# المرحلة 1 لأن الأرض مستمرة)؛ القفز المبكر قبل الهبوط يغطيه jump buffer.


func _land() -> void:
	jumping = false
	jump_elapsed = 0.0
	jump_y = 0.0
	position.y = 0.0
	grounded = true
	fast_fall = false
	# انضغاط لحظة الهبوط + غبار.
	_sq = 0.74
	_sq_vel = 0.0
	_land_blend = 1.0
	if _land_dust:
		_land_dust.restart()
	if jump_buffered:
		jump_buffered = false
		_start_jump()
	elif slide_after_land:
		slide_after_land = false
		sliding = true
		slide_timer = SLIDE_TIME


# ================= التحريك الإجرائي (بصري فقط، لا يؤثر في المنطق) =================

func _reset_pose() -> void:
	if _root == null:
		return
	_root.position = Vector3.ZERO
	_root.rotation = Vector3.ZERO
	_torso.rotation = Vector3.ZERO
	_head_pivot.rotation = Vector3.ZERO
	_tail_pivot.rotation = Vector3.ZERO
	_skirt_pivot.rotation = Vector3.ZERO
	for p in [_leg_l, _leg_r, _knee_l, _knee_r, _foot_l, _foot_r,
			_arm_l, _arm_r, _elbow_l, _elbow_r]:
		if p:
			p.rotation = Vector3.ZERO


func _process(delta: float) -> void:
	if _model == null:
		return
	_speed_norm = clampf((_speed - 9.0) / 15.0, 0.0, 1.0)

	# ---- مؤقتات التعثر والحصانة ----
	if _stumble_timer > 0.0:
		_stumble_timer -= delta
	if _invuln_timer > 0.0:
		_invuln_timer -= delta
		if _invuln_timer <= 0.0:
			invulnerable = false
	# وميض الحصانة 12 هرتز (الغبار ليس ابناً لـ _model فلا يومض معه).
	_model.visible = true
	if invulnerable:
		_model.visible = int(_invuln_timer * 12.0) % 2 == 0

	# ---- Squash & Stretch بنابض (انضغاط هبوط / تمدد إقلاع) ----
	# خطوة زمنية محدودة (1/30) حتى لا ينفجر النابض مع قفزات الإطارات
	# (حفظ لقطات، بطء العرض البرمجي).
	var sdt := minf(delta, 1.0 / 30.0)
	var k := 170.0
	var damp := 16.0
	_sq_vel += ((1.0 - _sq) * k - _sq_vel * damp) * sdt
	_sq += _sq_vel * sdt
	_sq = clampf(_sq, 0.6, 1.3)
	var inv_sqrt := 1.0 / sqrt(_sq)
	_model.scale = Vector3(inv_sqrt, _sq, inv_sqrt)

	# ---- مزج الحالات (انزلاق / هواء / هبوط) ----
	_slide_blend = move_toward(_slide_blend, 1.0 if sliding else 0.0, delta * 9.0)
	_air_blend = move_toward(_air_blend, 1.0 if jumping else 0.0, delta * 14.0)
	if _land_blend > 0.0:
		_land_blend = maxf(0.0, _land_blend - delta * 4.5)

	# ---- اتجاه الجسم: في القائمة يواجه الكاميرا، وأثناء الجري ظهره لها ----
	var target_facing := PI if not running else 0.0
	_facing_y = lerp_angle(_facing_y, target_facing, clampf(delta * 7.0, 0.0, 1.0))
	_model.rotation.y = _facing_y

	if not running:
		_animate_idle(delta)
	else:
		_animate_run(delta)

	_update_dust()


func _animate_idle(delta: float) -> void:
	_idle_phase += delta
	_root.position.y = sin(_idle_phase * 1.6) * 0.012
	_root.rotation.x = 0.0
	# rotation.z يُترك كما هو (قد يكون ميلان مسار قائماً أثناء الإيقاف).
	_torso.rotation = Vector3(0.0, 0.0, 0.0)
	# تنفس خفيف + تأرجح ذراعين + رأس ينظر حوله ببطء.
	var s := sin(_idle_phase * 1.6)
	_arm_l.rotation.x = s * 0.06
	_arm_r.rotation.x = -s * 0.06
	_arm_l.rotation.z = 0.10
	_arm_r.rotation.z = -0.10
	_elbow_l.rotation.x = 0.25
	_elbow_r.rotation.x = 0.25
	_leg_l.rotation.x = 0.0
	_leg_r.rotation.x = 0.0
	_knee_l.rotation.x = 0.0
	_knee_r.rotation.x = 0.0
	_foot_l.rotation.x = 0.0
	_foot_r.rotation.x = 0.0
	_head_pivot.rotation.y = 0.28 * sin(_idle_phase * 0.55)
	_head_pivot.rotation.x = -0.03
	_skirt_pivot.rotation.x = 0.0
	_tail_pivot.rotation.x = -0.25 + sin(_idle_phase * 1.6) * 0.05


## حلّ IK تحليلي لرجل واحدة في المستوى الأمامي-الخلفي.
## target بإحداثيات _root. يعيد زاوية الساق المطلقة (لاتجاه القدم).
func _solve_leg(hip: Node3D, knee: Node3D, target: Vector3) -> float:
	var rel := target - hip.position
	var d := clampf(Vector2(rel.y, rel.z).length(), 0.18, THIGH_LEN + SHIN_LEN - 0.01)
	# زاوية الهدف من العمودي نحو الأمام (-Z).
	var phi := atan2(-rel.z, -rel.y)
	var gamma := acos(clampf(
		(THIGH_LEN * THIGH_LEN + d * d - SHIN_LEN * SHIN_LEN) / (2.0 * THIGH_LEN * d),
		-1.0, 1.0))
	var thigh_ang := phi + gamma # الركبة أمام خط الورك-القدم
	var knee_pos := hip.position + Vector3(0.0, -cos(thigh_ang) * THIGH_LEN, -sin(thigh_ang) * THIGH_LEN)
	var shin_vec := target - knee_pos
	var shin_ang := atan2(-shin_vec.z, -shin_vec.y)
	hip.rotation.x = thigh_ang
	knee.rotation.x = shin_ang - thigh_ang
	return shin_ang


## موضع القدم في دورة الجري: y فوق الأرض، z أمام/خلف (الأمام سالب).
func _gait_foot(phase: float, step_half: float, lift_max: float) -> Vector3:
	var p := fmod(phase, 1.0)
	if p < STANCE_FRAC:
		# ملامسة: القدم ثابتة على الأرض وتتحرك للخلف بسرعة ثابتة
		# (تثبيت تقريبي — العالم يمرّ من تحتها).
		var u := p / STANCE_FRAC
		return Vector3(0.0, 0.0, lerpf(-step_half, step_half, u))
	# تأرجح: رفع للأمام بمنحنى ناعم.
	var u := (p - STANCE_FRAC) / (1.0 - STANCE_FRAC)
	var e := u * u * (3.0 - 2.0 * u)
	return Vector3(0.0, pow(sin(PI * u), 0.8) * lift_max, lerpf(step_half, -step_half, e))


## زاوية القدم المطلقة: مسطحة أثناء الملامسة، وأصابع للأسفل أثناء التأرجح.
func _gait_pitch(phase: float) -> float:
	var p := fmod(phase, 1.0)
	if p < STANCE_FRAC:
		return 0.0
	var u := (p - STANCE_FRAC) / (1.0 - STANCE_FRAC)
	return lerpf(-0.55, 0.0, u)


## وزن دعم الرجل (1 أثناء الملامسة، 0 أثناء الطيران) بحواف ناعمة.
func _support_weight(phase: float) -> float:
	var p := fmod(phase, 1.0)
	var w := smoothstep(0.0, 0.05, p) * (1.0 - smoothstep(STANCE_FRAC - 0.05, STANCE_FRAC, p))
	return w


func _animate_run(delta: float) -> void:
	var steps_per_sec := lerpf(3.4, 4.8, _speed_norm)
	var step_half := lerpf(0.30, 0.42, _speed_norm)
	var lift_max := lerpf(0.28, 0.38, _speed_norm)
	var stumble_w := 0.0
	if _stumble_timer > 0.0:
		# دخول سريع وخروج متدرج خلال آخر 0.2 ث.
		stumble_w = clampf(_stumble_timer / 0.2, 0.0, 1.0) * clampf((0.6 - _stumble_timer) / 0.08, 0.0, 1.0)

	# ---- تقدّم دورة الجري (تتجمد في الهواء وأثناء الانزلاق) ----
	if not jumping and not sliding:
		_run_phase += delta * steps_per_sec * 0.5
	var ph_l := fmod(_run_phase, 1.0)
	var ph_r := fmod(_run_phase + 0.5, 1.0)

	# ---- ارتفاع الورك من موضع قدم الملامسة (ارتداد طبيعي بلا برمجة مباشرة) ----
	# المدى المستخدم 0.72 (أقل من أقصى مدى 0.79) ليبقى هامش 7 سم
	# لتأخر تتبع الورك عن هدفه، فلا تقصر القدم عن الأرض أبداً.
	var reach := THIGH_LEN + SHIN_LEN - 0.08
	var w_l := _support_weight(ph_l)
	var w_r := _support_weight(ph_r)
	var target_hip := _hip_world
	var w_sum := w_l + w_r
	if w_sum > 0.05:
		var fz_l := _gait_foot(ph_l, step_half, lift_max).z
		var fz_r := _gait_foot(ph_r, step_half, lift_max).z
		# ارتفاع الورك = ارتفاع الكاحل (0.05) + الامتداد العمودي للرجل؛
		# بهذا لا يتجاوز المطلوب (0.78) حدّ الـ IK أبداً.
		var h_l := ANKLE_HEIGHT + sqrt(maxf(reach * reach - fz_l * fz_l, 0.09))
		var h_r := ANKLE_HEIGHT + sqrt(maxf(reach * reach - fz_r * fz_r, 0.09))
		target_hip = (w_l * h_l + w_r * h_r) / w_sum - 0.02 * _speed_norm
	else:
		# لحظة طيران: الورك عند قمة مداه الطبيعي (لا أعلى منه)،
		# حتى لا يتأخر عن النزول لحظة ملامسة القدم التالية.
		target_hip = ANKLE_HEIGHT + reach
	_hip_world = lerpf(_hip_world, target_hip, clampf(delta * 45.0, 0.0, 1.0))

	# ---- موضع الورك + ميلان الجذع ----
	var bob := _hip_world - HIP_HEIGHT
	var lean := (0.10 + 0.10 * _speed_norm) + 0.02 * sin(TAU * _run_phase)
	_root.position.y = bob * (1.0 - _air_blend) * (1.0 - _slide_blend) - 0.44 * _slide_blend - 0.06 * _land_blend
	_root.rotation.x = lean
	# ميلان المسار يُكتب في _physics_process على _root.rotation.z؛
	# نضيف فوقه تمايل الجري فقط عندما لا يكون تغيير مسار قائماً.
	if not lane_changing:
		_root.rotation.z = 0.03 * sin(TAU * _run_phase) + 0.07 * sin(TAU * _run_phase * 0.5 + 1.3) * stumble_w
	_torso.rotation.y = 0.06 * sin(TAU * _run_phase) + 0.14 * sin(_stumble_timer * 23.0) * stumble_w
	_torso.rotation.x = 0.10 * sin(_stumble_timer * 29.0) * stumble_w

	# ---- الرجلان: IK أثناء الجري، ووضعيات صريحة في الهواء/الانزلاق ----
	var shin_l := 0.0
	var shin_r := 0.0
	if jumping or _air_blend > 0.0:
		var jp := clampf(jump_elapsed / JUMP_TIME, 0.0, 1.0)
		var rise := 1.0 - smoothstep(0.40, 0.60, jp) # 1 صعود، 0 هبوط
		# صعود: ركب مثنية للأمام (thigh موجب = للأمام -Z).
		# هبوط: رجل ممدودة للأسفل تستقبل الأرض.
		var th_l := lerpf(0.30, 1.05, rise)
		var th_r := lerpf(0.55, 0.55, rise)
		var kn_l := lerpf(-0.25, -1.95, rise)
		var kn_r := lerpf(-1.15, -1.45, rise)
		var ft_l := lerpf(-0.15, -0.40, rise)
		var ft_r := lerpf(-0.30, -0.40, rise)
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, th_l, _air_blend)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, th_r, _air_blend)
		_knee_l.rotation.x = lerpf(_knee_l.rotation.x, kn_l, _air_blend)
		_knee_r.rotation.x = lerpf(_knee_r.rotation.x, kn_r, _air_blend)
		_foot_l.rotation.x = lerpf(_foot_l.rotation.x, ft_l - (th_l + kn_l), _air_blend)
		_foot_r.rotation.x = lerpf(_foot_r.rotation.x, ft_r - (th_r + kn_r), _air_blend)
		shin_l = th_l + kn_l
		shin_r = th_r + kn_r
	elif _slide_blend > 0.0:
		# انزلاق: اندفاع منخفض — رجل أمامية ممدودة للأمام، وأخرى مطوية خلفها.
		# (زوايا محسوبة هندسياً حتى يبقى باطن المركوب على الأرض
		# مع ورك بارتفاع 0.41 م وكاحل على 0.05 م.)
		var th_l := 1.15
		var th_r := 0.55
		var kn_l := -0.10
		var kn_r := -2.12
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, th_l, _slide_blend)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, th_r, _slide_blend)
		_knee_l.rotation.x = lerpf(_knee_l.rotation.x, kn_l, _slide_blend)
		_knee_r.rotation.x = lerpf(_knee_r.rotation.x, kn_r, _slide_blend)
		_foot_l.rotation.x = lerpf(_foot_l.rotation.x, 0.15 - (th_l + kn_l), _slide_blend)
		_foot_r.rotation.x = lerpf(_foot_r.rotation.x, 0.30 - (th_r + kn_r), _slide_blend)
		shin_l = th_l + kn_l
		shin_r = th_r + kn_r
	else:
		var tgt_l := _gait_foot(ph_l, step_half, lift_max)
		var tgt_r := _gait_foot(ph_r, step_half, lift_max)
		tgt_l.x = _leg_l.position.x
		tgt_r.x = _leg_r.position.x
		# هدف القدم بإحداثيات _root: باطن المركوب على الأرض، أي الكاحل
		# على ارتفاع ANKLE_HEIGHT فوقها (لا محور الكاحل نفسه على الأرض).
		tgt_l.y = -_root.position.y + ANKLE_HEIGHT + tgt_l.y
		tgt_r.y = -_root.position.y + ANKLE_HEIGHT + tgt_r.y
		shin_l = _solve_leg(_leg_l, _knee_l, tgt_l)
		shin_r = _solve_leg(_leg_r, _knee_r, tgt_r)
		_foot_l.rotation.x = _gait_pitch(ph_l) - shin_l
		_foot_r.rotation.x = _gait_pitch(ph_r) - shin_r

	# امتصاص الهبوط: ثني ركب إضافي يتلاشى (ركب للأمام، سيقان مطوية).
	if _land_blend > 0.0:
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.65, _land_blend * 0.8)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.45, _land_blend * 0.8)
		_knee_l.rotation.x = lerpf(_knee_l.rotation.x, -1.10, _land_blend * 0.8)
		_knee_r.rotation.x = lerpf(_knee_r.rotation.x, -0.85, _land_blend * 0.8)

	# ---- الذراعان: تأرجح بعكس الرجلين، مرفق مثني للأمام ----
	var arm_swing := 0.85
	var sw_l := -cos(TAU * ph_l) * arm_swing
	var sw_r := -cos(TAU * ph_r) * arm_swing
	var arm_l_x := sw_l
	var arm_r_x := sw_r
	# المرفق مثني للأمام (موجب) فتبقى اليد أمام الجسم أثناء الضخ.
	var elb_l := 1.50 + 0.25 * cos(TAU * ph_l + 0.5)
	var elb_r := 1.50 + 0.25 * cos(TAU * ph_r + 0.5)
	if jumping or _air_blend > 0.0:
		# قفز: ذراعان مرفوعتان للأمام ولأعلى.
		arm_l_x = lerpf(arm_l_x, 2.3, _air_blend)
		arm_r_x = lerpf(arm_r_x, 2.3, _air_blend)
		elb_l = lerpf(elb_l, 0.4, _air_blend)
		elb_r = lerpf(elb_r, 0.4, _air_blend)
	if _slide_blend > 0.0:
		# انزلاق: ذراعان للخلف.
		arm_l_x = lerpf(arm_l_x, -0.75, _slide_blend)
		arm_r_x = lerpf(arm_r_x, -0.75, _slide_blend)
		elb_l = lerpf(elb_l, 0.3, _slide_blend)
		elb_r = lerpf(elb_r, 0.3, _slide_blend)
	if stumble_w > 0.0:
		# تعثّر: تأرجح ذراعين (تدوير) مع اهتزاز.
		var flail := sin(_stumble_timer * 38.0) * 0.6
		arm_l_x = lerpf(arm_l_x, 2.0 + flail, stumble_w)
		arm_r_x = lerpf(arm_r_x, 2.0 - flail, stumble_w)
		elb_l = lerpf(elb_l, 0.6, stumble_w)
		elb_r = lerpf(elb_r, 0.6, stumble_w)
	_arm_l.rotation.x = arm_l_x
	_arm_r.rotation.x = arm_r_x
	_arm_l.rotation.z = lerpf(0.12, 0.55 + 0.25 * sin(_stumble_timer * 31.0), stumble_w)
	_arm_r.rotation.z = lerpf(-0.12, -0.55 - 0.25 * sin(_stumble_timer * 31.0), stumble_w)
	_elbow_l.rotation.x = elb_l
	_elbow_r.rotation.x = elb_r

	# ---- الرأس والجلابية وطرف العمة: حركة ثانوية ----
	_head_pivot.rotation.x = -0.06 - 0.04 * _speed_norm + 0.10 * _slide_blend
	_head_pivot.rotation.y = 0.10 * sin(_stumble_timer * 23.0) * stumble_w
	var skirt_trail := -0.22 - 0.14 * _speed_norm
	_skirt_pivot.rotation.x = skirt_trail + 0.06 * sin(TAU * _run_phase * 2.0 + 1.2) - 0.35 * _slide_blend
	_skirt_pivot.rotation.z = 0.04 * sin(TAU * _run_phase)
	_tail_pivot.rotation.x = -0.55 - 0.25 * _speed_norm + 0.18 * sin(TAU * _run_phase * 2.0 + 0.5) + 0.30 * _slide_blend
	_tail_pivot.rotation.z = 0.12 * sin(TAU * _run_phase * 2.0)


# ================= الغبار =================

func _update_dust() -> void:
	if _run_dust == null:
		return
	var on_ground := running and grounded and not jumping
	# غبار جري مستمر عند قدم الملامسة، يزداد مع السرعة.
	_run_dust.emitting = on_ground and not sliding
	if on_ground and not sliding:
		_run_dust.amount_ratio = 0.25 + 0.75 * _speed_norm
		# انبعاث من عند قدم الملامسة الحالية.
		var ph_l := fmod(_run_phase, 1.0)
		var stance_left := ph_l < STANCE_FRAC
		_run_dust.position.x = -0.13 if stance_left else 0.13
		_run_dust.position.z = 0.30
	# غبار انزلاق جانبي.
	if _slide_dust:
		_slide_dust.emitting = running and sliding
		_slide_dust.position.z = 0.35


func _soft_circle_texture() -> ImageTexture:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var dx := (float(x) / float(size - 1)) * 2.0 - 1.0
			var dy := (float(y) / float(size - 1)) * 2.0 - 1.0
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1, 1, 1, a * 0.85))
	return ImageTexture.create_from_image(img)


func _make_dust(amount: int, lifetime: float, vel: float, spread_deg: float,
		scale_min: float, scale_max: float, one_shot: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = one_shot
	p.explosiveness = 0.85 if one_shot else 0.0
	p.randomness = 0.5
	p.visibility_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(4, 2.5, 4))
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0.0, 0.7, 1.0) # للخلف (+Z) ولأعلى قليلاً
	mat.spread = spread_deg
	mat.initial_velocity_min = vel * 0.6
	mat.initial_velocity_max = vel
	mat.gravity = Vector3(0, -1.2, 0)
	mat.damping_min = 1.5
	mat.damping_max = 2.5
	mat.scale_min = scale_min
	mat.scale_max = scale_max
	# تلاشٍ مع العمر (شفافية 0.75 ← 0).
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.75))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	mat.color_ramp = grad_tex
	p.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.22)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.albedo_color = Color.html("#D9B77E") # غبار رملي
	qm.albedo_texture = _soft_circle_texture()
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = qm
	p.draw_pass_1 = quad
	p.emitting = false
	return p


func _build_dust() -> void:
	# الغبار ابنٌ للاعب مباشرة (لا لـ _model) حتى لا يومض مع وميض الحصانة.
	_run_dust = _make_dust(28, 0.6, 1.1, 38.0, 0.05, 0.10, false)
	_run_dust.position = Vector3(0, 0.05, 0.30)
	add_child(_run_dust)
	_land_dust = _make_dust(18, 0.55, 1.6, 55.0, 0.07, 0.13, true)
	_land_dust.position = Vector3(0, 0.05, 0.10)
	add_child(_land_dust)
	_slide_dust = _make_dust(24, 0.5, 1.4, 70.0, 0.06, 0.12, false)
	_slide_dust.position = Vector3(0, 0.06, 0.35)
	add_child(_slide_dust)


# ================= بناء شخصية عثمان من primitives =================

func _mat(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	_mats[key] = m
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = _mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, r_top: float, r_bottom: float, height: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bottom
	mesh.height = height
	mesh.radial_segments = 16
	mi.mesh = mesh
	mi.material_override = _mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi


func _sphere(parent: Node3D, radius: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	mi.mesh = mesh
	mi.material_override = _mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi


func _pivot(parent: Node3D, pos: Vector3, node_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	parent.add_child(n)
	return n


func _build_model() -> void:
	var white := Color.html("#F5F1E6") # جلابية بيضاء
	var white_bright := Color.html("#FBF8F0") # أبيض ناصع (أطراف بارزة)
	var skin := Color.html("#8D5A3B") # بشرة بنية دافئة
	var leather := Color.html("#7A4A21") # مركوب جلدي بني
	var leather_dark := Color.html("#5C3317")
	var olive := Color.html("#5E7B3A") # حقيبة زيتية
	var olive_dark := Color.html("#4A6330")
	var sand := Color.html("#D9B77E") # حزام رملي
	var dark := Color.html("#2B2B2B")
	var beard_col := Color.html("#3A2A1A")

	_model = Node3D.new()
	_model.name = "Model"
	add_child(_model)
	_root = _pivot(_model, Vector3.ZERO, "Root")
	# الأمام -Z (بعيداً عن الكاميرا أثناء الجري)، والظهر +Z نحو الكاميرا.

	# ---- الحوض والجلابية السفلية (تتطاير من الأسفل) ----
	_box(_root, Vector3(0.34, 0.18, 0.24), Vector3(0, 0.87, 0), white)
	_skirt_pivot = _pivot(_root, Vector3(0, 0.90, 0), "SkirtPivot")
	# مخروط واسع قصير: الحافة عند 0.54 م فيكشف الركبتين والساقين والمركوب
	# أثناء الجري (المرجع: الطرف السفلي يتطاير ويتكشف الساقان والحذاء).
	_cyl(_skirt_pivot, 0.21, 0.30, 0.36, Vector3(0, -0.18, 0), white)
	_cyl(_skirt_pivot, 0.305, 0.31, 0.05, Vector3(0, -0.35, 0), Color.html("#E8E2D2")) # حافة سفلية
	_cyl(_skirt_pivot, 0.215, 0.22, 0.06, Vector3(0, -0.01, 0), sand) # حزام خصر رملي

	# ---- الجذع ----
	_torso = _pivot(_root, Vector3(0, 0.98, 0), "Torso")
	_box(_torso, Vector3(0.44, 0.36, 0.26), Vector3(0, 0.16, 0), white)
	# فتحة صدر بأزرار ظاهرة (الأمام -Z).
	_box(_torso, Vector3(0.10, 0.26, 0.02), Vector3(0, 0.24, -0.135), white_bright)
	for i in range(3):
		var b := _cyl(_torso, 0.018, 0.018, 0.015, Vector3(0, 0.32 - float(i) * 0.09, -0.145), dark)
		b.rotation.x = PI * 0.5
	# حزام خصر.
	_box(_torso, Vector3(0.46, 0.06, 0.28), Vector3(0, 0.0, 0), sand)
	# حقيبة قماش صغيرة على الظهر (+Z، تراها الكاميرا أثناء الجري) + حزامها.
	_box(_torso, Vector3(0.15, 0.22, 0.07), Vector3(0.24, 0.18, 0.155), olive)
	_box(_torso, Vector3(0.16, 0.07, 0.08), Vector3(0.24, 0.30, 0.155), olive_dark)
	var strap := _box(_torso, Vector3(0.05, 0.52, 0.02), Vector3(-0.08, 0.26, 0.145), olive_dark)
	strap.rotation.z = 0.5

	# ---- الرجلان: فخذ (محور ورك) ← ركبة ← ساق ← قدم/مركوب ----
	_leg_l = _pivot(_root, Vector3(-0.13, HIP_HEIGHT, 0), "LegL")
	_box(_leg_l, Vector3(0.15, 0.40, 0.16), Vector3(0, -0.20, 0), white)
	_knee_l = _pivot(_leg_l, Vector3(0, -THIGH_LEN, 0), "KneeL")
	_box(_knee_l, Vector3(0.13, 0.36, 0.14), Vector3(0, -0.18, 0), white)
	_foot_l = _pivot(_knee_l, Vector3(0, -SHIN_LEN, 0), "FootL")
	_box(_foot_l, Vector3(0.15, 0.06, 0.30), Vector3(0, -0.025, -0.04), leather) # مركوب
	_box(_foot_l, Vector3(0.16, 0.02, 0.06), Vector3(0, 0.008, -0.10), leather_dark) # سير المركوب
	_leg_r = _pivot(_root, Vector3(0.13, HIP_HEIGHT, 0), "LegR")
	_box(_leg_r, Vector3(0.15, 0.40, 0.16), Vector3(0, -0.20, 0), white)
	_knee_r = _pivot(_leg_r, Vector3(0, -THIGH_LEN, 0), "KneeR")
	_box(_knee_r, Vector3(0.13, 0.36, 0.14), Vector3(0, -0.18, 0), white)
	_foot_r = _pivot(_knee_r, Vector3(0, -SHIN_LEN, 0), "FootR")
	_box(_foot_r, Vector3(0.15, 0.06, 0.30), Vector3(0, -0.025, -0.04), leather)
	_box(_foot_r, Vector3(0.16, 0.02, 0.06), Vector3(0, 0.008, -0.10), leather_dark)

	# ---- الذراعان: كتف ← مرفق ← يد (أكمام جلابية واسعة) ----
	_arm_l = _pivot(_torso, Vector3(-0.27, 0.32, 0), "ArmL")
	_box(_arm_l, Vector3(0.14, 0.28, 0.15), Vector3(0, -0.14, 0), white)
	_box(_arm_l, Vector3(0.15, 0.05, 0.16), Vector3(0, -0.27, 0), white_bright)
	_elbow_l = _pivot(_arm_l, Vector3(0, -0.28, 0), "ElbowL")
	_box(_elbow_l, Vector3(0.12, 0.25, 0.13), Vector3(0, -0.125, 0), white)
	_box(_elbow_l, Vector3(0.11, 0.11, 0.11), Vector3(0, -0.30, 0), skin)
	_arm_r = _pivot(_torso, Vector3(0.27, 0.32, 0), "ArmR")
	_box(_arm_r, Vector3(0.14, 0.28, 0.15), Vector3(0, -0.14, 0), white)
	_box(_arm_r, Vector3(0.15, 0.05, 0.16), Vector3(0, -0.27, 0), white_bright)
	_elbow_r = _pivot(_arm_r, Vector3(0, -0.28, 0), "ElbowR")
	_box(_elbow_r, Vector3(0.12, 0.25, 0.13), Vector3(0, -0.125, 0), white)
	_box(_elbow_r, Vector3(0.11, 0.11, 0.11), Vector3(0, -0.30, 0), skin)

	# ---- الرأس + العمة البيضاء الملفوفة ----
	_head_pivot = _pivot(_torso, Vector3(0, 0.40, 0), "HeadPivot")
	_cyl(_head_pivot, 0.06, 0.07, 0.08, Vector3(0, -0.02, 0), skin) # رقبة
	var head := _sphere(_head_pivot, 0.15, Vector3(0, 0.10, 0), skin)
	head.scale = Vector3(1.02, 1.10, 0.98)
	# عينان ولحية خفيفة (الأمام -Z).
	_box(_head_pivot, Vector3(0.025, 0.035, 0.012), Vector3(-0.055, 0.12, -0.138), dark)
	_box(_head_pivot, Vector3(0.025, 0.035, 0.012), Vector3(0.055, 0.12, -0.138), dark)
	_box(_head_pivot, Vector3(0.13, 0.07, 0.03), Vector3(0, 0.0, -0.135), beard_col)
	_box(_head_pivot, Vector3(0.10, 0.02, 0.02), Vector3(0, 0.05, -0.142), beard_col)
	# لفات العمة: طبقات أفقية + قمة مسطحة.
	_cyl(_head_pivot, 0.155, 0.165, 0.09, Vector3(0, 0.20, 0), white_bright)
	_cyl(_head_pivot, 0.16, 0.155, 0.07, Vector3(0, 0.245, 0), white)
	_sphere(_head_pivot, 0.105, Vector3(0, 0.28, 0), white_bright)
	# خطوط لف خفيفة.
	_cyl(_head_pivot, 0.166, 0.166, 0.012, Vector3(0, 0.225, 0), Color.html("#D8D2C2"))
	# طرف العمة المتدلي خلف الرأس (+Z) يرفرف مع الجري.
	_tail_pivot = _pivot(_head_pivot, Vector3(0, 0.16, 0.13), "TailPivot")
	_box(_tail_pivot, Vector3(0.07, 0.26, 0.02), Vector3(0, -0.13, 0), white)
	_box(_tail_pivot, Vector3(0.075, 0.04, 0.022), Vector3(0, -0.25, 0), Color.html("#E8E2D2"))
