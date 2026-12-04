extends Node3D
## مقطع شارع بطول 30 م من حي العمارات — شارع 15، الخرطوم.
## 5 أشكال مقاطع مبنية مسبقاً داخل كل مقطع (object pooling):
##  تُبنى مرة واحدة عند التشغيل، وأثناء الجري يُعاد تدوير المقطع بإظهار
##  شكل آخر فقط — لا إنشاء ولا حذف كائنات أثناء الجري.
## الألوان من الوثيقة: رملي #D9B77E، طوب #B5603C، سماء #7EC8E3،
## أخضر نيم #3E7C3A، برتقالي #F2A541.

const LENGTH := 30.0
const VARIANT_COUNT := 5

var variants: Array[Node3D] = []
var _mats := {}
var _font: Font
var _rng: RandomNumberGenerator


func setup(seg_index: int) -> void:
	_rng = RandomNumberGenerator.new()
	_rng.seed = 9000 + seg_index * 131
	_font = load("res://assets/fonts/Cairo.ttf")
	_build_base()
	for v in range(VARIANT_COUNT):
		var n := Node3D.new()
		n.name = "Variant%d" % v
		add_child(n)
		variants.append(n)
		match v:
			0:
				_build_houses(n)
			1:
				_build_tea_crossroads(n)
			2:
				_build_playground(n)
			3:
				_build_neem_street(n)
			4:
				_build_shops(n)
	show_variant(0)


func show_variant(v: int) -> void:
	for i in range(variants.size()):
		variants[i].visible = (i == v)


# ---------- أدوات بناء ----------

func _mat(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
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
	mesh.radial_segments = 14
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
	mesh.radial_segments = 14
	mesh.rings = 8
	mi.mesh = mesh
	mi.material_override = _mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi


## لافتة عربية بخط Cairo على لوحة بيضاء. rot_y: ‏PI/2 للجهة اليسرى (تواجه الطريق)،
## -PI/2 للجهة اليمنى. نصوص حقيقية النوع فقط، بلا شعارات علامات تجارية.
func _sign(parent: Node3D, text: String, pos: Vector3, rot_y: float, board_w := 3.2) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	_box(root, Vector3(board_w, 0.9, 0.1), Vector3.ZERO, Color.html("#F5F1E6"))
	var l := Label3D.new()
	l.text = text
	l.font = _font
	l.font_size = 72
	l.pixel_size = 0.01
	l.width = int(board_w / 0.01)
	l.modulate = Color.html("#1F2A33")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = Vector3(0, 0, 0.08)
	l.shaded = false
	root.add_child(l)


## مبنى: x مركز المبنى، depth_x عمقه عن الطريق، length_z طوله على الشارع.
func _building(parent: Node3D, x: float, z: float, depth_x: float, height: float, length_z: float, color: Color, door_color: Color) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	_box(root, Vector3(depth_x, height, length_z), Vector3(x, height / 2.0, z), color)
	_box(root, Vector3(depth_x + 0.3, 0.15, length_z + 0.3), Vector3(x, height + 0.07, z), Color.html("#8A7A5F"))
	# الباب على الوجه الداخلي المواجه للطريق.
	var inner_x := x + depth_x / 2.0 + 0.03 if x < 0.0 else x - depth_x / 2.0 - 0.03
	_box(root, Vector3(0.08, 1.9, 0.95), Vector3(inner_x, 0.95, z), door_color)
	# نوافذ على الوجه الداخلي.
	var glass := Color.html("#2A4A6B")
	for dz in [-length_z / 4.0, length_z / 4.0]:
		_box(root, Vector3(0.08, 0.9, 0.85), Vector3(inner_x, height * 0.62, z + dz), glass)
	# خزان مياه على السطح أحياناً.
	if _rng.randf() < 0.6:
		var tank_color := Color.html("#E8E8E8") if _rng.randf() < 0.5 else Color.html("#3E7CB1")
		_cyl(root, 0.5, 0.5, 0.9, Vector3(x, height + 0.6, z + length_z / 4.0), tank_color)
		_cyl(root, 0.55, 0.55, 0.08, Vector3(x, height + 1.08, z + length_z / 4.0), Color.html("#2B2B2B"))


func _neem(parent: Node3D, x: float, z: float, s := 1.0) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0.18, z)
	root.scale = Vector3(s, s, s)
	parent.add_child(root)
	_cyl(root, 0.14, 0.2, 2.4, Vector3(0, 1.2, 0), Color.html("#6B4A2F"))
	var green := Color.html("#3E7C3A")
	var green2 := Color.html("#2F6B2E")
	_sphere(root, 1.3, Vector3(0, 2.9, 0), green)
	_sphere(root, 0.9, Vector3(0.8, 2.4, 0.3), green2)
	_sphere(root, 0.85, Vector3(-0.7, 2.5, -0.3), green)


func _zir(parent: Node3D, x: float, z: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0.18, z)
	parent.add_child(root)
	_cyl(root, 0.32, 0.22, 0.85, Vector3(0, 0.42, 0), Color.html("#9A6B3F"))
	_cyl(root, 0.36, 0.36, 0.08, Vector3(0, 0.86, 0), Color.html("#7A4B2A"))
	_box(root, Vector3(0.7, 0.12, 0.7), Vector3(0, 0.06, 0), Color.html("#8A7A5F"))


func _car(parent: Node3D, x: float, z: float, rot_y: float, color: Color) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0, z)
	root.rotation.y = rot_y
	parent.add_child(root)
	_box(root, Vector3(1.7, 0.55, 3.6), Vector3(0, 0.55, 0), color)
	_box(root, Vector3(1.5, 0.5, 1.9), Vector3(0, 1.05, -0.2), Color.html("#33506B"))
	var wheel := Color.html("#1B1B1B")
	for wx in [-0.8, 0.8]:
		for wz in [-1.15, 1.15]:
			var w := _cyl(root, 0.32, 0.32, 0.2, Vector3(wx, 0.32, wz), wheel)
			w.rotation.z = PI / 2.0


func _cat(parent: Node3D, x: float, z: float, color: Color) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0.18, z)
	parent.add_child(root)
	_box(root, Vector3(0.36, 0.18, 0.16), Vector3(0, 0.09, 0), color)
	_sphere(root, 0.09, Vector3(0, 0.2, 0.2), color)
	var tail := _box(root, Vector3(0.04, 0.04, 0.3), Vector3(0, 0.2, -0.28), color)
	tail.rotation.x = -0.6


# ---------- القاعدة المشتركة لكل المقاطع ----------

func _build_base() -> void:
	# الأسفلت والرصيفان.
	_box(self, Vector3(11.0, 0.1, LENGTH), Vector3(0, -0.05, 0), Color.html("#565656"))
	_box(self, Vector3(2.2, 0.18, LENGTH), Vector3(-6.6, 0.09, 0), Color.html("#D9B77E"))
	_box(self, Vector3(2.2, 0.18, LENGTH), Vector3(6.6, 0.09, 0), Color.html("#D9B77E"))
	# خط الوسط المتقطع وخطوط المسارات.
	for z in range(-14, 15, 4):
		_box(self, Vector3(0.15, 0.02, 1.6), Vector3(0, 0.01, z), Color.html("#E8D44D"))
	for x in [-1.1, 1.1]:
		for z in range(-13, 15, 3):
			_box(self, Vector3(0.08, 0.02, 1.2), Vector3(x, 0.01, z), Color.html("#E8E8E8"))
	# أعمدة كهرباء وأسلاك على الجهة اليمنى.
	var pole := Color.html("#3A3A3A")
	for z in [-10.0, 8.0]:
		_cyl(self, 0.09, 0.11, 5.2, Vector3(5.9, 2.6, z), pole)
		_box(self, Vector3(1.2, 0.08, 0.08), Vector3(5.9, 4.9, z), pole)
	_box(self, Vector3(0.03, 0.03, LENGTH), Vector3(5.9, 5.0, 0), Color.html("#1B1B1B"))
	_box(self, Vector3(11.8, 0.03, 0.03), Vector3(0, 5.0, 0), Color.html("#1B1B1B"))


# ---------- الأشكال الخمسة ----------

func _build_houses(v: Node3D) -> void:
	var brick := Color.html("#B5603C")
	var sand := Color.html("#D9B77E")
	var cream := Color.html("#EFE6D0")
	_building(v, -9.5, -9.0, 5.0, 3.6, 7.0, brick, Color.html("#1F6F4A"))
	_building(v, -9.5, 6.0, 5.0, 4.4, 7.0, sand, Color.html("#2F6DB5"))
	_building(v, 9.5, -6.0, 5.0, 3.8, 7.0, cream, Color.html("#C0392B"))
	_building(v, 9.5, 9.0, 5.0, 3.2, 6.0, brick, Color.html("#2E8B57"))
	_neem(v, -7.6, -1.0, 1.0)
	_neem(v, 7.6, 11.0, 0.9)
	_zir(v, -6.9, 1.5)
	_sign(v, "بقالة", Vector3(6.9, 2.6, -6.0), -PI / 2.0, 2.2)
	_cat(v, -6.9, 12.0, Color.html("#C9A86A"))


func _build_tea_crossroads(v: Node3D) -> void:
	# تقاطع مفتوح: مبنى واحد على كل جهة، وركن ست الشاي.
	_building(v, -10.0, -11.0, 5.0, 3.6, 6.0, Color.html("#D9B77E"), Color.html("#2F6DB5"))
	_building(v, 10.0, 11.0, 5.0, 3.4, 6.0, Color.html("#B5603C"), Color.html("#1F6F4A"))
	# أزيار ماء عند التقاطع.
	_zir(v, -6.8, -4.0)
	_zir(v, -6.8, -2.6)
	_zir(v, 6.8, -8.0)
	# ركن ست الشاي: طاولة وبراد وأكواب وكراسٍ وراكوبة.
	var stall := Node3D.new()
	stall.position = Vector3(6.4, 0.18, 2.0)
	v.add_child(stall)
	_box(stall, Vector3(1.0, 0.07, 0.6), Vector3(0, 0.72, 0), Color.html("#7A4B2A"))
	for lx in [-0.45, 0.45]:
		for lz in [-0.25, 0.25]:
			_box(stall, Vector3(0.06, 0.72, 0.06), Vector3(lx, 0.36, lz), Color.html("#5A3A22"))
	_cyl(stall, 0.09, 0.11, 0.18, Vector3(-0.2, 0.85, 0), Color.html("#2B2B2B"))
	for i in range(3):
		_cyl(stall, 0.04, 0.035, 0.07, Vector3(0.15 + float(i) * 0.12, 0.79, 0.1), Color.html("#F5F1E6"))
	_box(stall, Vector3(0.42, 0.45, 0.42), Vector3(-0.9, 0.22, 0.5), Color.html("#2F6DB5"))
	_box(stall, Vector3(0.42, 0.45, 0.42), Vector3(0.9, 0.22, -0.4), Color.html("#C0392B"))
	for px in [-1.1, 1.1]:
		for pz in [-1.1, 1.1]:
			_cyl(stall, 0.04, 0.04, 2.2, Vector3(px, 1.1, pz), Color.html("#8A7A5F"))
	_box(stall, Vector3(2.5, 0.06, 2.5), Vector3(0, 2.25, 0), Color.html("#F2A541"))
	_sign(v, "ست الشاي", Vector3(6.9, 2.9, 2.0), -PI / 2.0, 2.6)
	_neem(v, -7.6, 8.0, 1.1)
	_cat(v, 6.9, 8.0, Color.html("#8A8A8A"))


func _build_playground(v: Node3D) -> void:
	# ملعب ترابي على اليمين، وبيوت على اليسار.
	_building(v, -9.5, -8.0, 5.0, 3.6, 7.0, Color.html("#B5603C"), Color.html("#1F6F4A"))
	_building(v, -9.5, 7.0, 5.0, 4.0, 7.0, Color.html("#EFE6D0"), Color.html("#C0392B"))
	_box(v, Vector3(7.0, 0.06, 18.0), Vector3(8.6, 0.2, 0), Color.html("#C9A86A"))
	# مرمى كرة: قائمان وعارضة.
	var goal := Node3D.new()
	goal.position = Vector3(10.5, 0.18, -7.0)
	v.add_child(goal)
	_cyl(goal, 0.05, 0.05, 2.2, Vector3(-1.1, 1.1, 0), Color.html("#F5F1E6"))
	_cyl(goal, 0.05, 0.05, 2.2, Vector3(1.1, 1.1, 0), Color.html("#F5F1E6"))
	var bar := _cyl(goal, 0.05, 0.05, 2.2, Vector3(0, 2.2, 0), Color.html("#F5F1E6"))
	bar.rotation.z = PI / 2.0
	_sphere(v, 0.22, Vector3(8.0, 0.4, 3.0), Color.html("#F5F1E6"))
	# سور منخفض حول الملعب.
	_box(v, Vector3(0.25, 0.9, 18.0), Vector3(5.6, 0.63, 0), Color.html("#B5603C"))
	_neem(v, -7.6, 12.0, 0.9)
	_zir(v, -6.9, -1.0)


func _build_neem_street(v: Node3D) -> void:
	# شارع مظلل بأشجار نيم كثيفة، والمباني متراجعة.
	_building(v, -11.0, -7.0, 5.0, 3.4, 7.0, Color.html("#D9B77E"), Color.html("#2E8B57"))
	_building(v, 11.0, 7.0, 5.0, 3.8, 7.0, Color.html("#EFE6D0"), Color.html("#2F6DB5"))
	for z in [-12.0, -4.0, 4.0, 12.0]:
		_neem(v, -7.6, z, 1.0 + _rng.randf() * 0.25)
		_neem(v, 7.6, z + 2.0 if z < 12.0 else -12.0, 0.95 + _rng.randf() * 0.25)
	_zir(v, 6.9, -6.0)
	_cat(v, -6.9, 4.0, Color.html("#C9A86A"))


func _build_shops(v: Node3D) -> void:
	# ورشة وبقالة وصيدلية ومطعم فول — لافتات عربية حقيقية النوع.
	_building(v, -9.5, -8.0, 5.0, 4.2, 8.0, Color.html("#EFE6D0"), Color.html("#1F6F4A"))
	_building(v, 9.5, -8.0, 5.0, 4.2, 8.0, Color.html("#D9B77E"), Color.html("#2F6DB5"))
	_building(v, -9.5, 8.0, 5.0, 3.8, 8.0, Color.html("#B5603C"), Color.html("#2E8B57"))
	_building(v, 9.5, 8.0, 5.0, 3.8, 8.0, Color.html("#EFE6D0"), Color.html("#C0392B"))
	# مظلات المحلات.
	_box(v, Vector3(1.6, 0.08, 5.0), Vector3(-6.4, 2.9, -8.0), Color.html("#2E8B57"))
	_box(v, Vector3(1.6, 0.08, 5.0), Vector3(6.4, 2.9, -8.0), Color.html("#2F6DB5"))
	_box(v, Vector3(1.6, 0.08, 5.0), Vector3(-6.4, 2.9, 8.0), Color.html("#7B7D7D"))
	_box(v, Vector3(1.6, 0.08, 5.0), Vector3(6.4, 2.9, 8.0), Color.html("#F28C28"))
	# اللافتات.
	_sign(v, "بقالة العمارات", Vector3(-6.9, 3.6, -8.0), PI / 2.0, 3.6)
	_sign(v, "صيدلية النيل", Vector3(6.9, 3.6, -8.0), -PI / 2.0, 3.4)
	_sign(v, "ورشة", Vector3(-6.9, 3.6, 8.0), PI / 2.0, 2.2)
	_sign(v, "مطعم الفول", Vector3(6.9, 3.6, 8.0), -PI / 2.0, 3.0)
	# كراتين خضار أمام البقالة.
	_box(v, Vector3(0.6, 0.5, 0.6), Vector3(-6.2, 0.43, -5.0), Color.html("#8A6B3F"))
	_box(v, Vector3(0.6, 0.5, 0.6), Vector3(-6.2, 0.43, -4.2), Color.html("#8A6B3F"))
	_sphere(v, 0.12, Vector3(-6.2, 0.75, -5.0), Color.html("#F28C28"))
	_sphere(v, 0.12, Vector3(-6.2, 0.75, -4.2), Color.html("#2E8B57"))
	# سيارات مركونة بسيطة.
	_car(v, -4.4, 3.0, 0.0, Color.html("#E8E8E8"))
	_car(v, 4.4, -2.0, PI, Color.html("#2F6DB5"))
