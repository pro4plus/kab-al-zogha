class_name Chaser
extends Node3D
## الكارو الشاردة (المطارِد): عربة خشبية بعجلتين + حمار Quaternius (CC0)
## بحركة Gallop. تظهر عند أول تعثّر على بعد 6 م خلف اللاعب وتقترب
## إلى 2.5 م خلال ثانيتين؛ إن لم يصطدم اللاعب مجدداً خلال 5 ثوانٍ
## تبتعد وتختفي؛ وإن اصطدم مرة ثانية تنقضّ عليه وتنتهي الجولة.
##
## الإحداثيات: اللاعب عند z=0، والخلف هو +Z (العالم يتحرك نحو +Z).
## الكاميرا عند z=6.2، فالكارو عند z=2.5 تلوح أسفل الشاشة، وعند z=6
## تكون خلف مستوى الكاميرا (مخفية عملياً) — وهذا مقصود. الكارو تتبع
## اللاعب بإزاحة جانبية 1.0 م حتى يُرى الحمار بجانبه لا خلفه تماماً.

enum State { IDLE, APPROACHING, WAITING, RETREATING, CATCHING }

const START_Z := 6.0
const CLOSE_Z := 2.5
const APPROACH_TIME := 2.0
# إزاحة جانبية حتى لا يختبئ الحمار خلف اللاعب تماماً: يُرى بجانبه.
const SIDE_OFFSET := 1.0

var state: int = State.IDLE
var player_x := 0.0

var _t := 0.0
var _anim_player: AnimationPlayer
var _anim_name := ""
var _donkey: Node3D
var _wheels: Array[Node3D] = []
var _bob := 0.0


func _ready() -> void:
	_build()
	visible = false


func _build() -> void:
	var wood := Color.html("#8A6B3F")
	var wood2 := Color.html("#7A5A30")
	# الحمار أمام العربة (يواجه -Z، اتجاه الجري).
	_donkey = load("res://assets/models/donkey.tscn").instantiate()
	_donkey.name = "Donkey"
	_donkey.position = Vector3(0, 0, -1.0)
	add_child(_donkey)
	_anim_player = _donkey.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim_player != null:
		for n in _anim_player.get_animation_list():
			if n.to_lower().contains("gallop"):
				_anim_name = n
				break
		if _anim_name == "":
			_anim_name = _anim_player.get_animation_list()[0] if not _anim_player.get_animation_list().is_empty() else ""
	# العربة الخشبية.
	_box(self, Vector3(1.2, 0.12, 1.4), Vector3(0, 0.55, 0.7), wood)
	_box(self, Vector3(1.2, 0.5, 0.1), Vector3(0, 0.85, 1.35), wood2)
	_box(self, Vector3(0.1, 0.5, 1.4), Vector3(-0.6, 0.85, 0.7), wood2)
	_box(self, Vector3(0.1, 0.5, 1.4), Vector3(0.6, 0.85, 0.7), wood2)
	for x in [-0.45, 0.45]:
		var shaft := _cyl(self, 0.04, 0.04, 1.3, Vector3(x, 0.62, -0.15), wood)
		shaft.rotation.x = PI / 2.0 - 0.12
	for x in [-0.68, 0.68]:
		var w := _cyl(self, 0.45, 0.45, 0.1, Vector3(x, 0.45, 0.7), wood2)
		w.rotation.z = PI / 2.0
		_wheels.append(w)
	# حبل لجام يتطاير: قطعة قماش صغيرة فوق الحمار.
	_box(self, Vector3(0.5, 0.04, 0.9), Vector3(0, 1.25, -0.6), Color.html("#C0392B"))


func trigger() -> void:
	state = State.APPROACHING
	_t = 0.0
	position = Vector3(player_x, 0, START_Z)
	visible = true
	if _anim_player != null and _anim_name != "":
		_anim_player.play(_anim_name)


func retreat() -> void:
	if state == State.IDLE:
		return
	state = State.RETREATING
	_t = 0.0


func catch() -> void:
	state = State.CATCHING
	_t = 0.0


func reset_chaser() -> void:
	state = State.IDLE
	visible = false
	position = Vector3(0, 0, START_Z)
	if _anim_player != null:
		_anim_player.stop()


func get_anim_name() -> String:
	return _anim_name


func update_chaser(delta: float, px: float, world_speed: float) -> void:
	player_x = px
	var side_x := clampf(px + SIDE_OFFSET, -3.0, 3.0)
	match state:
		State.IDLE:
			return
		State.APPROACHING:
			_t += delta
			var u := clampf(_t / APPROACH_TIME, 0.0, 1.0)
			var e := 1.0 - pow(1.0 - u, 2.0) # easeOutQuad
			position.z = lerpf(START_Z, CLOSE_Z, e)
			position.x = lerpf(position.x, side_x, clampf(delta * 6.0, 0.0, 1.0))
			if u >= 1.0:
				state = State.WAITING
		State.WAITING:
			_bob += delta
			position.z = CLOSE_Z + sin(_bob * 9.0) * 0.08
			position.x = lerpf(position.x, side_x, clampf(delta * 4.0, 0.0, 1.0))
		State.RETREATING:
			_t += delta
			position.z += world_speed * 0.55 * delta + 2.0 * delta
			position.x = lerpf(position.x, side_x, clampf(delta * 2.0, 0.0, 1.0))
			if position.z > 10.0:
				state = State.IDLE
				visible = false
				if _anim_player != null:
					_anim_player.stop()
		State.CATCHING:
			_t += delta
			var u := clampf(_t / 0.4, 0.0, 1.0)
			position.z = lerpf(CLOSE_Z, 1.1, u)
			position.x = lerpf(position.x, px, clampf(delta * 10.0, 0.0, 1.0))
	# دوران العجلات مع الحركة.
	for w in _wheels:
		w.rotation.x += world_speed * delta / 0.45


# ---------- أدوات بناء ----------

func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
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
	mesh.radial_segments = 14
	mi.mesh = mesh
	mi.material_override = _mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi
