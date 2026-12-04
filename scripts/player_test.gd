extends Node3D
## harness اختبار بصري لشخصية عثمان (ليس جزءاً من اللعبة).
## يشغّل player.gd وحده أمام كاميرا ككاميرا main.gd، ويلتقط:
##   run / jump / slide / stumble / close-run / side-run
## ثم يطبع تشخيص تثبيت القدم وارتداد الورك ويخرج.
## التشغيل: xvfb-run godot --path . scenes/player_test.tscn

const PlayerScript := preload("res://scripts/player.gd")

var player: Node3D
var camera: Camera3D
var _t := 0.0
var _stage := 0
var _foot_l: Node3D
var _foot_r: Node3D
var _root: Node3D
var _min_foot_y := 99.0
var _max_foot_y := -99.0
var _min_hip_y := 99.0
var _max_hip_y := -99.0
var _samples := 0


var _diag_only := false
var _diag_next := 0.0
var _diag_stumbled := false


func _ready() -> void:
	_diag_only = "--diag-only" in OS.get_cmdline_user_args()
	_build_environment()
	_build_camera()
	player = PlayerScript.new()
	player.name = "Player"
	add_child(player)
	_foot_l = player.get_node("Model/Root/LegL/KneeL/FootL")
	_foot_r = player.get_node("Model/Root/LegR/KneeR/FootR")
	_root = player.get_node("Model/Root")
	player.reset_run()
	player.set_speed(14.0)
	player.running = true
	player.controls_enabled = true
	print("[PTEST] start: speed=14 running")


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color.html("#7EC8E3")
	sky_mat.sky_horizon_color = Color.html("#CFE8F2")
	sky_mat.ground_bottom_color = Color.html("#D9B77E")
	sky_mat.ground_horizon_color = Color.html("#CFE8F2")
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
	# أرض رملية + مبانٍ جانبية بسيطة للسياق.
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 120)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color.html("#D9B77E")
	ground.material_override = gm
	ground.position = Vector3(0, 0, -30)
	add_child(ground)
	var road := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(7.5, 0.05, 120)
	road.mesh = rm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color.html("#8A7B66")
	road.material_override = rmat
	road.position = Vector3(0, 0.02, -30)
	add_child(road)
	for i in range(6):
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var w := 4.0 + float(i % 3)
		bm.size = Vector3(w, 5.0 + float(i % 3) * 1.5, 5.0)
		b.mesh = bm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color.html(["#B5603C", "#C9A06A", "#A8763E"][i % 3])
		b.material_override = bmat
		var side := -1.0 if i % 2 == 0 else 1.0
		b.position = Vector3(side * 8.0, 2.5 + float(i % 3) * 0.75, -8.0 - float(i) * 12.0)
		add_child(b)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 60.0
	camera.near = 0.1
	camera.far = 250.0
	camera.current = true
	add_child(camera)
	_gameplay_cam()


func _gameplay_cam() -> void:
	camera.position = Vector3(0, 3.4, 6.2)
	camera.look_at(Vector3(0, 1.2, -9.0), Vector3.UP)


func _shot(path: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	if img == null:
		print("[PTEST] SHOT FAILED (null image): ", path)
		return
	img.save_png(path)
	print("[PTEST] shot saved: ", path)


func _physics_process(delta: float) -> void:
	# تتبع تثبيت القدم: أدنى ارتفاع لكاحل القدم أثناء الجري النقي فقط
	# (بلا انزلاق/هواء/امتصاص هبوط حتى لا تلوث نوافذ الانتقال القياس).
	if player.running and player.grounded and not player.jumping and not player.sliding \
			and player._slide_blend < 0.05 and player._air_blend < 0.05 and player._land_blend < 0.05:
		_samples += 1
		var fy := minf(_foot_l.global_position.y, _foot_r.global_position.y)
		var fy_max := maxf(_foot_l.global_position.y, _foot_r.global_position.y)
		_min_foot_y = minf(_min_foot_y, fy)
		_max_foot_y = maxf(_max_foot_y, fy_max)
		# ارتفاع الورك المحلي (بلا مقياس Squash حتى لا يلوث النابض القياس).
		var hy: float = player._hip_world
		_min_hip_y = minf(_min_hip_y, hy)
		_max_hip_y = maxf(_max_hip_y, hy)


func _process(delta: float) -> void:
	_t += delta
	if _diag_only:
		# وضع تشخيص بلا لقطات: يطبع زوايا الذراعين والوميض أثناء التعثر.
		if _t >= 3.05 and _t < 4.0:
			if _t >= _diag_next:
				_diag_next += 0.1
				var al := player.get_node("Model/Root/Torso/ArmL") as Node3D
				var ar := player.get_node("Model/Root/Torso/ArmR") as Node3D
				var torso := player.get_node("Model/Root/Torso") as Node3D
				print("[PDIAG] t=%.2f stumble_t=%.2f invuln=%.2f armL.x=%.2f armR.x=%.2f torso.y=%.2f visible=%s" % [
					_t, player._stumble_timer, player._invuln_timer,
					al.rotation.x, ar.rotation.x, torso.rotation.y, player.get_node("Model").visible])
		if _t >= 3.1 and not _diag_stumbled:
			_diag_stumbled = true
			player.stumble()
			print("[PDIAG] stumble called")
		if _t >= 4.0:
			print("[PDIAG] DONE")
			get_tree().quit()
		return
	match _stage:
		0:
			if _t >= 0.9:
				_stage = 1
				_shot("/tmp/kab-player-test/run.png")
		1:
			if _t >= 1.2:
				_stage = 2
				player.queue_command("jump")
				print("[PTEST] jump queued at t=", _t)
		2:
			if _t >= 1.51:
				_stage = 3
				_shot("/tmp/kab-player-test/jump.png")
		3:
			if _t >= 2.2:
				_stage = 4
				player.queue_command("slide")
				print("[PTEST] slide queued at t=", _t)
		4:
			if _t >= 2.45:
				_stage = 5
				_shot("/tmp/kab-player-test/slide.png")
		5:
			if _t >= 3.1:
				_stage = 6
				player.stumble()
				print("[PTEST] stumble at t=", _t)
		6:
			if _t >= 3.35:
				_stage = 7
				_shot("/tmp/kab-player-test/stumble.png")
		7:
			if _t >= 3.47:
				_stage = 8
				# لقطة ثانية بفارق 120ms (طور وميض معاكس) لالتقاط وضعية التعثر ظاهرة.
				_shot("/tmp/kab-player-test/stumble2.png")
		8:
			if _t >= 3.65:
				_stage = 9
				player.queue_command("slide")
				print("[PTEST] slide2 queued at t=", _t)
		9:
			if _t >= 3.9:
				_stage = 10
				# كاميرا جانبية للتحقق من اندفاع الانزلاق (رجل أمامية + مطوية).
				camera.position = Vector3(3.0, 1.1, 0.6)
				camera.look_at(Vector3(0, 0.85, 0), Vector3.UP)
		10:
			if _t >= 4.15:
				_stage = 11
				_shot("/tmp/kab-player-test/side-slide.png")
		11:
			if _t >= 4.4:
				_stage = 12
				# لقطة قريبة أمامية 3/4 (الوجه والعمة والجلابية).
				camera.position = Vector3(2.0, 1.5, -2.6)
				camera.look_at(Vector3(0, 1.0, 0), Vector3.UP)
				print("[PTEST] close camera")
		12:
			if _t >= 4.9:
				_stage = 13
				_shot("/tmp/kab-player-test/close-run.png")
		13:
			if _t >= 5.1:
				_stage = 14
				# لقطة جانبية (الجلابية تتطاير + المركوب).
				camera.position = Vector3(3.0, 1.1, 0.6)
				camera.look_at(Vector3(0, 0.85, 0), Vector3.UP)
		14:
			if _t >= 5.5:
				_stage = 15
				_shot("/tmp/kab-player-test/side-run.png")
		15:
			if _t >= 5.8:
				_stage = 16
				print("[PTEST] DIAG samples=%d min_foot_y=%.3f max_foot_y=%.3f hip_y=[%.3f..%.3f] (bob=%.3f)" % [
					_samples, _min_foot_y, _max_foot_y, _min_hip_y, _max_hip_y, _max_hip_y - _min_hip_y])
				print("[PTEST] DONE")
				get_tree().quit()
