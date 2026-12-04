extends Node3D
## مقطع شارع بطول 30 م من حي العمارات — شارع 15، الخرطوم.
## إعادة بناء بيئية (2026-12-04) من الصور الحقيقية في references/street_1/:
##  التقاطع التجاري (محمد نجيب) ثم الهدوء التدريجي إلى الحي السكني.
##
## الواجهة العامة التي يستخدمها main.gd محفوظة كما هي تماماً:
##   LENGTH = 30.0 ، VARIANT_COUNT (كان 5، صار 8) ، setup(seg_index) ،
##   show_variant(v) ، variants ، pooling بلا إنشاء/حذف أثناء الجري.
##  ملاحظة (2026-12-04 15:45): main.gd أُعيد بناؤه بالتوازي (المرحلة 2:
##  عقبات/جنيهات/كارو) فصار initial_variants = [0,1,2,3,4,5] و
##  _next_variant يختار 0..7 — لم ألمس main.gd، بل طابقتُ ثابت
##  INITIAL_VARIANTS أدناه معه. الأشكال 0..4 أُعيد تعريفها: 0 بيوت طوب
##  بخزانات، 1 التقاطع التجاري، 2 صف أبراج، 3 تقاطع ست الشاي،
##  4 ورشة وبقالة (4 = المحلات كما كان، حتى يبقى اختبار --signshot
##  في main.gd يصوّر المحلات). الأشكال 5..7 (محطة وقود، شارع نيم،
##  ملعب) تصل إليها main.gd مباشرة (0..7) ويعيد show_variant
##  توجيهها عبر التدرّج (انظر _phase_variant): عند إعادة التدوير
##  يختار المقطع شكله من مجموعة تتبدل مع عدد مرات التدوير — تجاري
##  أول ~300 م ثم انتقالي ثم سكني. لا يلمس هذا main.gd ولا player.gd.
##  ملاحظة: main.gd لم يُمسّ إطلاقاً. سماء main.gd الباهتة (#7EC8E3)
##  وشمسه البيضاء لا تطابقان لوحة NOTES.md المشبعة (سماء #4A90C2،
##  إضاءة صباحية ذهبية)، فتُعاد ضبطهما وقت التشغيل من هنا فقط
##  (_retune_environment، مرة واحدة، بلا حفظ) — الملف main.gd نفسه
##  لم يتغير. إن أراد المالك نقل الضبط إلى main.gd لاحقاً فالقيم
##  موثقة في تلك الدالة.
##
## اللوحة من NOTES.md: سماء #4A90C2، طوب #A85B38، تراب #B5763F،
## بيج #C9B18C، خزانات #1E7FD1، نيم #4E7A3A، أحمر لافتات #C0392B،
## قرميد #B4552D، إسفلت #6E6E6E. لا ألوان باهتة، وخشونة (roughness)
## متفاوتة حسب الخامة لا موحّدة.
## اللافتات عربية حقيقية النوع بخط Cairo، بلا شعارات علامات تجارية
## (لا Zain ولا Toyota ولا أسماء محطات حقيقية).

const LENGTH := 30.0
const VARIANT_COUNT := 8

## ما يكتبه main.gd حرفياً (لا تغيّر هذه القوائم إلا مع تعديل main.gd).
const INITIAL_VARIANTS := [0, 1, 2, 3]
const CENTERS := [15.0, -15.0, -45.0, -75.0]

## أرقام الأشكال: 0 بيوت طوب بخزانات | 1 التقاطع التجاري | 2 صف أبراج |
## 3 تقاطع ست الشاي | 4 ورشة وبقالة | 5 محطة وقود | 6 شارع نيم | 7 ملعب ترابي.

var variants: Array[Node3D] = []
var _mats := {}
var _font: Font
var _rng: RandomNumberGenerator
var _seg_index := 0
var _recycles := 0
var _current_variant := 0
var _prev_z := 0.0

static var _env_retuned := false


func setup(seg_index: int) -> void:
	_seg_index = seg_index
	_rng = RandomNumberGenerator.new()
	_rng.seed = 9000 + seg_index * 131
	_font = load("res://assets/fonts/Cairo.ttf")
	_retune_environment()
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
				_build_intersection(n)
			2:
				_build_towers(n)
			3:
				_build_tea_crossroads(n)
			4:
				_build_shops(n)
			5:
				_build_gas_station(n)
			6:
				_build_neem_street(n)
			7:
				_build_playground(n)
	show_variant(0)


func _process(_delta: float) -> void:
	# تتبّع موضع المقطع لتمييز إعادة التدوير الحقيقية (قفزة ‎-120 م)
	# عن استدعاء show_variant المباشر (بداية جولة / لقطة اختبار).
	_prev_z = position.z


func show_variant(v: int) -> void:
	var target := clampi(v, 0, VARIANT_COUNT - 1)
	# إعادة ضبط بداية الجولة: main.gd يعيد المواضع إلى CENTERS ويطلب
	# الشكل الأولي لكل مقطع — هنا يُصفَّر عدّاد التدرّج ويُعرض المطلوب حرفياً.
	if _seg_index >= 0 and _seg_index < CENTERS.size():
		if position.z == CENTERS[_seg_index] and v == INITIAL_VARIANTS[_seg_index]:
			_recycles = 0
			_current_variant = target
			for i in range(variants.size()):
				variants[i].visible = (i == target)
			return
	# إعادة تدوير أثناء الجري: قفزة الموضع ‎-120 م (4 مقاطع × 30 م).
	if position.z - _prev_z < -100.0:
		_recycles += 1
		target = _phase_variant(v)
	_current_variant = target
	for i in range(variants.size()):
		variants[i].visible = (i == target)


## التدرّج التجاري ← السكني مع المسافة. كل مقطع يُعاد تدويره مرة كل
## 120 م تقريباً: الأولى تجارية (~30–120 م)، الثانية انتقالية
## (~210–360 م)، ومن الثالثة سكنية. تُتجنَّب إعادة الشكل نفسه على التوالي.
func _phase_variant(requested: int) -> int:
	var pool: Array[int]
	if _recycles <= 1:
		pool = [1, 2, 5] # تقاطع، أبراج، محطة وقود
	elif _recycles == 2:
		pool = [2, 5, 3, 4] # أبراج، وقود، ست شاي، محلات
	else:
		pool = [0, 3, 6, 7, 4] # بيوت، ست شاي، نيم، ملعب، محلات
	var pick: int = pool[_rng.randi_range(0, pool.size() - 1)]
	if pick == _current_variant:
		pick = pool[(pool.find(pick) + 1 + requested) % pool.size()]
	return pick


## إعادة ضبط إضاءة المشهد إلى لوحة NOTES.md المشبعة (سماء #4A90C2،
## شمس صباحية ذهبية قوية) — تعديل وقت التشغيل فقط، main.gd لم يُمسّ.
func _retune_environment() -> void:
	if _env_retuned:
		return
	_env_retuned = true
	var parent := get_parent()
	if parent == null:
		return
	for child in parent.get_children():
		if child is WorldEnvironment:
			var we := child as WorldEnvironment
			var env := we.environment
			if env == null:
				continue
			if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
				var sm := env.sky.sky_material as ProceduralSkyMaterial
				sm.sky_top_color = Color.html("#4A90C2")
				sm.sky_horizon_color = Color.html("#C4DEEC")
				sm.ground_bottom_color = Color.html("#B5763F")
				# أفق الأرض بلون السماء الشاحب نفسه (لا جدار رملي في الأفق —
				# كما في main.gd الأصلي: ground_horizon مثل لون الضباب).
				sm.ground_horizon_color = Color.html("#C4DEEC")
			env.fog_light_color = Color.html("#C4DEEC")
			env.ambient_light_energy = 0.75
		elif child is DirectionalLight3D:
			var sun := child as DirectionalLight3D
			sun.light_color = Color.html("#FFE7BE")
			sun.light_energy = 1.45
			sun.rotation_degrees = Vector3(-48, -28, 0)


# ---------- أدوات بناء ----------

func _mat(color: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(), rough, metal]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	_mats[key] = m
	return m


func _glow_mat(color: Color) -> StandardMaterial3D:
	var key := "glow|" + color.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 2.5
	_mats[key] = m
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rough := 0.9, metal := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = _mat(color, rough, metal)
	mi.position = pos
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, r_top: float, r_bottom: float, height: float, pos: Vector3, color: Color, rough := 0.9, metal := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bottom
	mesh.height = height
	mesh.radial_segments = 14
	mi.mesh = mesh
	mi.material_override = _mat(color, rough, metal)
	mi.position = pos
	parent.add_child(mi)
	return mi


func _sphere(parent: Node3D, radius: float, pos: Vector3, color: Color, rough := 0.9) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 14
	mesh.rings = 8
	mi.mesh = mesh
	mi.material_override = _mat(color, rough)
	mi.position = pos
	parent.add_child(mi)
	return mi


## سلك بين نقطتين (محور Z الطويل). مع sag اختياري بانحناء وسطي.
func _wire(parent: Node3D, a: Vector3, b: Vector3, sag := 0.0) -> void:
	if sag > 0.0:
		var mid := (a + b) * 0.5 + Vector3(0, -sag, 0)
		_wire(parent, a, mid)
		_wire(parent, mid, b)
		return
	var d := b - a
	var mi := _box(parent, Vector3(0.035, 0.035, d.length()), (a + b) * 0.5, Color.html("#1B1B1B"))
	mi.rotation.y = atan2(d.x, d.z)


## إنشاء نموذج جاهز من assets/models (نخلة، أشجار Kenney، سيارات...).
## المقاييس مضبوطة أصلاً داخل ملفات .tscn (انظر ASSETS.md).
func _inst(path: String, parent: Node3D, pos: Vector3, rot_y := 0.0, scl := 1.0) -> Node3D:
	var sc: PackedScene = load(path)
	if sc == null:
		return null
	var n := sc.instantiate() as Node3D
	if n == null:
		return null
	n.position = pos
	n.rotation.y = rot_y
	if scl != 1.0:
		n.scale = Vector3(scl, scl, scl)
	parent.add_child(n)
	return n


## لافتة عربية بخط Cairo. rot_y: ‏PI/2 للجهة اليسرى (تواجه الطريق)،
## -PI/2 للجهة اليمنى. نصوص حقيقية النوع فقط، بلا شعارات علامات تجارية.
func _sign(parent: Node3D, text: String, pos: Vector3, rot_y: float, board_w := 3.2, board_color := Color.html("#F5F1E6"), text_color := Color.html("#1F2A33")) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	_box(root, Vector3(board_w, 0.9, 0.1), Vector3.ZERO, board_color, 0.7)
	var l := Label3D.new()
	l.text = text
	l.font = _font
	l.font_size = 72
	l.pixel_size = 0.01
	l.width = int(board_w / 0.01)
	l.modulate = text_color
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = Vector3(0, 0, 0.08)
	l.shaded = false
	root.add_child(l)

# ---------- المباني ----------

## خزان مياه بلاستيكي أزرق #1E7FD1 — العلامة الأولى لسماء الحي.
func _water_tank(parent: Node3D, x: float, y: float, z: float) -> void:
	_cyl(parent, 0.5, 0.5, 0.95, Vector3(x, y, z), Color.html("#1E7FD1"), 0.55)
	_cyl(parent, 0.54, 0.54, 0.09, Vector3(x, y + 0.5, z), Color.html("#155A9E"), 0.55)
	_cyl(parent, 0.09, 0.09, 0.3, Vector3(x, y + 0.68, z), Color.html("#155A9E"), 0.55)


## بيت سكني 1–3 طوابق: جدران طوب/بيج، سطح مسطح بخزانات زرقاء،
## باب حديدي ملون، نوافذ مقوسة في الطابق الأرضي، سور حديقة اختياري.
## x: مركز المبنى (سالب = يسار، موجب = يمين)، z: مركزه على الشارع.
func _house(parent: Node3D, x: float, z: float, depth_x: float, floors: int, length_z: float, wall: Color, door_color: Color, tile_roof := false, tank_count := 2, garden := false) -> void:
	var h := float(floors) * 3.0
	var root := Node3D.new()
	parent.add_child(root)
	_box(root, Vector3(depth_x, h, length_z), Vector3(x, h / 2.0, z), wall, 0.95)
	_box(root, Vector3(depth_x + 0.3, 0.18, length_z + 0.3), Vector3(x, h + 0.09, z), Color.html("#8A7A5F"), 0.95)
	var ix := (x + depth_x / 2.0 + 0.04) if x < 0.0 else (x - depth_x / 2.0 - 0.04)
	var out := 1.0 if x < 0.0 else -1.0 # اتجاه الخروج نحو الطريق
	# الباب + عتبة.
	_box(root, Vector3(0.1, 2.0, 1.0), Vector3(ix, 1.0, z), door_color, 0.6, 0.25)
	_box(root, Vector3(0.7, 0.18, 1.4), Vector3(ix + out * 0.35, 0.27, z), Color.html("#C9B18C"), 0.95)
	# النوافذ على الوجه الداخلي، بقوس في الطابق الأرضي.
	var glass := Color.html("#2A4A6B")
	for f in range(floors):
		var wy := 1.75 + float(f) * 3.0
		for dz in [-length_z / 4.0, length_z / 4.0]:
			_box(root, Vector3(0.09, 1.0, 0.95), Vector3(ix, wy, z + dz), glass, 0.25, 0.15)
			if f == 0:
				var cap := _sphere(root, 0.48, Vector3(ix, wy + 0.5, z + dz), glass, 0.25)
				cap.scale = Vector3(0.25, 0.5, 1.0)
	# وحدة تكييف خارجية.
	if floors >= 2:
		_box(root, Vector3(0.3, 0.4, 0.6), Vector3(ix, h - 0.9, z - length_z / 4.0), Color.html("#E8E8E8"), 0.7)
	# سقف قرميد مائل (فلل).
	if tile_roof:
		var rc := Color.html("#B4552D")
		var s1 := _box(root, Vector3(depth_x * 0.62, 0.12, length_z + 0.5), Vector3(x - depth_x * 0.22, h + 0.75, z), rc, 0.85)
		s1.rotation.z = 0.55
		var s2 := _box(root, Vector3(depth_x * 0.62, 0.12, length_z + 0.5), Vector3(x + depth_x * 0.22, h + 0.75, z), rc, 0.85)
		s2.rotation.z = -0.55
	# الخزانات الزرقاء على السطح.
	for t in range(tank_count):
		var tz := z - length_z / 4.0 + float(t) * (length_z / 2.0)
		_water_tank(root, x, h + 0.65, tz)
	# سور حديقة قصير بفتحة عند الباب.
	if garden:
		var wx := (x + depth_x / 2.0 + 0.85) if x < 0.0 else (x - depth_x / 2.0 - 0.85)
		var seg_len := length_z * 0.4 - 0.7
		_box(root, Vector3(0.25, 0.9, seg_len), Vector3(wx, 0.63, z - 0.7 - seg_len / 2.0), Color.html("#C9B18C"), 0.95)
		_box(root, Vector3(0.25, 0.9, seg_len), Vector3(wx, 0.63, z + 0.7 + seg_len / 2.0), Color.html("#C9B18C"), 0.95)


## التوافق مع التوقيع القديم: _building(..., height, ...) ← طوابق ≈ height/3.
func _building(parent: Node3D, x: float, z: float, depth_x: float, height: float, length_z: float, color: Color, door_color: Color) -> void:
	_house(parent, x, z, depth_x, maxi(1, int(round(height / 3.0))), length_z, color, door_color, false, 1, false)


## برج خرساني 5–10 طوابق (واجهة التقاطع): شبكة شرفات ونوافذ متكررة،
## وحدات تكييف، أطباق ستالايت، محل في الطابق الأرضي.
func _tower(parent: Node3D, x: float, z: float, floors: int, depth_x: float, length_z: float, wall: Color) -> void:
	var h := float(floors) * 3.0
	var root := Node3D.new()
	parent.add_child(root)
	_box(root, Vector3(depth_x, h, length_z), Vector3(x, h / 2.0, z), wall, 0.95)
	var ix := (x + depth_x / 2.0 + 0.04) if x < 0.0 else (x - depth_x / 2.0 - 0.04)
	var dir := 1.0 if x < 0.0 else -1.0
	var glass := Color.html("#2A4A6B")
	var slab_col := Color.html("#B99B6B")
	var rail_col := Color.html("#EDE6D6")
	for f in range(floors):
		var fy := float(f) * 3.0
		_box(root, Vector3(0.09, 1.25, length_z * 0.74), Vector3(ix, fy + 1.75, z), glass, 0.25, 0.15)
		if f > 0:
			_box(root, Vector3(0.7, 0.16, length_z * 0.8), Vector3(ix + dir * 0.32, fy + 0.08, z), slab_col, 0.95)
			_box(root, Vector3(0.06, 0.5, length_z * 0.8), Vector3(ix + dir * 0.62, fy + 0.4, z), rail_col, 0.8)
		var az := z + length_z * 0.28 if f % 2 == 0 else z - length_z * 0.28
		_box(root, Vector3(0.28, 0.38, 0.55), Vector3(ix, fy + 2.45, az), Color.html("#E8E8E8"), 0.7)
		if f % 3 == 1:
			var dish := _sphere(root, 0.28, Vector3(ix, fy + 2.2, z - length_z * 0.3), Color.html("#F2F2F2"), 0.6)
			dish.scale = Vector3(0.3, 1.0, 1.0)
	# واجهة المحل في الطابق الأرضي + سقف + هوائي.
	_box(root, Vector3(0.1, 2.5, length_z * 0.7), Vector3(ix, 1.35, z), Color.html("#1F2A33"), 0.4, 0.2)
	_box(root, Vector3(depth_x + 0.3, 0.2, length_z + 0.3), Vector3(x, h + 0.1, z), Color.html("#8A7A5F"), 0.95)
	_water_tank(root, x, h + 0.75, z + length_z * 0.25)
	_cyl(root, 0.05, 0.07, 2.2, Vector3(x, h + 1.2, z - length_z * 0.25), Color.html("#3A3A3A"), 0.6, 0.4)


# ---------- نباتات وأشجار ----------

## نيم من الصفر: جذع متفرع + تاج مظلي كثيف مفلطح بأخضر متنوع.
func _neem(parent: Node3D, x: float, z: float, s := 1.0) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0.18, z)
	root.scale = Vector3(s, s, s)
	parent.add_child(root)
	var trunk := Color.html("#6B4A2F")
	_cyl(root, 0.16, 0.24, 2.6, Vector3(0, 1.3, 0), trunk, 1.0)
	var br := _cyl(root, 0.08, 0.12, 1.4, Vector3(0.5, 2.9, 0.2), trunk, 1.0)
	br.rotation.z = -0.6
	var br2 := _cyl(root, 0.08, 0.12, 1.2, Vector3(-0.45, 2.8, -0.2), trunk, 1.0)
	br2.rotation.z = 0.6
	var greens: Array[Color] = [Color.html("#4E7A3A"), Color.html("#5E8F45"), Color.html("#3E6B2E"), Color.html("#6FA04A")]
	var offs: Array[Vector3] = [Vector3(0, 3.6, 0), Vector3(1.3, 3.2, 0.4), Vector3(-1.25, 3.25, -0.3), Vector3(0.4, 3.3, -1.1), Vector3(-0.5, 3.2, 1.05), Vector3(0.1, 4.0, -0.2)]
	var rads: Array[float] = [1.9, 1.25, 1.2, 1.15, 1.1, 1.2]
	for i in range(offs.size()):
		var sp := _sphere(root, rads[i], offs[i], greens[i % greens.size()], 0.95)
		sp.scale = Vector3(1.0, 0.55, 1.0)


## نخلة جاهزة (Quaternius 5.4 م، أو Kenney الطويلة 4.1 م للتنويع).
func _palm(parent: Node3D, x: float, z: float, s := 1.0, tall := false) -> void:
	if tall:
		_inst("res://assets/models/tree_palm_tall.tscn", parent, Vector3(x, 0.18, z), _rng.randf() * TAU, s)
	else:
		_inst("res://assets/models/palm_tree.tscn", parent, Vector3(x, 0.18, z), _rng.randf() * TAU, s * 0.9)


## شجرة ظل Kenney (تنويع أخضر بين النيم).
func _kenney_tree(parent: Node3D, x: float, z: float, which := 0, s := 1.0) -> void:
	var paths := ["res://assets/models/tree_default.tscn", "res://assets/models/tree_detailed.tscn", "res://assets/models/tree_oak.tscn"]
	_inst(paths[clampi(which, 0, 2)], parent, Vector3(x, 0.18, z), _rng.randf() * TAU, s)


func _bush(parent: Node3D, x: float, z: float, s := 1.0) -> void:
	_inst("res://assets/models/plant_bush.tscn", parent, Vector3(x, 0.18, z), _rng.randf() * TAU, s)


func _rock(parent: Node3D, x: float, z: float) -> void:
	_inst("res://assets/models/rock_large_a.tscn" if _rng.randf() < 0.5 else "res://assets/models/rock_large_b.tscn", parent, Vector3(x, 0.18, z), _rng.randf() * TAU, 1.0)


# ---------- عناصر الشارع ----------

## زير فخاري على حامل أمام الباب.
func _zir(parent: Node3D, x: float, z: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0.18, z)
	parent.add_child(root)
	var clay := Color.html("#9A6B3F")
	var clay_dark := Color.html("#7A4B2A")
	_box(root, Vector3(0.7, 0.1, 0.7), Vector3(0, 0.05, 0), Color.html("#8A7A5F"), 1.0)
	_cyl(root, 0.2, 0.24, 0.28, Vector3(0, 0.24, 0), clay_dark, 1.0)
	_cyl(root, 0.26, 0.34, 0.55, Vector3(0, 0.65, 0), clay, 1.0)
	_cyl(root, 0.15, 0.2, 0.16, Vector3(0, 0.98, 0), clay, 1.0)
	_cyl(root, 0.2, 0.2, 0.06, Vector3(0, 1.08, 0), clay_dark, 1.0)
	_cyl(root, 0.06, 0.05, 0.09, Vector3(0.12, 1.14, 0), Color.html("#C8CCD0"), 0.3, 0.7)


## سيارة بيضاء مركونة (تويوتا الغالبة في الصور) — primitives بطلاء لامع.
func _car(parent: Node3D, x: float, z: float, rot_y: float, color: Color) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0, z)
	root.rotation.y = rot_y
	parent.add_child(root)
	_box(root, Vector3(1.7, 0.55, 3.6), Vector3(0, 0.55, 0), color, 0.35, 0.25)
	_box(root, Vector3(1.5, 0.5, 1.9), Vector3(0, 1.05, -0.2), Color.html("#33506B"), 0.2, 0.2)
	var wheel := Color.html("#1B1B1B")
	for wx in [-0.8, 0.8]:
		for wz in [-1.15, 1.15]:
			var w := _cyl(root, 0.32, 0.32, 0.2, Vector3(wx, 0.32, wz), wheel, 0.95)
			w.rotation.z = PI / 2.0


## سيارة Kenney جاهزة بألوانها (تاكسي أصفر، فان، شاحنة) — تنويع بجانب البيضاء.
## ملاحظة: جسم Kenney يشارك خريطة colormap مع الزجاج والأنوار (UV يغطي
## الخريطة كلها) فإعادة تلوينه أبيض نظيفاً غير ممكنة دون تشويه الزجاج؛
## لذلك البيضاء من primitives والتاكسي/الفان بألوانهما الأصلية.
func _kenney_car(parent: Node3D, scene_path: String, x: float, z: float, rot_y: float) -> void:
	_inst(scene_path, parent, Vector3(x, 0, z), rot_y, 1.0)


func _cat(parent: Node3D, x: float, z: float, color: Color) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0.18, z)
	parent.add_child(root)
	_box(root, Vector3(0.36, 0.18, 0.16), Vector3(0, 0.09, 0), color)
	_sphere(root, 0.09, Vector3(0, 0.2, 0.2), color)
	var tail := _box(root, Vector3(0.04, 0.04, 0.3), Vector3(0, 0.2, -0.28), color)
	tail.rotation.x = -0.6


## إشارة مرور: عمود + ذراع فوق الطريق + رأس بأضواء (الأحمر مضيء).
func _traffic_light(parent: Node3D, x: float, z: float, rot_y: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0.18, z)
	root.rotation.y = rot_y
	parent.add_child(root)
	var dark := Color.html("#2B2B2B")
	_cyl(root, 0.09, 0.11, 4.6, Vector3(0, 2.3, 0), dark, 0.6, 0.4)
	_box(root, Vector3(0.12, 0.12, 2.0), Vector3(0, 4.4, -0.9), dark, 0.6, 0.4)
	# الرأس يُدار عكس دوران الجذر حتى تواجه أضواؤه حركة المرور (+Z)
	# على الجهتين (يميناً كان أو يساراً).
	var head := Node3D.new()
	head.position = Vector3(0, 3.85, -1.8)
	head.rotation.y = -rot_y
	root.add_child(head)
	_box(head, Vector3(0.42, 1.05, 0.3), Vector3.ZERO, dark, 0.6, 0.4)
	var red := _sphere(head, 0.11, Vector3(0, 0.3, 0.18), Color.html("#FF2A1A"), 0.4)
	red.material_override = _glow_mat(Color.html("#FF2A1A"))
	_sphere(head, 0.11, Vector3(0, 0.0, 0.18), Color.html("#6B5510"), 0.4)
	_sphere(head, 0.11, Vector3(0, -0.3, 0.18), Color.html("#1F4020"), 0.4)


## عمود إنارة مزدوج الذراع (كما في صورة التقاطع الواسعة).
func _street_lamp(parent: Node3D, x: float, z: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0.18, z)
	parent.add_child(root)
	var grey := Color.html("#8A8A8A")
	_cyl(root, 0.07, 0.09, 6.0, Vector3(0, 3.0, 0), grey, 0.6, 0.4)
	for s in [-1.0, 1.0]:
		var arm := _box(root, Vector3(0.08, 0.08, 1.6), Vector3(0, 5.9, s * 0.75), grey, 0.6, 0.4)
		arm.rotation.x = -s * 0.18
		_box(root, Vector3(0.3, 0.12, 0.5), Vector3(0, 6.05, s * 1.5), Color.html("#F2F2F2"), 0.5)


## عمود كهرباء خشبي بذراعين وعوازل سوداء (الأسلاك في _build_base).
func _power_pole(parent: Node3D, x: float, z: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0.18, z)
	parent.add_child(root)
	var wood := Color.html("#7A5A38")
	_cyl(root, 0.09, 0.12, 6.4, Vector3(0, 3.2, 0), wood, 1.0)
	_box(root, Vector3(1.7, 0.1, 0.1), Vector3(0, 5.9, 0), wood, 1.0)
	_box(root, Vector3(1.3, 0.1, 0.1), Vector3(0, 5.3, 0), wood, 1.0)
	for dx in [-0.7, 0.0, 0.7]:
		_cyl(root, 0.06, 0.07, 0.14, Vector3(dx, 6.0, 0), Color.html("#1B1B1B"), 0.9)
	for dx in [-0.5, 0.5]:
		_cyl(root, 0.06, 0.07, 0.14, Vector3(dx, 5.4, 0), Color.html("#1B1B1B"), 0.9)


## كوم طوب + كوم رمل على طرف الطريق.
func _brick_pile(parent: Node3D, x: float, z: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0.18, z)
	parent.add_child(root)
	for i in range(4):
		_box(root, Vector3(0.55, 0.22, 0.28), Vector3(0, 0.11, -0.45 + float(i) * 0.3), Color.html("#A85B38"), 1.0)
	for i in range(3):
		_box(root, Vector3(0.55, 0.22, 0.28), Vector3(0, 0.33, -0.3 + float(i) * 0.3), Color.html("#96492C"), 1.0)


func _sand_pile(parent: Node3D, x: float, z: float) -> void:
	_cyl(parent, 0.08, 1.0, 0.8, Vector3(x, 0.58, z), Color.html("#B5763F"), 1.0)


## كرسي بلاستيكي (أخضر/أصفر كما في ركن ست الشاي).
func _chair(parent: Node3D, pos: Vector3, color: Color, rot_y: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	_box(root, Vector3(0.45, 0.05, 0.45), Vector3(0, 0.45, 0), color, 0.7)
	_box(root, Vector3(0.45, 0.5, 0.05), Vector3(0, 0.72, 0.2), color, 0.7)
	_box(root, Vector3(0.05, 0.45, 0.4), Vector3(-0.19, 0.22, 0), color, 0.7)
	_box(root, Vector3(0.05, 0.45, 0.4), Vector3(0.19, 0.22, 0), color, 0.7)


## ركن ست الشاي (صورة 10): عربة خضراء برفوف، ترامس زرقاء، أباريق
## ستانلس، أكواب صغيرة، صندوق خشبي أحمر، كراسٍ بلاستيكية، مظلة برتقالية.
func _tea_stall(parent: Node3D, x: float, z: float, rot_y: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0.18, z)
	root.rotation.y = rot_y
	parent.add_child(root)
	var green := Color.html("#2E8B57")
	var steel := Color.html("#C8CCD0")
	_box(root, Vector3(1.3, 0.75, 0.8), Vector3(0, 0.45, 0), green, 0.6, 0.2)
	_box(root, Vector3(1.4, 0.06, 0.9), Vector3(0, 0.86, 0), Color.html("#267A4C"), 0.6, 0.2)
	for px in [-0.6, 0.6]:
		for pz in [-0.35, 0.35]:
			_cyl(root, 0.03, 0.03, 0.9, Vector3(px, 1.3, pz), green, 0.6, 0.2)
	_box(root, Vector3(1.35, 0.05, 0.85), Vector3(0, 1.75, 0), green, 0.6, 0.2)
	for i in range(3):
		_cyl(root, 0.09, 0.1, 0.38, Vector3(-0.4 + float(i) * 0.4, 1.97, -0.1), Color.html("#5FA8D3"), 0.5)
		_cyl(root, 0.1, 0.1, 0.05, Vector3(-0.4 + float(i) * 0.4, 2.18, -0.1), Color.html("#3E7CB1"), 0.5)
	_cyl(root, 0.11, 0.13, 0.22, Vector3(0.35, 1.0, 0.15), steel, 0.3, 0.7)
	_cyl(root, 0.1, 0.12, 0.2, Vector3(0.1, 0.99, 0.2), steel, 0.3, 0.7)
	for i in range(3):
		_cyl(root, 0.035, 0.03, 0.09, Vector3(-0.35 + float(i) * 0.12, 0.94, 0.22), Color.html("#F5F1E6"), 0.4)
	_box(root, Vector3(1.1, 0.55, 0.65), Vector3(0, 0.28, 1.0), Color.html("#8A4A2F"), 0.9)
	_cyl(root, 0.16, 0.16, 0.04, Vector3(-0.25, 0.58, 1.0), steel, 0.3, 0.7)
	_cyl(root, 0.16, 0.16, 0.04, Vector3(0.25, 0.58, 1.0), steel, 0.3, 0.7)
	_chair(root, Vector3(-1.6, 0, 0.8), Color.html("#2E8B57"), 0.6)
	_chair(root, Vector3(1.7, 0, -0.6), Color.html("#F2C230"), -0.8)
	_chair(root, Vector3(-1.5, 0, -1.0), Color.html("#2E8B57"), 2.6)
	for px in [-1.3, 1.3]:
		for pz in [-1.3, 1.3]:
			_cyl(root, 0.04, 0.04, 2.3, Vector3(px, 1.15, pz), Color.html("#8A7A5F"), 0.9)
	_box(root, Vector3(2.9, 0.06, 2.9), Vector3(0, 2.35, 0), Color.html("#F2A541"), 0.9)


## كشك أحمر معدني «كشك» يبيع كرات ولعباً وحلويات (صورة 07).
## الفتحة على الوجه المحلي -Z: rot_y=-PI/2 للجهة اليسرى، +PI/2 لليمنى.
func _kiosk(parent: Node3D, x: float, z: float, rot_y: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0.18, z)
	root.rotation.y = rot_y
	parent.add_child(root)
	var red := Color.html("#A33327")
	_box(root, Vector3(1.9, 2.3, 1.7), Vector3(0, 1.15, 0), red, 0.6, 0.2)
	var roof := _box(root, Vector3(2.2, 0.1, 2.0), Vector3(0, 2.45, 0), Color.html("#7A2820"), 0.7)
	roof.rotation.x = 0.12
	_box(root, Vector3(1.2, 0.9, 0.08), Vector3(0, 1.5, -0.86), Color.html("#1F2A33"), 0.4)
	_box(root, Vector3(1.6, 0.08, 0.4), Vector3(0, 1.0, -0.95), Color.html("#8A7A5F"), 0.9)
	var ball_cols: Array[Color] = [Color.html("#C0392B"), Color.html("#F2C230"), Color.html("#1E7FD1"), Color.html("#2E8B57"), Color.html("#F5F1E6")]
	for i in range(5):
		_sphere(root, 0.11, Vector3(-0.7 + float(i) * 0.35, 2.0, 0.88), ball_cols[i], 0.5)
	_box(root, Vector3(0.6, 0.45, 0.6), Vector3(1.35, 0.22, 0.3), Color.html("#8A6B3F"), 0.9)
	_sphere(root, 0.1, Vector3(1.35, 0.5, 0.3), Color.html("#F28C28"), 0.6)

# ---------- القاعدة المشتركة لكل المقاطع ----------

func _build_base() -> void:
	# الأسفلت والرصيفان وأكتاف ترابية.
	_box(self, Vector3(11.0, 0.1, LENGTH), Vector3(0, -0.05, 0), Color.html("#6E6E6E"), 1.0)
	_box(self, Vector3(2.2, 0.18, LENGTH), Vector3(-6.6, 0.09, 0), Color.html("#C9B18C"), 1.0)
	_box(self, Vector3(2.2, 0.18, LENGTH), Vector3(6.6, 0.09, 0), Color.html("#C9B18C"), 1.0)
	_box(self, Vector3(2.4, 0.12, LENGTH), Vector3(-8.9, 0.02, 0), Color.html("#B5763F"), 1.0)
	_box(self, Vector3(2.4, 0.12, LENGTH), Vector3(8.9, 0.02, 0), Color.html("#B5763F"), 1.0)
	# بقع إسفلت متآكل + غبار على حافتي الطريق.
	_box(self, Vector3(3.0, 0.02, 4.0), Vector3(-2.5, 0.01, -6.0), Color.html("#5A5A5A"), 1.0)
	_box(self, Vector3(2.5, 0.02, 3.0), Vector3(2.0, 0.01, 8.0), Color.html("#5A5A5A"), 1.0)
	_box(self, Vector3(0.5, 0.02, LENGTH), Vector3(-5.3, 0.01, 0), Color.html("#B5763F"), 1.0)
	_box(self, Vector3(0.5, 0.02, LENGTH), Vector3(5.3, 0.01, 0), Color.html("#B5763F"), 1.0)
	# خط الوسط المتقطع وخطا المسارين.
	for z in range(-14, 15, 4):
		_box(self, Vector3(0.15, 0.02, 1.6), Vector3(0, 0.01, z), Color.html("#E8D44D"), 0.9)
	_box(self, Vector3(0.08, 0.02, LENGTH), Vector3(-1.1, 0.01, 0), Color.html("#E8E8E8"), 0.9)
	_box(self, Vector3(0.08, 0.02, LENGTH), Vector3(1.1, 0.01, 0), Color.html("#E8E8E8"), 0.9)
	# أعمدة كهرباء خشبية على الجهتين.
	for z in [-10.0, 8.0]:
		_power_pole(self, -5.9, z)
		_power_pole(self, 5.9, z)
	# أسلاك طولية على العوازل فقط — الأسلاك العابرة القطرية حُذفت
	# (كانت ترسم X سوداء ضخمة في السماء في اللقطات).
	for sx in [-5.9, 5.9]:
		for dx in [-0.7, 0.0, 0.7]:
			_box(self, Vector3(0.025, 0.025, LENGTH), Vector3(sx + dx, 6.33, 0), Color.html("#1B1B1B"))
		for dx in [-0.5, 0.5]:
			_box(self, Vector3(0.025, 0.025, LENGTH), Vector3(sx + dx, 5.73, 0), Color.html("#1B1B1B"))
	# عمود إنارة + الأفق الخلفي.
	_street_lamp(self, -6.2, 2.0)
	_build_skyline()


## أفق خلفي: أبراج بعيدة باهتة + مبانٍ متوسطة + مئذنة، حتى لا ينتهي
## العالم عند جدار. تتحرك مع المقطع (عامة بما يكفي فلا يظهر التكرار).
func _build_skyline() -> void:
	var pale: Array[Color] = [Color.html("#9DB8C4"), Color.html("#C9B18C"), Color.html("#B8A88F"), Color.html("#A8BCC8")]
	var i := 0
	for side in [-1.0, 1.0]:
		for k in range(3):
			var h := 12.0 + float((i * 7 + k * 5) % 14)
			var w := 6.0 + float((i + k) % 3) * 2.0
			var x: float = side * (26.0 + float(k) * 5.0)
			var z := -12.0 + float(k) * 11.0 + float(i % 2) * 3.0
			_box(self, Vector3(w, h, w), Vector3(x, h / 2.0, z), pale[(i + k) % pale.size()], 1.0)
			i += 1
		_box(self, Vector3(5.0, 7.0, 8.0), Vector3(side * 17.5, 3.5, -6.0 + side * 4.0), Color.html("#C9B18C"), 1.0)
	var mx := -30.0 if _seg_index % 2 == 0 else 30.0
	_cyl(self, 0.5, 0.7, 18.0, Vector3(mx, 9.0, -8.0), Color.html("#EDE6D6"), 1.0)
	_sphere(self, 0.9, Vector3(mx, 18.4, -8.0), Color.html("#4E7A3A"), 0.9)
	_cyl(self, 0.05, 0.05, 1.6, Vector3(mx, 19.4, -8.0), Color.html("#3A3A3A"), 0.9)
	# برجان يؤطران نقطة التلاشي آخر الشارع (فوق الأسطح المنخفضة).
	_box(self, Vector3(8.0, 22.0, 8.0), Vector3(-14.0, 11.0, -14.0), Color.html("#A8BCC8"), 1.0)
	_box(self, Vector3(7.0, 18.0, 7.0), Vector3(15.0, 9.0, -14.0), Color.html("#B8A88F"), 1.0)


# ---------- الأشكال الثمانية ----------

## 0 — صف بيوت طوب بخزانات زرقاء (قلب الحي السكني).
func _build_houses(v: Node3D) -> void:
	var brick := Color.html("#A85B38")
	var sand := Color.html("#C9B18C")
	var cream := Color.html("#EDE6D6")
	_house(v, -9.5, -9.0, 5.0, 2, 7.0, brick, Color.html("#1F6F4A"), false, 2, true)
	_house(v, -9.5, 6.0, 5.0, 3, 7.0, sand, Color.html("#2F6DB5"), true, 3, false)
	_house(v, 9.5, -6.0, 5.0, 2, 7.0, cream, Color.html("#7A2E3A"), false, 2, true)
	_house(v, 9.5, 9.0, 5.0, 1, 6.0, brick, Color.html("#2E8B57"), false, 1, false)
	_neem(v, -7.6, -1.0, 1.0)
	_palm(v, 7.6, 11.0, 1.0, true)
	_zir(v, -6.9, 1.5)
	_zir(v, 6.9, -1.0)
	_brick_pile(v, -7.8, 12.5)
	_sand_pile(v, 7.8, -11.5)
	_car(v, -4.4, 3.0, 0.0, Color.html("#F2F2F2"))
	_kenney_car(v, "res://assets/models/car_taxi.tscn", 4.4, -2.0, PI)
	_bush(v, -7.5, 12.0, 1.2)
	_bush(v, 7.5, -12.0, 1.0)
	_sign(v, "بقالة", Vector3(6.9, 2.6, -6.0), -PI / 2.0, 2.2)
	_cat(v, -6.9, 12.0, Color.html("#C9A86A"))


## 1 — التقاطع التجاري (محمد نجيب): أبراج 8 و6 طوابق، شارع عابر،
## إشارتا مرور، محلات طابق أرضي بلافتات كبيرة.
func _build_intersection(v: Node3D) -> void:
	_box(v, Vector3(30.0, 0.04, 9.0), Vector3(0, 0.21, 0), Color.html("#6E6E6E"), 1.0)
	for sx in [-5.5, 5.5]:
		for i in range(8):
			_box(v, Vector3(0.55, 0.02, 3.0), Vector3(-3.85 + float(i) * 1.1, 0.24, sx), Color.html("#F2F2F2"), 0.9)
	_tower(v, -10.5, -7.0, 8, 6.0, 10.0, Color.html("#96703F"))
	_tower(v, 10.5, 7.0, 6, 6.0, 10.0, Color.html("#C9B18C"))
	_house(v, 9.5, -9.0, 5.0, 3, 6.0, Color.html("#EDE6D6"), Color.html("#1F6F4A"), false, 1, false)
	_traffic_light(v, 5.2, -5.5, PI / 2.0)
	_traffic_light(v, -5.2, 5.5, -PI / 2.0)
	_street_lamp(v, 6.2, -11.0)
	_sign(v, "سوبر ماركت", Vector3(-7.4, 3.6, -7.0), PI / 2.0, 4.2, Color.html("#C0392B"), Color.html("#FFFFFF"))
	_sign(v, "حلويات", Vector3(7.4, 3.6, 9.0), -PI / 2.0, 3.0, Color.html("#C0392B"), Color.html("#FFFFFF"))
	_sign(v, "الصرف الآلي", Vector3(7.4, 3.6, 4.0), -PI / 2.0, 3.4, Color.html("#2E8B57"), Color.html("#FFFFFF"))
	_sign(v, "مخبز", Vector3(6.9, 3.4, -9.0), -PI / 2.0, 2.4)
	_palm(v, -7.6, 12.0, 1.0, false)
	_car(v, -4.4, 11.0, 0.0, Color.html("#F2F2F2"))
	_car(v, 4.4, -11.0, PI, Color.html("#F2F2F2"))
	_zir(v, 6.9, 11.5)


## 2 — صف أبراج: 3 أبراج (8 و6 و7 طوابق) بشرفات وتكييف وستالايت.
func _build_towers(v: Node3D) -> void:
	_tower(v, -10.5, -8.0, 8, 6.0, 9.0, Color.html("#96703F"))
	_tower(v, -10.5, 7.0, 6, 6.0, 9.0, Color.html("#C9B18C"))
	_tower(v, 10.5, 0.0, 7, 6.0, 12.0, Color.html("#B99B6B"))
	_sign(v, "بقالة العمارات", Vector3(-7.4, 3.6, -8.0), PI / 2.0, 3.6)
	_sign(v, "صيدلية النيل", Vector3(7.4, 3.6, 0.0), -PI / 2.0, 3.4, Color.html("#2E8B57"), Color.html("#FFFFFF"))
	_sign(v, "مكتبة", Vector3(-7.4, 3.6, 7.0), PI / 2.0, 2.2)
	_street_lamp(v, 6.2, -6.0)
	_palm(v, -7.6, 13.0, 1.0, true)
	_palm(v, 7.6, -12.0, 1.0, false)
	_car(v, -4.4, 2.0, 0.0, Color.html("#F2F2F2"))
	_kenney_car(v, "res://assets/models/car_van.tscn", 4.4, -6.0, PI)
	_bush(v, -7.5, 0.0, 1.1)
	_zir(v, 6.9, 10.0)


## 3 — تقاطع ست الشاي: ركن الشاي تحت ظل نيم، أزيار، بيوت منخفضة.
func _build_tea_crossroads(v: Node3D) -> void:
	_house(v, -10.0, -11.0, 5.0, 2, 6.0, Color.html("#C9B18C"), Color.html("#2F6DB5"), false, 2, false)
	_house(v, 10.0, 11.0, 5.0, 2, 6.0, Color.html("#A85B38"), Color.html("#1F6F4A"), false, 2, false)
	_tea_stall(v, 6.4, 2.0, -PI / 2.0)
	_neem(v, -7.6, 8.0, 1.15)
	_neem(v, 7.6, -6.0, 1.0)
	_zir(v, -6.8, -4.0)
	_zir(v, -6.8, -2.6)
	_zir(v, 6.8, -8.0)
	_cyl(v, 0.05, 0.05, 2.6, Vector3(6.9, 1.48, 2.0), Color.html("#3A3A3A"), 0.6, 0.4)
	_sign(v, "ست الشاي", Vector3(6.9, 2.9, 2.0), -PI / 2.0, 2.6)
	_bush(v, -7.5, 12.5, 1.2)
	_cat(v, 6.9, 8.0, Color.html("#8A8A8A"))


## 4 — ورشة وبقالة: محلات بلافتات ومظلات ملونة + كشك أحمر.
func _build_shops(v: Node3D) -> void:
	_house(v, -9.5, -8.0, 5.0, 2, 8.0, Color.html("#EDE6D6"), Color.html("#1F6F4A"), false, 1, false)
	_house(v, 9.5, -8.0, 5.0, 2, 8.0, Color.html("#C9B18C"), Color.html("#2F6DB5"), false, 1, false)
	_house(v, -9.5, 8.0, 5.0, 2, 8.0, Color.html("#A85B38"), Color.html("#2E8B57"), false, 2, false)
	_house(v, 9.5, 8.0, 5.0, 2, 8.0, Color.html("#EDE6D6"), Color.html("#7A2E3A"), false, 1, false)
	_box(v, Vector3(1.6, 0.08, 5.0), Vector3(-6.4, 2.9, -8.0), Color.html("#2E8B57"), 0.8)
	_box(v, Vector3(1.6, 0.08, 5.0), Vector3(6.4, 2.9, -8.0), Color.html("#2F6DB5"), 0.8)
	_box(v, Vector3(1.6, 0.08, 5.0), Vector3(-6.4, 2.9, 8.0), Color.html("#7B7D7D"), 0.8)
	_box(v, Vector3(1.6, 0.08, 5.0), Vector3(6.4, 2.9, 8.0), Color.html("#F28C28"), 0.8)
	_sign(v, "بقالة العمارات", Vector3(-6.9, 3.6, -8.0), PI / 2.0, 3.6)
	_sign(v, "صيدلية النيل", Vector3(6.9, 3.6, -8.0), -PI / 2.0, 3.4, Color.html("#2E8B57"), Color.html("#FFFFFF"))
	_sign(v, "ورشة", Vector3(-6.9, 3.6, 8.0), PI / 2.0, 2.2)
	_sign(v, "مطعم الفول", Vector3(6.9, 3.6, 8.0), -PI / 2.0, 3.0)
	_kiosk(v, -6.8, 12.5, -PI / 2.0)
	_box(v, Vector3(0.6, 0.5, 0.6), Vector3(-6.2, 0.43, -5.0), Color.html("#8A6B3F"), 0.9)
	_box(v, Vector3(0.6, 0.5, 0.6), Vector3(-6.2, 0.43, -4.2), Color.html("#8A6B3F"), 0.9)
	_sphere(v, 0.12, Vector3(-6.2, 0.75, -5.0), Color.html("#F28C28"), 0.6)
	_sphere(v, 0.12, Vector3(-6.2, 0.75, -4.2), Color.html("#2E8B57"), 0.6)
	_car(v, -4.4, 3.0, 0.0, Color.html("#F2F2F2"))
	_kenney_car(v, "res://assets/models/car_van.tscn", 4.4, -2.0, PI)
	_zir(v, -6.9, 12.0)
	_bush(v, 7.5, 12.0, 1.0)


## 5 — محطة وقود: مظلة حمراء بشريط أزرق، مضختان، مخاريط، برج مقابل.
func _build_gas_station(v: Node3D) -> void:
	var red := Color.html("#C0392B")
	_box(v, Vector3(8.0, 0.06, 20.0), Vector3(10.5, 0.21, 0), Color.html("#B8B0A0"), 1.0)
	_box(v, Vector3(9.0, 0.5, 13.0), Vector3(10.5, 5.1, 0), red, 0.6)
	_box(v, Vector3(9.1, 0.35, 13.1), Vector3(10.5, 4.75, 0), Color.html("#1E5AA8"), 0.6)
	for cx in [7.0, 14.0]:
		for cz in [-5.0, 5.0]:
			_cyl(v, 0.18, 0.2, 4.9, Vector3(cx, 2.69, cz), Color.html("#F2F2F2"), 0.6)
	for pz in [-2.0, 2.0]:
		_box(v, Vector3(0.8, 1.35, 0.55), Vector3(9.5, 0.92, pz), Color.html("#F2F2F2"), 0.5)
		_box(v, Vector3(0.84, 0.3, 0.59), Vector3(9.5, 1.72, pz), red, 0.5)
		_box(v, Vector3(0.1, 0.4, 0.4), Vector3(9.05, 1.25, pz), Color.html("#1F2A33"), 0.3)
	_sign(v, "محطة وقود", Vector3(5.95, 5.1, 0), -PI / 2.0, 6.0, red, Color.html("#FFFFFF"))
	_sign(v, "بنزين", Vector3(5.95, 4.35, -4.5), -PI / 2.0, 2.0)
	_inst("res://assets/models/traffic_cone.tscn", v, Vector3(6.6, 0.24, -6.5), 0.0, 1.0)
	_inst("res://assets/models/traffic_cone.tscn", v, Vector3(6.6, 0.24, 6.5), 0.0, 1.0)
	_tower(v, -10.5, -6.0, 6, 6.0, 10.0, Color.html("#C9B18C"))
	_house(v, -9.5, 9.0, 5.0, 2, 6.0, Color.html("#A85B38"), Color.html("#1F6F4A"), false, 2, false)
	_sign(v, "بقالة", Vector3(-7.4, 3.6, -6.0), PI / 2.0, 2.4)
	_palm(v, -7.6, 12.5, 1.0, false)
	_car(v, -4.4, 2.0, 0.0, Color.html("#F2F2F2"))
	_neem(v, 7.6, -11.0, 0.9)


## 6 — شارع نيم مظلل: نيم كثيف على الجهتين، بيوت متراجعة، أزيار.
func _build_neem_street(v: Node3D) -> void:
	_house(v, -11.0, -7.0, 5.0, 2, 7.0, Color.html("#C9B18C"), Color.html("#2E8B57"), false, 2, false)
	_house(v, 11.0, 7.0, 5.0, 2, 7.0, Color.html("#EDE6D6"), Color.html("#2F6DB5"), true, 2, false)
	for z in [-12.0, -4.0, 4.0, 12.0]:
		_neem(v, -7.6, z, 1.0 + _rng.randf() * 0.25)
		_neem(v, 7.6, z + 2.0 if z < 12.0 else -12.0, 0.95 + _rng.randf() * 0.25)
	_palm(v, -7.6, 0.0, 1.0, true)
	_bush(v, 7.5, -8.0, 1.2)
	_bush(v, -7.5, 8.0, 1.0)
	_zir(v, 6.9, -6.0)
	_zir(v, -6.9, -8.0)
	_cat(v, -6.9, 4.0, Color.html("#C9A86A"))
	_rock(v, 7.8, 12.5)


## 7 — ملعب ترابي: مرميان وكرة وسور طوب منخفض وبيوت على اليسار.
func _build_playground(v: Node3D) -> void:
	_house(v, -9.5, -8.0, 5.0, 2, 7.0, Color.html("#A85B38"), Color.html("#1F6F4A"), false, 2, true)
	_house(v, -9.5, 7.0, 5.0, 2, 7.0, Color.html("#EDE6D6"), Color.html("#7A2E3A"), false, 1, false)
	_box(v, Vector3(7.0, 0.06, 18.0), Vector3(8.6, 0.2, 0), Color.html("#C9A86A"), 1.0)
	for gz in [-7.0, 7.0]:
		var goal := Node3D.new()
		goal.position = Vector3(10.5, 0.18, gz)
		v.add_child(goal)
		_cyl(goal, 0.05, 0.05, 2.2, Vector3(-1.1, 1.1, 0), Color.html("#F5F1E6"), 0.6)
		_cyl(goal, 0.05, 0.05, 2.2, Vector3(1.1, 1.1, 0), Color.html("#F5F1E6"), 0.6)
		var bar := _cyl(goal, 0.05, 0.05, 2.2, Vector3(0, 2.2, 0), Color.html("#F5F1E6"), 0.6)
		bar.rotation.z = PI / 2.0
	_sphere(v, 0.22, Vector3(8.0, 0.45, 3.0), Color.html("#F5F1E6"), 0.6)
	_box(v, Vector3(0.25, 0.9, 18.0), Vector3(5.6, 0.63, 0), Color.html("#A85B38"), 0.95)
	_neem(v, -7.6, 12.0, 0.9)
	_palm(v, 7.6, -12.5, 1.0, false)
	_zir(v, -6.9, -1.0)
	_sand_pile(v, 7.8, 12.0)
	_bush(v, -7.5, 0.0, 1.0)
