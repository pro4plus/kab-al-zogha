class_name ObstacleFactory
extends RefCounted
## يبني نماذج العقبات والجنيهات من primitives + نماذج Kenney/Quaternius الجاهزة.
##
## ترميز الخطر (من SUBWAY-GAPS.md §1.6):
##   - المنخفضة (تُقفز): شريط علوي برتقالي/أحمر بخطوط بيضاء + مثلث تحذير.
##   - العالية (يُنزلق تحتها): حافة سفلية صفراء/سوداء مخططة — الجزء الذي
##     تمرّ تحته أصفر فاقع لا يُخطئ.
##   - العريضة (تُتفادى): ألوان المركبة الطبيعية + مصدّ أمامي أحمر/أبيض.
## كل عقبة تحمل meta: "kind" (0 منخفضة، 1 عالية، 2 عريضة)، و"dims"
## (Vector3: العرض، الارتفاع، العمق — صندوق الاصطدام الكامل قبل تصغير 8%)،
## و"moving" (سرعة إضافية نحو اللاعب، 0 للثابتة).
## كل عقبة تحمل أيضاً ابناً "Warn" (إشارة تحذير تطفو فوقها) وابناً
## "Shadow" (ظل أرضي داكن يساعد على قراءة المسافة).

const KIND_LOW := 0
const KIND_HIGH := 1
const KIND_WIDE := 2

# الحافة السفلية للعقبة العالية (من الوثيقة §3: 1.15 م).
const HIGH_BOTTOM := 1.15

const LOW_SUBTYPES: Array[String] = ["barrier", "bricks", "crates", "barrel", "tires"]
const HIGH_SUBTYPES: Array[String] = ["laundry", "sign", "branch"]
const WIDE_SUBTYPES: Array[String] = ["rickshaw", "van", "taxi", "truck", "cart", "kiosk"]

var _mats := {}
var _font: Font
var _car_scenes := {}
var _donkey_scene: PackedScene


func _init() -> void:
	_font = load("res://assets/fonts/Cairo.ttf")
	_car_scenes["van"] = load("res://assets/models/car_van.tscn")
	_car_scenes["taxi"] = load("res://assets/models/car_taxi.tscn")
	_car_scenes["truck"] = load("res://assets/models/car_truck.tscn")
	_donkey_scene = load("res://assets/models/donkey.tscn")


func kind_of(subtype: String) -> int:
	if LOW_SUBTYPES.has(subtype):
		return KIND_LOW
	if HIGH_SUBTYPES.has(subtype):
		return KIND_HIGH
	return KIND_WIDE


## صندوق الاصطدام الكامل (عرض، ارتفاع، عمق) قبل تصغير 8%.
## للعالية: الارتفاع هو كامل الارتفاع حتى القمة، لكن الاصطدام يستخدم
## [HIGH_BOTTOM, top] — انظر main.gd.
func dims_of(subtype: String) -> Vector3:
	match subtype:
		"barrier":
			return Vector3(1.7, 0.8, 0.6)
		"bricks":
			return Vector3(1.5, 0.7, 0.7)
		"crates":
			return Vector3(1.6, 0.9, 0.8)
		"barrel":
			return Vector3(0.8, 0.95, 0.8)
		"tires":
			return Vector3(1.0, 0.6, 0.7)
		"laundry":
			return Vector3(2.1, 2.2, 0.3)
		"sign":
			return Vector3(1.7, 2.1, 0.25)
		"branch":
			return Vector3(2.1, 2.6, 0.8)
		"rickshaw":
			return Vector3(1.9, 1.7, 2.6)
		"van":
			return Vector3(2.1, 1.9, 3.9)
		"taxi":
			return Vector3(2.1, 2.1, 3.9)
		"truck":
			return Vector3(2.1, 1.8, 4.1)
		"cart":
			return Vector3(1.4, 1.9, 3.2)
		"kiosk":
			return Vector3(2.0, 2.4, 3.0)
	return Vector3(1.5, 1.0, 1.0)


func build_obstacle(subtype: String, moving := false) -> Node3D:
	var root := Node3D.new()
	root.name = "Obs_" + subtype
	var dims := dims_of(subtype)
	root.set_meta("kind", kind_of(subtype))
	root.set_meta("dims", dims)
	root.set_meta("moving", moving)
	match subtype:
		"barrier":
			_build_barrier(root)
		"bricks":
			_build_bricks(root)
		"crates":
			_build_crates(root)
		"barrel":
			_build_barrel(root)
		"tires":
			_build_tires(root)
		"laundry":
			_build_laundry(root)
		"sign":
			_build_sign(root)
		"branch":
			_build_branch(root)
		"rickshaw":
			_build_rickshaw(root)
		"van", "taxi", "truck":
			_build_kenney_car(root, subtype)
		"cart":
			_build_cart(root)
		"kiosk":
			_build_kiosk(root)
	# ظل أرضي + إشارة تحذير (تُدار من main.gd).
	var shadow := MeshInstance3D.new()
	shadow.name = "Shadow"
	var plane := PlaneMesh.new()
	plane.size = Vector2(dims.x + 0.5, dims.z + 0.5)
	shadow.mesh = plane
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(0, 0, 0, 0.32)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow.material_override = sm
	shadow.position = Vector3(0, 0.02, 0)
	root.add_child(shadow)
	var warn := MeshInstance3D.new()
	warn.name = "Warn"
	var octa := SphereMesh.new()
	octa.radius = 0.16
	octa.height = 0.42
	octa.radial_segments = 6
	octa.rings = 3
	warn.mesh = octa
	warn.material_override = _mat(Color.html("#FF7A00"))
	warn.position = Vector3(0, dims.y + 0.75, 0)
	root.add_child(warn)
	return root


## جنيه سوداني: ورقة مطوية (لوحان بزاوية) بتصميم أصلي مستوحى من الجنيه،
## بلا أرقام تسلسلية ولا صور أشخاص. القيمة بلون مختلف + كلمة «جنيه».
func build_coin(value: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Coin_%d" % value
	var base: Color
	match value:
		5:
			base = Color.html("#F28C28") # برتقالي
		10:
			base = Color.html("#7D3C98") # بنفسجي
		_:
			base = Color.html("#2E8B57") # أخضر
	var cream := Color.html("#F5F1E6")
	# لوحا الورقة المطوية (زاوية 25° حول محور X).
	var top := _box(root, Vector3(0.55, 0.02, 0.16), Vector3(0, 0.035, -0.07), base)
	top.rotation.x = -0.42
	var bottom := _box(root, Vector3(0.55, 0.02, 0.16), Vector3(0, 0.035, 0.07), base)
	bottom.rotation.x = 0.42
	# شريط وسطي فاتح + دائرة زخرفية (بلا صورة شخص).
	_box(root, Vector3(0.55, 0.025, 0.05), Vector3(0, 0.075, 0), cream)
	var disc := _cyl(root, 0.07, 0.07, 0.03, Vector3(0, 0.075, 0), Color.html("#F1C40F"))
	disc.rotation.x = PI / 2.0
	# بلا Label3D «جنيه»: كل Label3D مرئي يضيف رسماً، والمجموع كان
	# يتجاوز حدّ محرك التوافق على الويب فيُسقط الرسم ثلاثي الأبعاد كاملاً.
	root.set_meta("value", value)
	return root


## شريط خطر برتقالي/أبيض على قمة عقبة منخفضة.
func _danger_bar(parent: Node3D, width: float, y: float) -> void:
	var bar := _box(parent, Vector3(width, 0.12, 0.08), Vector3(0, y, 0.28), Color.html("#E74C3C"))
	bar.name = "DangerBar"
	for i in range(4):
		var stripe := _box(parent, Vector3(width / 8.0, 0.13, 0.02),
			Vector3(-width / 2.0 + width * (float(i) * 2.0 + 1.0) / 8.0, y, 0.33),
			Color.html("#F5F1E6"))
		stripe.name = "Stripe"


## حافة صفراء/سوداء مخططة أسفل عقبة عالية (الجزء الذي تمرّ تحته).
func _under_bar(parent: Node3D, width: float, y: float) -> void:
	for i in range(6):
		var c := Color.html("#F1C40F") if i % 2 == 0 else Color.html("#1B1B1B")
		_box(parent, Vector3(width / 6.0, 0.14, 0.06),
			Vector3(-width / 2.0 + width * (float(i) + 0.5) / 6.0, y, 0.0), c)


func _build_barrier(root: Node3D) -> void:
	# حاجز خرساني بخطوط حمراء/بيضاء باهتة.
	_box(root, Vector3(1.7, 0.8, 0.6), Vector3(0, 0.4, 0), Color.html("#9A9A9A"))
	_box(root, Vector3(1.7, 0.14, 0.62), Vector3(0, 0.62, 0), Color.html("#C0392B"))
	_box(root, Vector3(1.7, 0.14, 0.62), Vector3(0, 0.30, 0), Color.html("#E8E8E8"))
	_danger_bar(root, 1.7, 0.86)


func _build_bricks(root: Node3D) -> void:
	# كومة طوب أحمر بغبار على السطح.
	var brick := Color.html("#B5603C")
	var brick2 := Color.html("#9E4F30")
	_box(root, Vector3(1.5, 0.24, 0.7), Vector3(0, 0.12, 0), brick)
	_box(root, Vector3(1.2, 0.24, 0.6), Vector3(0.05, 0.36, 0), brick2)
	_box(root, Vector3(0.8, 0.22, 0.5), Vector3(-0.05, 0.59, 0), brick)
	_box(root, Vector3(1.5, 0.05, 0.7), Vector3(0, 0.72, 0), Color.html("#D9C9A8")) # غبار
	_danger_bar(root, 1.5, 0.78)


func _build_crates(root: Node3D) -> void:
	# صناديق خضار خشبية فيها طماطم وليمون وبصل.
	var wood := Color.html("#8A6B3F")
	var wood2 := Color.html("#7A5A30")
	_box(root, Vector3(0.75, 0.45, 0.75), Vector3(-0.4, 0.225, 0), wood)
	_box(root, Vector3(0.75, 0.45, 0.75), Vector3(0.4, 0.225, 0), wood2)
	_box(root, Vector3(0.75, 0.42, 0.75), Vector3(0, 0.66, 0), wood)
	for i in range(3):
		_sphere(root, 0.09, Vector3(-0.55 + float(i) * 0.18, 0.92, -0.15), Color.html("#C0392B")) # طماطم
		_sphere(root, 0.08, Vector3(-0.2 + float(i) * 0.2, 0.92, 0.18), Color.html("#F1C40F")) # ليمون
	_danger_bar(root, 1.6, 0.98)


func _build_barrel(root: Node3D) -> void:
	# برميل معدني أزرق مبعوج قليلاً.
	var b := _cyl(root, 0.38, 0.36, 0.95, Vector3(0, 0.475, 0), Color.html("#2F6DB5"))
	b.scale = Vector3(1.0, 1.0, 0.92)
	_cyl(root, 0.39, 0.39, 0.06, Vector3(0, 0.75, 0), Color.html("#245A94"))
	_cyl(root, 0.39, 0.39, 0.06, Vector3(0, 0.25, 0), Color.html("#245A94"))
	_danger_bar(root, 0.8, 1.02)


func _build_tires(root: Node3D) -> void:
	# إطاران متراكبان.
	for y in [0.15, 0.45]:
		var t := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.22
		torus.outer_radius = 0.48
		torus.rings = 10
		torus.ring_segments = 16
		t.mesh = torus
		t.material_override = _mat(Color.html("#1B1B1B"))
		t.position = Vector3(0, y, 0)
		root.add_child(t)
		var hub := _cyl(root, 0.24, 0.24, 0.05, Vector3(0, y, 0), Color.html("#7B7D7D"))
		hub.rotation.x = 0.0
	_danger_bar(root, 1.0, 0.66)


func _build_laundry(root: Node3D) -> void:
	# حبل غسيل بين عمودين، ملابس ملوّنة تتدلى — الحافة السفلية 1.15 م.
	var pole := Color.html("#8A7A5F")
	_cyl(root, 0.05, 0.05, 2.2, Vector3(-1.0, 1.1, 0), pole)
	_cyl(root, 0.05, 0.05, 2.2, Vector3(1.0, 1.1, 0), pole)
	_box(root, Vector3(2.05, 0.03, 0.03), Vector3(0, 2.15, 0), Color.html("#3A3A3A")) # الحبل
	var cols := [Color.html("#C0392B"), Color.html("#2F6DB5"), Color.html("#F1C40F"), Color.html("#2E8B57")]
	for i in range(4):
		var x := -0.75 + float(i) * 0.5
		# قطعة قماش: من الحبل (2.15) حتى 1.15 م.
		_box(root, Vector3(0.42, 1.0, 0.03), Vector3(x, 1.65, 0), cols[i])
	_under_bar(root, 2.1, 1.12)


func _build_sign(root: Node3D) -> void:
	# لافتة محل متدلية («صيدلية») على عمود مائل — تمرّ تحتها بالانزلاق.
	var pole := _cyl(root, 0.06, 0.06, 2.4, Vector3(0.8, 1.2, 0), Color.html("#3A3A3A"))
	pole.rotation.z = 0.18
	_box(root, Vector3(1.6, 0.9, 0.08), Vector3(0, 1.65, 0), Color.html("#1F6F4A"))
	var l := Label3D.new()
	l.text = "صيدلية"
	l.font = _font
	l.font_size = 72
	l.pixel_size = 0.008
	l.modulate = Color.WHITE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = Vector3(0, 1.65, 0.06)
	l.shaded = false
	root.add_child(l)
	_under_bar(root, 1.6, 1.12)


func _build_branch(root: Node3D) -> void:
	# فرع نيم منخفض: جذع أفقي + تاج كثيف، الحافة السفلية 1.15 م.
	var br := _cyl(root, 0.16, 0.2, 2.4, Vector3(0, 1.9, 0), Color.html("#6B4A2F"))
	br.rotation.z = PI / 2.0
	var green := Color.html("#3E7C3A")
	var green2 := Color.html("#2F6B2E")
	_sphere(root, 0.85, Vector3(-0.6, 2.2, 0), green)
	_sphere(root, 0.8, Vector3(0.5, 2.25, 0.1), green2)
	_sphere(root, 0.7, Vector3(0, 2.5, -0.2), green)
	_sphere(root, 0.55, Vector3(-0.9, 1.6, 0.2), green2)
	_sphere(root, 0.55, Vector3(0.9, 1.6, -0.1), green)
	_under_bar(root, 2.1, 1.12)


func _build_rickshaw(root: Node3D) -> void:
	# ركشة واقفة صفراء/خضراء (من primitives — لا نموذج جاهز متاح).
	# جسم أصفر، مظلة خضراء، زجاج أمامي، 3 عجلات، مصدّ أحمر/أبيض.
	_box(root, Vector3(1.5, 0.7, 2.2), Vector3(0, 0.55, 0.1), Color.html("#F1C40F"))
	_box(root, Vector3(1.4, 0.55, 1.1), Vector3(0, 1.15, 0.55), Color.html("#2E8B57")) # المظلة الخلفية
	_box(root, Vector3(1.3, 0.5, 0.08), Vector3(0, 1.05, -1.0), Color.html("#AED6F1")) # زجاج أمامي
	_box(root, Vector3(1.4, 0.12, 2.3), Vector3(0, 1.5, 0.1), Color.html("#1F6F4A")) # سقف
	# مقعد + مقود.
	_box(root, Vector3(1.2, 0.25, 0.5), Vector3(0, 0.85, 0.5), Color.html("#7A4B2A"))
	_cyl(root, 0.03, 0.03, 0.5, Vector3(0, 1.0, -0.7), Color.html("#2B2B2B"))
	# عجلات: واحدة أمامية واثنتان خلفيتان.
	for pos in [Vector3(0, 0.32, -1.05), Vector3(-0.72, 0.32, 0.75), Vector3(0.72, 0.32, 0.75)]:
		var w := _cyl(root, 0.32, 0.32, 0.16, pos, Color.html("#1B1B1B"))
		w.rotation.z = PI / 2.0
	# مصدّ أمامي أحمر/أبيض (ترميز العريضة).
	for i in range(4):
		var c := Color.html("#C0392B") if i % 2 == 0 else Color.html("#F5F1E6")
		_box(root, Vector3(0.4, 0.18, 0.06), Vector3(-0.6 + float(i) * 0.4, 0.35, -1.18), c)
	# مصباحان.
	_sphere(root, 0.09, Vector3(-0.5, 0.75, -1.12), Color.html("#F9E79F"))
	_sphere(root, 0.09, Vector3(0.5, 0.75, -1.12), Color.html("#F9E79F"))


func _build_kenney_car(root: Node3D, subtype: String) -> void:
	# سيارة Kenney جاهزة (CC0) كعقبة عريضة؛ مصدّ أحمر/أبيض إضافي للترميز.
	var scene: PackedScene = _car_scenes[subtype]
	var car := scene.instantiate()
	car.name = "CarModel"
	root.add_child(car)
	var dims := dims_of(subtype)
	for i in range(4):
		var c := Color.html("#C0392B") if i % 2 == 0 else Color.html("#F5F1E6")
		_box(root, Vector3(0.5, 0.18, 0.06), Vector3(-0.75 + float(i) * 0.5, 0.4, -dims.z / 2.0 - 0.05), c)


func _build_cart(root: Node3D) -> void:
	# كارو بحمار: حمار Quaternius (CC0، مُجهَّز) + عربة خشبية بعجلتين.
	var donkey := _donkey_scene.instantiate()
	donkey.name = "Donkey"
	donkey.position = Vector3(0, 0, -1.0)
	root.add_child(donkey)
	_play_anim(donkey, "Idle")
	# العربة الخشبية خلف الحمار (+Z).
	var wood := Color.html("#8A6B3F")
	var wood2 := Color.html("#7A5A30")
	_box(root, Vector3(1.2, 0.12, 1.4), Vector3(0, 0.55, 0.7), wood) # أرضية العربة
	_box(root, Vector3(1.2, 0.5, 0.1), Vector3(0, 0.85, 1.35), wood2) # لوح خلفي
	_box(root, Vector3(0.1, 0.5, 1.4), Vector3(-0.6, 0.85, 0.7), wood2)
	_box(root, Vector3(0.1, 0.5, 1.4), Vector3(0.6, 0.85, 0.7), wood2)
	# مقبضان يصلان الحمار.
	for x in [-0.45, 0.45]:
		var shaft := _cyl(root, 0.04, 0.04, 1.3, Vector3(x, 0.62, -0.15), wood)
		shaft.rotation.x = PI / 2.0 - 0.12
	# عجلتان خشبيتان كبيرتان.
	for x in [-0.68, 0.68]:
		var w := _cyl(root, 0.45, 0.45, 0.1, Vector3(x, 0.45, 0.7), wood2)
		w.rotation.z = PI / 2.0
		var hub := _cyl(root, 0.1, 0.1, 0.12, Vector3(x, 0.45, 0.7), Color.html("#5A3A22"))
		hub.rotation.z = PI / 2.0
	# أكياس على العربة.
	_sphere(root, 0.28, Vector3(-0.25, 0.85, 0.6), Color.html("#D9C9A8"))
	_sphere(root, 0.26, Vector3(0.25, 0.85, 0.9), Color.html("#C9A86A"))


func _build_kiosk(root: Node3D) -> void:
	# كشك بقالة: 4 أعمدة + مظلة مائلة + طاولة + صناديق بضائع ملوّنة.
	var post := Color.html("#8A7A5F")
	for px in [-0.9, 0.9]:
		for pz in [-1.3, 1.3]:
			_cyl(root, 0.06, 0.06, 2.3, Vector3(px, 1.15, pz), post)
	var canopy := _box(root, Vector3(2.3, 0.08, 3.2), Vector3(0, 2.35, 0), Color.html("#F28C28"))
	canopy.rotation.x = 0.12
	_box(root, Vector3(1.7, 0.1, 2.4), Vector3(0, 0.85, 0), Color.html("#7A4B2A")) # طاولة
	for lx in [-0.75, 0.75]:
		for lz in [-1.0, 1.0]:
			_box(root, Vector3(0.08, 0.85, 0.08), Vector3(lx, 0.42, lz), Color.html("#5A3A22"))
	# بضائع ملوّنة على الطاولة.
	_box(root, Vector3(0.5, 0.3, 0.5), Vector3(-0.5, 1.05, -0.6), Color.html("#C0392B"))
	_box(root, Vector3(0.5, 0.3, 0.5), Vector3(0.5, 1.05, -0.6), Color.html("#2E8B57"))
	_box(root, Vector3(0.5, 0.3, 0.5), Vector3(0, 1.05, 0.5), Color.html("#F1C40F"))
	_sphere(root, 0.12, Vector3(-0.5, 1.28, -0.6), Color.html("#F28C28"))
	_sphere(root, 0.12, Vector3(0.5, 1.28, -0.6), Color.html("#2F6DB5"))
	# مصدّ تحذير أمامي.
	for i in range(4):
		var c := Color.html("#C0392B") if i % 2 == 0 else Color.html("#F5F1E6")
		_box(root, Vector3(0.5, 0.18, 0.06), Vector3(-0.75 + float(i) * 0.5, 0.4, -1.55), c)


# ---------- أدوات بناء ----------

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
	mesh.radial_segments = 12
	mesh.rings = 8
	mi.mesh = mesh
	mi.material_override = _mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi


## يشغّل أول حركة يطابق اسمها needle (غير حساس لحالة الأحرف) داخل نموذج
## مُجهَّز، ويعيد اسمها أو "" إن لم توجد.
func _play_anim(model_root: Node3D, needle: String) -> String:
	var ap := model_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		return ""
	for anim_name in ap.get_animation_list():
		if anim_name.to_lower().contains(needle.to_lower()):
			ap.play(anim_name)
			return anim_name
	return ""
