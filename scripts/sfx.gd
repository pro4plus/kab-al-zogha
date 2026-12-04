class_name SfxBank
## مؤثرات صوتية مولَّدة محلياً بالكامل (AudioStreamWAV إجرائي) — بلا أصول
## مسروقة وبلا ملفات خارجية. كل صوت يُولَّد مرة واحدة عند التشغيل
## ويُعاد استخدامه. رنين الجنيه يرتفع نغمته مع التجميع المتتالي.

const MIX_RATE := 22050


static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampf(samples[i], -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MIX_RATE
	w.stereo = false
	w.data = data
	return w


## نغمة جيبية بانزلاق تردد من f0 إلى f1 مع تلاشٍ أسي.
static func _tone(f0: float, f1: float, duration: float, volume: float) -> AudioStreamWAV:
	var n := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var f := lerpf(f0, f1, u)
		phase += TAU * f / float(MIX_RATE)
		var env := exp(-5.0 * u)
		var attack := minf(float(i) / (0.005 * MIX_RATE), 1.0)
		samples[i] = sin(phase) * volume * env * attack
	return _wav(samples)


## دفقة ضجيج بتلاشٍ (اصطدام / انزلاق).
static func _noise(duration: float, volume: float) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var n := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var last := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var white := rng.randf_range(-1.0, 1.0)
		# تمرير منخفض بسيط (تنعيم) حتى لا يبدو الضجيج حاداً.
		last = last * 0.7 + white * 0.3
		samples[i] = last * volume * exp(-4.0 * u)
	return _wav(samples)


## رنين جنيه: نغمتان صاعدتان (الأساس ثم خامسة فوقه)، ترتفع النغمة
## مع التجميع المتتالي combo (0..7 درجات نصفية).
static func coin(combo: int) -> AudioStreamWAV:
	var step := clampi(combo, 0, 7)
	var f := 740.0 * pow(2.0, float(step) / 12.0)
	var n := int(MIX_RATE * 0.16)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var freq := f if u < 0.45 else f * 1.5
		phase += TAU * freq / float(MIX_RATE)
		samples[i] = sin(phase) * 0.5 * exp(-6.0 * u)
	return _wav(samples)


static func jump() -> AudioStreamWAV:
	return _tone(280.0, 640.0, 0.16, 0.4)


static func slide() -> AudioStreamWAV:
	return _noise(0.25, 0.3)


static func stumble() -> AudioStreamWAV:
	return _tone(160.0, 55.0, 0.35, 0.6)


static func crash() -> AudioStreamWAV:
	return _noise(0.5, 0.65)


static func click() -> AudioStreamWAV:
	return _tone(900.0, 900.0, 0.05, 0.35)


## لحن رقم قياسي جديد: ثلاث نغمات صاعدة متتالية في ملف واحد.
static func record() -> AudioStreamWAV:
	var freqs := [660.0, 880.0, 1320.0]
	var step := int(MIX_RATE * 0.1)
	var samples := PackedFloat32Array()
	samples.resize(step * 3)
	var phase := 0.0
	for s in range(3):
		for i in range(step):
			var u := float(i) / float(step)
			phase += TAU * freqs[s] / float(MIX_RATE)
			samples[s * step + i] = sin(phase) * 0.45 * exp(-3.0 * u)
	return _wav(samples)
