class_name Patterns
## مكتبة أنماط العقبات والجنيهات + فحص قابلية الحل (BFS) + محاكاة مونت كارلو.
##
## تنسيق النمط:
##   rows: مصفوفة صفوف، كل صف 3 خلايا (المسارات الثلاثة):
##     "." فارغ، "L" منخفضة (تُقفز)، "H" عالية (يُنزلق تحتها)،
##     "W" عريضة (تُتفادى بتغيير المسار)، "M" عريضة متحركة (ركشة قادمة).
##   coins: قائمة {dz, lane, y, v} — dz إزاحة بالمتر عن صف العقبة
##     (موجب = أقرب للاعب، يُصادف قبل العقبة)، y ارتفاع الجنيه،
##     v قيمته (1 أو 5 أو 10).
##   min: أقل مسافة (م) يظهر عندها النمط. diff: صعوبة 1-5.
##
## ضمان الحل (موثّق): فجوة الصفوف عند التوليد = clamp(السرعة×0.85، 8م، 22م)
## أي ≥ 0.85 ثانية بين صفين — أطول من القفز (0.62ث) والانزلاق (0.7ث) —
## فلا يتداخل إجراءان أبداً، ويكفي تغيير مسار واحد (0.12ث) بين صفين.
## بناءً على ذلك يصحّ فحص BFS المنفصل لكل صف: الانتقال من صف لآخر
## يسمح بتغيير مسار واحد، وكل خلية غير W/M قابلة للعبور (قفز/انزلاق/مرور).

const CELL_EMPTY := "."
const CELL_LOW := "L"
const CELL_HIGH := "H"
const CELL_WIDE := "W"
const CELL_MOVING := "M"

const PATTERNS: Array = [
	{
		"id": "coin_line", "name": "خط جنيهات", "min": 0, "diff": 1,
		"rows": [[".", ".", "."]],
		"coins": [
			{"dz": 5.0, "lane": 1, "y": 0.9, "v": 1},
			{"dz": 2.5, "lane": 1, "y": 0.9, "v": 1},
			{"dz": 0.0, "lane": 1, "y": 0.9, "v": 1},
			{"dz": -2.5, "lane": 1, "y": 0.9, "v": 1},
			{"dz": -5.0, "lane": 1, "y": 0.9, "v": 5},
		],
	},
	{
		"id": "jump_single", "name": "قفزة واحدة", "min": 0, "diff": 1,
		"rows": [["L", ".", "."]],
		"coins": [
			{"dz": 3.0, "lane": 0, "y": 0.9, "v": 1},
			{"dz": 0.0, "lane": 0, "y": 2.0, "v": 1},
			{"dz": -3.0, "lane": 0, "y": 0.9, "v": 1},
		],
	},
	{
		"id": "jump_center", "name": "قفزة الوسط", "min": 0, "diff": 1,
		"rows": [[".", "L", "."]],
		"coins": [
			{"dz": 3.0, "lane": 1, "y": 0.9, "v": 1},
			{"dz": 0.0, "lane": 1, "y": 2.0, "v": 1},
			{"dz": -3.0, "lane": 1, "y": 0.9, "v": 1},
		],
	},
	{
		"id": "jump_double", "name": "قفزتان متتاليتان", "min": 0, "diff": 2,
		"rows": [["L", ".", "."], ["L", ".", "."]],
		"coins": [
			{"row": 0, "dz": 3.0, "lane": 0, "y": 0.9, "v": 1},
			{"row": 0, "dz": 0.0, "lane": 0, "y": 2.0, "v": 1},
			{"row": 0, "dz": -3.0, "lane": 0, "y": 0.9, "v": 1},
			{"row": 1, "dz": 3.0, "lane": 0, "y": 0.9, "v": 1},
			{"row": 1, "dz": 0.0, "lane": 0, "y": 2.0, "v": 1},
			{"row": 1, "dz": -3.0, "lane": 0, "y": 0.9, "v": 5},
		],
	},
	{
		"id": "slide_line", "name": "انزلاق", "min": 300, "diff": 2,
		"rows": [[".", "H", "."]],
		"coins": [
			{"dz": 5.0, "lane": 0, "y": 0.9, "v": 1},
			{"dz": 2.5, "lane": 0, "y": 0.9, "v": 1},
			{"dz": 0.0, "lane": 0, "y": 0.9, "v": 1},
			{"dz": -2.5, "lane": 0, "y": 0.9, "v": 1},
		],
	},
	{
		"id": "rickshaw_gap", "name": "ممر الركشة", "min": 300, "diff": 2,
		"rows": [["W", "W", "."]],
		"coins": [
			{"dz": 5.0, "lane": 2, "y": 0.9, "v": 1},
			{"dz": 2.5, "lane": 2, "y": 0.9, "v": 1},
			{"dz": 0.0, "lane": 2, "y": 0.9, "v": 1},
			{"dz": -2.5, "lane": 2, "y": 0.9, "v": 1},
			{"dz": -5.0, "lane": 2, "y": 0.9, "v": 5},
		],
	},
	{
		"id": "slide_then_jump", "name": "انزلاق ثم قفز", "min": 300, "diff": 3,
		"rows": [["H", ".", "."], ["L", ".", "."]],
		"coins": [
			{"dz": 3.0, "lane": 0, "y": 0.9, "v": 1},
			{"dz": 0.0, "lane": 0, "y": 2.0, "v": 1},
			{"dz": -3.0, "lane": 0, "y": 0.9, "v": 1},
		],
	},
	{
		"id": "zigzag_coins", "name": "جنيهات متعرجة", "min": 300, "diff": 1,
		"rows": [[".", ".", "."]],
		"coins": [
			{"dz": 6.0, "lane": 0, "y": 0.9, "v": 1},
			{"dz": 3.0, "lane": 1, "y": 0.9, "v": 1},
			{"dz": 0.0, "lane": 2, "y": 0.9, "v": 5},
			{"dz": -3.0, "lane": 1, "y": 0.9, "v": 1},
			{"dz": -6.0, "lane": 0, "y": 0.9, "v": 1},
		],
	},
	{
		"id": "wall_jump", "name": "جدار وقفزة", "min": 800, "diff": 3,
		"rows": [["W", "W", "L"]],
		"coins": [
			{"dz": 3.0, "lane": 2, "y": 0.9, "v": 1},
			{"dz": 0.0, "lane": 2, "y": 2.0, "v": 1},
			{"dz": -3.0, "lane": 2, "y": 0.9, "v": 1},
		],
	},
	{
		"id": "high_low_mix", "name": "عالية ومنخفضة", "min": 800, "diff": 3,
		"rows": [["H", "L", "."]],
		"coins": [
			{"dz": 5.0, "lane": 2, "y": 0.9, "v": 1},
			{"dz": 2.5, "lane": 2, "y": 0.9, "v": 1},
			{"dz": 0.0, "lane": 2, "y": 0.9, "v": 1},
			{"dz": -2.5, "lane": 2, "y": 0.9, "v": 5},
		],
	},
	{
		"id": "slalom", "name": "تعرّج بين الركشات", "min": 800, "diff": 4,
		"rows": [["W", ".", "."], [".", ".", "W"], [".", "W", "."]],
		"coins": [
			{"dz": 5.0, "lane": 1, "y": 0.9, "v": 1},
			{"dz": 0.0, "lane": 1, "y": 0.9, "v": 1},
			{"dz": -5.0, "lane": 1, "y": 0.9, "v": 1},
			{"dz": -8.0, "lane": 0, "y": 0.9, "v": 10},
		],
	},
	{
		"id": "oncoming", "name": "ركشة قادمة", "min": 800, "diff": 3,
		"rows": [[".", "M", "."]],
		"coins": [
			{"dz": 5.0, "lane": 0, "y": 0.9, "v": 1},
			{"dz": 2.5, "lane": 0, "y": 0.9, "v": 1},
			{"dz": 0.0, "lane": 0, "y": 0.9, "v": 1},
		],
	},
	{
		"id": "gauntlet", "name": "الممر الصعب", "min": 800, "diff": 4,
		"rows": [["L", "H", "."], [".", "W", "L"], ["H", ".", "W"]],
		"coins": [
			{"dz": 3.0, "lane": 2, "y": 0.9, "v": 1},
			{"dz": 0.0, "lane": 2, "y": 2.0, "v": 1},
			{"dz": -3.0, "lane": 2, "y": 0.9, "v": 5},
		],
	},
]


## خلية قابلة للعبور؟ كل شيء إلا العريضة (W) والمتحركة (M) — فالمنخفضة
## تُقفز والعالية يُنزلق تحتها والفارغة تُمرّ.
static func _passable(cell: String) -> bool:
	return cell != CELL_WIDE and cell != CELL_MOVING


## المسارات التي يمكن الوصول إليها في نهاية النمط انطلاقاً من entry_lanes.
## BFS على (صف، مسار) مع تغيير مسار واحد كحد أقصى بين صفين.
static func reachable_lanes(pattern: Dictionary, entry_lanes: Array) -> Array:
	var current: Array = entry_lanes.duplicate()
	var rows: Array = pattern["rows"]
	for r in range(rows.size()):
		var row: Array = rows[r]
		var next_set := {}
		for lane in current:
			for dl in [-1, 0, 1]:
				var nl: int = int(lane) + dl
				if nl < 0 or nl > 2:
					continue
				if _passable(String(row[nl])):
					next_set[nl] = true
		current = next_set.keys()
		if current.is_empty():
			break
	return current


static func is_solvable(pattern: Dictionary, entry_lanes: Array = [0, 1, 2]) -> bool:
	return not reachable_lanes(pattern, entry_lanes).is_empty()


## فحص بنية النمط (صفوف من 3 خلايا، رموز معروفة) + قابلية الحل.
## يعيد "" إن كان سليماً، وإلا وصف المشكلة.
static func validate(pattern: Dictionary) -> String:
	var rows: Array = pattern.get("rows", [])
	if rows.is_empty():
		return "no rows"
	if rows.size() > 4:
		return "too many rows"
	for r in range(rows.size()):
		var row: Array = rows[r]
		if row.size() != 3:
			return "row %d has %d cells" % [r, row.size()]
		for c in row:
			var cell := String(c)
			if cell != CELL_EMPTY and cell != CELL_LOW and cell != CELL_HIGH \
					and cell != CELL_WIDE and cell != CELL_MOVING:
				return "unknown cell '%s'" % cell
		var all_wide := true
		for c in row:
			if String(c) != CELL_WIDE and String(c) != CELL_MOVING:
				all_wide = false
		if all_wide:
			return "row %d fully blocked (all wide)" % r
	if not is_solvable(pattern):
		return "no safe path (BFS)"
	return ""


## فحص كل الأنماط. يعيد قائمة نتائج {id, ok, error}.
static func validate_all() -> Array:
	var out: Array = []
	for p in PATTERNS:
		var err := validate(p)
		out.append({"id": String(p["id"]), "ok": err == "", "error": err})
	return out


## محاكاة مونت كارلو: sequences جولة عشوائية، كل منها patterns_per_seq نمطاً
## متتالياً بمسافة تتصاعد ~35م لكل نمط، مع قاعدة «لا ثلاثة أنماط متتالية
## بصعوبة 4 فأكثر» ومع تتبّع مسارات الدخول من نمط لآخر.
## يعيد {sequences, patterns, failures, failure_ids}.
static func simulate(seed: int, sequences: int, patterns_per_seq: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var total := 0
	var failures := 0
	var failure_ids: Array = []
	for s in range(sequences):
		var dist := 0.0
		var entry: Array = [0, 1, 2]
		var hard_streak := 0
		for i in range(patterns_per_seq):
			var eligible: Array = []
			for p in PATTERNS:
				if float(p["min"]) <= dist:
					if hard_streak >= 2 and int(p["diff"]) >= 4:
						continue
					eligible.append(p)
			if eligible.is_empty():
				break
			var p: Dictionary = eligible[rng.randi_range(0, eligible.size() - 1)]
			total += 1
			var reached := reachable_lanes(p, entry)
			if reached.is_empty():
				failures += 1
				failure_ids.append(String(p["id"]))
			else:
				entry = reached
			if int(p["diff"]) >= 4:
				hard_streak += 1
			else:
				hard_streak = 0
			dist += 35.0
	return {
		"sequences": sequences,
		"patterns": total,
		"failures": failures,
		"failure_ids": failure_ids,
	}
