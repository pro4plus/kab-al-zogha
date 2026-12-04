extends Node3D
## لاعب «كب الزوغة» — عثمان.
## الأرقام من وثيقة التصميم (الجزء الثاني يغلب عند التعارض):
##  - 3 مسارات مراكزها x = -2.2 و 0 و +2.2، عرض المسار 2.2 م
##  - تغيير المسار 0.12 ثانية بمنحنى easeOutCubic، ميلان الجسم 12 درجة
##  - القفز: ارتفاع 1.6 م ومدة 0.62 ثانية بقوس قطع مكافئ
##  - نافذة قفز مبكر 120ms، وcoyote time ‏80ms
##  - الانزلاق: 0.7 ثانية، ويمكن قطعه بالقفز
##  - كبسولة اللاعب: عرض 0.6 م، ارتفاع 1.7 م، وأثناء الانزلاق 0.8 م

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

var command_buffer: Array[String] = []

# الإدخال باللمس/الفأرة
var _drag_accum := Vector2.ZERO
var _dragging := false
var _touch_id := -1

# مراجع النموذج للتحريك الإجرائي
var _model: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _torso: MeshInstance3D
var _skirt: MeshInstance3D
var _head: Node3D
var _run_phase := 0.0
var _speed := 9.0
var _squash := 1.0
var _idle_phase := 0.0
var _mats := {}


func _ready() -> void:
	_build_model()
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
	position = Vector3(0.0, 0.0, 0.0)
	if _model:
		_model.rotation = Vector3.ZERO
		_model.scale = Vector3.ONE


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
		_model.rotation.z = -float(lane_dir) * tilt
		lane_roll = -float(lane_dir) * sin(PI * t) * deg_to_rad(CAMERA_TILT_DEG)
		if t >= 1.0:
			lane_changing = false
			position.x = lane_to_x
			_model.rotation.z = 0.0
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
	# ملاحظة: coyote time محفوظ كأمان لمن يغادر الأرض دون قفز (لا يحدث في
	# المرحلة 1 لأن الأرض مستمرة)؛ القفز المبكر قبل الهبوط يغطيه jump buffer.


func _land() -> void:
	jumping = false
	jump_elapsed = 0.0
	jump_y = 0.0
	position.y = 0.0
	grounded = true
	fast_fall = false
	if jump_buffered:
		jump_buffered = false
		_start_jump()
	elif slide_after_land:
		slide_after_land = false
		sliding = true
		slide_timer = SLIDE_TIME


func _process(delta: float) -> void:
	# تحريك إجرائي (بصري فقط، لا يؤثر في المنطق).
	var target_squash := 0.47 if sliding else 1.0 # 0.8 / 1.7 أثناء الانزلاق
	_squash = lerpf(_squash, target_squash, clampf(delta * 14.0, 0.0, 1.0))
	if _model == null:
		return
	_model.scale.y = _squash
	if not running:
		# وقفة خفيفة في القائمة.
		_idle_phase += delta
		_model.position.y = sin(_idle_phase * 1.6) * 0.015
		_leg_l.rotation.x = 0.0
		_leg_r.rotation.x = 0.0
		_arm_l.rotation.x = sin(_idle_phase * 1.6) * 0.05
		_arm_r.rotation.x = -sin(_idle_phase * 1.6) * 0.05
		_model.rotation.x = 0.0
		return
	_model.position.y = 0.0
	if jumping:
		# قفز بمرحلتين: صعود برجل مثنية، وهبوط برجل ممدودة للأسفل.
		var p := clampf(jump_elapsed / JUMP_TIME, 0.0, 1.0)
		if p < 0.5:
			_leg_l.rotation.x = lerpf(_leg_l.rotation.x, -1.1, delta * 12.0)
			_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -0.5, delta * 12.0)
		else:
			_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.35, delta * 12.0)
			_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -0.15, delta * 12.0)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -2.4, delta * 10.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -2.4, delta * 10.0)
		_model.rotation.x = lerpf(_model.rotation.x, 0.08, delta * 8.0)
	elif sliding:
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, -1.25, delta * 16.0)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -1.05, delta * 16.0)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.6, delta * 12.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 0.6, delta * 12.0)
		_model.rotation.x = lerpf(_model.rotation.x, -0.28, delta * 12.0)
	else:
		_run_phase += delta * _speed * 1.35
		var swing := sin(_run_phase) * 0.75
		_leg_l.rotation.x = swing
		_leg_r.rotation.x = -swing
		_arm_l.rotation.x = -swing * 0.8
		_arm_r.rotation.x = swing * 0.8
		_model.rotation.x = lerpf(_model.rotation.x, 0.12, delta * 8.0)
		# الجلابية تتطاير قليلاً مع الجري.
		if _skirt:
			_skirt.rotation.x = sin(_run_phase) * 0.06


# ---------- بناء شخصية عثمان من primitives (لا أصول خارجية) ----------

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


func _build_model() -> void:
	var white := Color.html("#F5F1E6") # جلابية بيضاء
	var skin := Color.html("#8D5A3B") # بشرة بنية دافئة
	var leather := Color.html("#7A4B2A") # مركوب جلدي بني
	var olive := Color.html("#5E7B3A") # حقيبة خضراء زيتية
	var dark := Color.html("#2B2B2B")

	_model = Node3D.new()
	_model.name = "Model"
	_model.scale = Vector3(0.88, 0.88, 0.88)
	add_child(_model)

	# الجلابية: تنورة واسعة (أسطوانة) + جذع.
	_skirt = _cyl(_model, 0.27, 0.37, 0.8, Vector3(0, 0.75, 0), white)
	_torso = _box(_model, Vector3(0.5, 0.5, 0.3), Vector3(0, 1.3, 0), white)
	# أزرار صغيرة على الصدر.
	for i in range(3):
		_box(_model, Vector3(0.05, 0.05, 0.02), Vector3(0, 1.42 - float(i) * 0.1, 0.16), dark)
	# حزام خصر خفيف بلون رملي.
	_box(_model, Vector3(0.52, 0.06, 0.32), Vector3(0, 1.06, 0), Color.html("#D9B77E"))

	# الرجلان (محاور عند الورك y=0.78).
	_leg_l = Node3D.new()
	_leg_l.position = Vector3(-0.13, 0.78, 0)
	_model.add_child(_leg_l)
	_box(_leg_l, Vector3(0.15, 0.7, 0.15), Vector3(0, -0.35, 0), white)
	_box(_leg_l, Vector3(0.16, 0.08, 0.3), Vector3(0, -0.72, 0.05), leather) # مركوب
	_leg_r = Node3D.new()
	_leg_r.position = Vector3(0.13, 0.78, 0)
	_model.add_child(_leg_r)
	_box(_leg_r, Vector3(0.15, 0.7, 0.15), Vector3(0, -0.35, 0), white)
	_box(_leg_r, Vector3(0.16, 0.08, 0.3), Vector3(0, -0.72, 0.05), leather)

	# الذراعان (محاور عند الكتف y=1.48).
	_arm_l = Node3D.new()
	_arm_l.position = Vector3(-0.31, 1.48, 0)
	_model.add_child(_arm_l)
	_box(_arm_l, Vector3(0.12, 0.55, 0.12), Vector3(0, -0.27, 0), white)
	_box(_arm_l, Vector3(0.11, 0.12, 0.11), Vector3(0, -0.6, 0), skin)
	_arm_r = Node3D.new()
	_arm_r.position = Vector3(0.31, 1.48, 0)
	_model.add_child(_arm_r)
	_box(_arm_r, Vector3(0.12, 0.55, 0.12), Vector3(0, -0.27, 0), white)
	_box(_arm_r, Vector3(0.11, 0.12, 0.11), Vector3(0, -0.6, 0), skin)

	# الرأس + العمة البيضاء الملفوفة.
	_head = Node3D.new()
	_head.position = Vector3(0, 1.68, 0)
	_model.add_child(_head)
	_sphere(_head, 0.16, Vector3.ZERO, skin)
	_cyl(_head, 0.17, 0.18, 0.13, Vector3(0, 0.1, 0), white) # لفات العمة
	_sphere(_head, 0.12, Vector3(0, 0.17, 0), white) # قمة العمة
	# لحية خفيفة.
	_box(_head, Vector3(0.14, 0.06, 0.03), Vector3(0, -0.1, 0.14), dark)

	# حقيبة قماش صغيرة على الكتف + حزامها.
	_box(_model, Vector3(0.08, 0.28, 0.22), Vector3(0.3, 1.22, -0.16), olive)
	var strap := _box(_model, Vector3(0.05, 0.62, 0.02), Vector3(-0.05, 1.32, 0.17), olive)
	strap.rotation.z = 0.55
