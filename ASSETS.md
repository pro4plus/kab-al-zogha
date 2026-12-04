# كب الزوغة — قائمة الأصول (Asset Manifest)

> أُعدّت 2026-12-04 — مهمة تنزيل النماذج الجاهزة المتحقق منها فقط.
> لا كود لعب هنا ولا تعديل لسكربتات اللعبة. كل نموذج له ملف `.glb` أصلي + ملف `.tscn`
> جاهز للاستخدام (مقياس مضبوط تقريبياً لمقياس اللعبة: اللاعب 1.7م، عرض المسار 2.2م).
> الألوان الأصلية كما هي — إعادة التلوين للوحة العمارات في مرحلة البناء.
>
> المصدر المرجعي: `references/REFERENCES.md` §11 و `references/SUBWAY-GAPS.md` §4.
> الأرشيف الكامل للمصادر المنزّلة: `downloads/` (حزمتا Kenney الكاملتان + ملفات GLB).

## 1) النماذج الجاهزة في `assets/models/`

«الحجم بعد المقياس» مقاس داخل Godot 4.3 (استيراد headless ناجح، خروج 0).
ملف `.tscn` لكل نموذج هو ما يُستخدم في المشاهد — لا تُستخدم `.glb` مباشرة.

### نخيل وحمار (Quaternius — CC0)

| الأصل | المصدر | الرابط | الترخيص | الحالة | الحجم بعد المقياس | ملاحظات |
|---|---|---|---|---|---|---|
| `palm_tree.glb` (+ `palm_tree.tscn`) | Quaternius عبر Poly Pizza | https://poly.pizza/m/A6cKJYFsIb | CC0 | ✅ جاهز | 5.4م ارتفاع، تاج 5.7م | 3,134 مثلثاً. المقياس ×2.0. خريطته `Atlas_Pirate.png` مضمّنة في GLB واستخرجها Godot تلقائياً بجانب الملف — لا تُحذف |
| `donkey.glb` (+ `donkey.tscn`) | Quaternius عبر Poly Pizza (بديل عن حزمة Drive المحظورة بالحصة، انظر §2) | https://poly.pizza/m/qmX6nhnvp7 | CC0 | ✅ جاهز | 1.38م ارتفاع، 1.65م طول، 0.41م عرض | **مُجهَّز (rigged) + 13 حركة**: Gallop, Walk, Idle, Idle_2, Idle_Headlow, Eating, Jump_toIdle, Gallop_Jump, Attack_Headbutt, Attack_Kick, Death, Idle_HitReact_Left/Right (تظهر 26 في Godot بسبب التسمية المكررة `AnimalArmature\|…`). 2,000 مثلث تقريباً — **أخف بكثير من نسخة الحزمة (50k–120k)** فلا حاجة لتخفيض المثلثات. المقياس ×0.35 (الملف الأصلي ~2.7× أكبر من الواقع). الـ wrapper مدوَّر 180° حول Y ليواجه اتجاه الجري (−Z) — دور الكارو المطارِدة. الحوافر على الأرض (min y = 0) |

### أشجار ونباتات وصخور (Kenney Nature Kit — CC0)

حزمة كاملة منزّلة: `downloads/kenney-nature-kit.zip` (10,537,521 بايت، 330 أصلاً). نُسخ منها المختار فقط؛
باقي الحزمة (منها `tree_palmDetailedTall` ونخيل وأشجار أخرى) متاح في `downloads/kenney-nature/`.

| الأصل | المصدر | الرابط | الترخيص | الحالة | الحجم بعد المقياس | ملاحظات |
|---|---|---|---|---|---|---|
| `tree_palm_tall.glb` | Kenney Nature Kit | https://kenney.nl/assets/nature-kit | CC0 | ✅ جاهز | 4.1م ارتفاع | المقياس ×3.0. نخلة Kenney المُنمّطة — تنويع بجانب نخلة Quaternius |
| `tree_palm_short.glb` | Kenney Nature Kit | https://kenney.nl/assets/nature-kit | CC0 | ✅ جاهز | 3.2م ارتفاع | المقياس ×3.0 |
| `tree_default.glb` | Kenney Nature Kit | https://kenney.nl/assets/nature-kit | CC0 | ✅ جاهز | 3.4م ارتفاع | المقياس ×2.0. شجرة ظل عامة — بديل مؤقت للنيم حتى يُبنى من الصفر |
| `tree_detailed.glb` | Kenney Nature Kit | https://kenney.nl/assets/nature-kit | CC0 | ✅ جاهز | 3.3م ارتفاع | المقياس ×2.5 |
| `tree_oak.glb` | Kenney Nature Kit | https://kenney.nl/assets/nature-kit | CC0 | ✅ جاهز | 3.1م ارتفاع | المقياس ×2.5 |
| `plant_bush.glb` | Kenney Nature Kit | https://kenney.nl/assets/nature-kit | CC0 | ✅ جاهز | 0.5م ارتفاع | المقياس ×2.0 |
| `plant_bush_large.glb` | Kenney Nature Kit | https://kenney.nl/assets/nature-kit | CC0 | ✅ جاهز | 0.5م ارتفاع | المقياس ×2.0 |
| `rock_large_a.glb` | Kenney Nature Kit | https://kenney.nl/assets/nature-kit | CC0 | ✅ جاهز | 1.5م طول، 0.4م ارتفاع | المقياس ×1.5 |
| `rock_large_b.glb` | Kenney Nature Kit | https://kenney.nl/assets/nature-kit | CC0 | ✅ جاهز | 1.5م طول، 0.65م ارتفاع | المقياس ×1.5 |
| `grass.glb` | Kenney Nature Kit | https://kenney.nl/assets/nature-kit | CC0 | ✅ جاهز | 0.4م ارتفاع | المقياس ×1.5 |
| `grass_large.glb` | Kenney Nature Kit | https://kenney.nl/assets/nature-kit | CC0 | ✅ جاهز | 0.4م ارتفاع | المقياس ×1.5 |

### سيارات وعوائق (Kenney Car Kit — CC0)

حزمة كاملة منزّلة: `downloads/kenney-car-kit.zip` (4,814,237 بايت، 45 أصلاً). كل سيارات GLB تشترك في
خريطة واحدة `assets/models/Textures/colormap.png` (منسوخة من الحزمة) — لا تُحذف وإلا فقدت السيارات ألوانها.
**تنبيه مقياس:** سيارات Kenney مُنمّطة قصيرة وعريضة؛ بالمقياس ×1.4 تصبح ~2.1م عرضاً (تملأ مساراً كاملاً عرضه 2.2م)
وطول 3.6–4.6م — مقبول كعقبة/سيارة مركونة، لكنها ليست بأبعاد سيارة حقيقية (1.8م عرضاً، 4.2م طولاً).
اتجاه مقدمة السيارة (أمام/خلف) لم يُتحقق بعد — يُراجَع في مرحلة البناء.

| الأصل | المصدر | الرابط | الترخيص | الحالة | الحجم بعد المقياس | ملاحظات |
|---|---|---|---|---|---|---|
| `car_sedan.glb` | Kenney Car Kit | https://kenney.nl/assets/car-kit | CC0 | ✅ جاهز | 3.6م طول، 1.8م ارتفاع | ×1.4، 2,032 مثلثاً |
| `car_taxi.glb` | Kenney Car Kit | https://kenney.nl/assets/car-kit | CC0 | ✅ جاهز | 3.9م طول، 2.1م ارتفاع | ×1.4، 2,072 مثلثاً — تاكسي أصفر جاهز (لون شارع القصر) |
| `car_van.glb` | Kenney Car Kit | https://kenney.nl/assets/car-kit | CC0 | ✅ جاهز | 3.9م طول، 1.9م ارتفاع | ×1.4، 2,082 مثلثاً |
| `car_truck.glb` | Kenney Car Kit | https://kenney.nl/assets/car-kit | CC0 | ✅ جاهز | 4.1م طول، 1.8م ارتفاع | ×1.4، 2,082 مثلثاً |
| `car_suv.glb` | Kenney Car Kit | https://kenney.nl/assets/car-kit | CC0 | ✅ جاهز | 3.8م طول، 1.8م ارتفاع | ×1.4، 2,474 مثلثاً |
| `car_delivery.glb` | Kenney Car Kit | https://kenney.nl/assets/car-kit | CC0 | ✅ جاهز | 4.6م طول، 2.3م ارتفاع | ×1.4، 2,476 مثلثاً |
| `car_hatchback.glb` | Kenney Car Kit | https://kenney.nl/assets/car-kit | CC0 | ✅ جاهز | 4.0م طول، 1.5م ارتفاع | ×1.4، 2,088 مثلثاً |
| `car_police.glb` | Kenney Car Kit | https://kenney.nl/assets/car-kit | CC0 | ✅ جاهز | 4.3م طول، 1.8م ارتفاع | ×1.4، 2,304 مثلثاً |
| `car_ambulance.glb` | Kenney Car Kit | https://kenney.nl/assets/car-kit | CC0 | ✅ جاهز | 4.6م طول، 2.5م ارتفاع | ×1.4، 2,804 مثلثاً |
| `traffic_cone.glb` | Kenney Car Kit | https://kenney.nl/assets/car-kit | CC0 | ✅ جاهز | 0.71م ارتفاع | ×1.2، 172 مثلثاً — عقبة/علامة طريق |

**المجموع: 23 نموذجاً جاهزاً** (2 Quaternius + 11 طبيعة + 10 سيارات/مخروط)، كلها `.glb` + `.tscn` في `assets/models/` (3.3MB).

## 2) ما فشل — والسبب الدقيق

| الأصل | المصدر | السبب الدقيق | ما العمل |
|---|---|---|---|
| حافلة مدرسية Quaternius (أساس حافلة صغيرة) — `SchoolBus.fbx` / `.obj` | https://quaternius.com/packs/publictransport.html — مجلد Drive ‏`1GUIE138uPVNraiQEf33dIx9wENhttZ15`، مجلد FBX ‏`1VD5Lcu7URgyjtpDSKBXYu3jcLwA79YW6`، الملف `SchoolBus.fbx` ‏`1o70BWY3v1IXIqZD--TttAaCuEhgEjzEm` و `SchoolBus.obj` ‏`1XD1hn755_0z0Vp1Xi2vHwavQC9Z_RDrp` | **Google Drive: «Quota exceeded»** — حصة تنزيل المجلد العام مستنفدة (نفس الرد على `drive.google.com/uc` وعلى `drive.usercontent.google.com`، وعلى FBX وOBJ وMTL). ليست مشكلة تسجيل دخول ولا ملف مفقود | **إعادة المحاولة بعد ~24 ساعة** (الحصة تُصفَّر عادة خلال يوم). عندها: تنزيل `SchoolBus.obj` + `SchoolBus.mtl` (يستوردهما Godot مباشرة بلا Blender) أو `SchoolBus.fbx` مع تحويل Blender (انظر أدناه). بديل مؤقت: `car_van.glb` / `car_delivery.glb` من Kenney |
| حمار Quaternius من الحزمة الأصلية — `Donkey.gltf` / `Donkey.fbx` | https://quaternius.com/packs/ultimateanimatedanimals.html — مجلد Drive ‏`1uJ3N5HfB7jKTseJUNQr3N4YaN0UuEtHk`، مجلد glTF ‏`1yJXdB1iSrI8Db7hG77zxZ66vKsqIt0ry`، الملف `Donkey.gltf` ‏`1Buic-_4vNtmwN0rtMHcdWw3TEaSPz4iW` و `Donkey.fbx` ‏`1L_2osL93jX9ap22Xelcu8KxQzFF-TjfV` | **نفس حصة Drive المستنفدة «Quota exceeded»** | **تم تعويضه بنجاح** بنسخة Poly Pizza نفسها (CC0، مُجهزة، 13 حركة، 1,868 مثلثاً حسب صفحة Poly Pizza). نسخة الحزمة الأصلية أثقل (50k–120k مثلث) وكانت ستحتاج تخفيضاً — النسخة الحالية أفضل للهاتف، فلا داعي لإعادة المحاولة إلا إن احتاج البناء نسخة الحزمة |
| توك توك (ركشة) Sketchfab — Autorikshaw by bhagathartworks، 8,128 مثلثاً | https://sketchfab.com/3d-models/autorikshaw-indian-tuk-tuk-5775d012693741008acff9dad410e92d | **محظور بتسجيل الدخول** — نقطة نهاية التنزيل ترد `{"detail": "Authentication credentials were not provided."}` وحقل `mayDownloadThisModel: false` للمستخدم المجهول. التنزيل يتطلب حساب Sketchfab. توقفت فوراً ولم أستخدم أي بيانات اعتماد | ينزّله المستخدم من حسابه (أو يُمنح رابط مباشر) — الملف المصدر FBX ‏2.2MB + 3 خرائط 1024×1024. لا توجد طريقة مجهولة |
| Mixamo — حركات جري/قفز لعثمان | https://mixamo.com | **محظور بتسجيل الدخول** — الخدمة تتطلب حساب Adobe ID للرفع والتنزيل، ولا يوجد تنزيل مجهول. توقفت فوراً ولم أستخدم أي بيانات اعتماد | ينزّلها المستخدم من حساب Adobe ID الخاص به (رفع عثمان T-pose ثم تنزيل Running/Jump بصيغة FBX مع In Place) |

## 3) Blender والتحويل — لم يُحتج إليه

- لا Blender مثبّت في الجهاز، ولا مكتبة trimesh.
- **لم يُنزَّل Blender المحمول** لأن كل ما نُزّل فعلاً كان GLB جاهزاً، والملفان الوحيدان المحتاجان تحويلاً (حافلة Quaternius FBX/OBJ) **محظوران أصلاً بحصة Drive** — فالتحويل ليس هو العائق.
- إن نجح تنزيل `SchoolBus.obj` بعد تصفير الحصة فلا حاجة لـ Blender أصلاً (Godot 4 يستورد OBJ مباشرة مع MTL).
- إن نُزّل `SchoolBus.fbx` فقط: حينها يُنزَّل Blender المحمول (~350MB) ويُحوَّل بـ `blender --background --python` إلى GLB.

## 4) ما لم يوجد ويجب بناؤه من الصفر (من `SUBWAY-GAPS.md` §4.9 — لم يتغير)

| الأصل | ملاحظة |
|---|---|
| **ركشة سودانية بهويتها** | لا نموذج جاهز؛ أقرب بديل توك توك Sketchfab (محظور بالدخول، §2) يُعاد تلوينه بأصفر/أخضر الركشة السودانية |
| **عربة الكارو الخشبية** | الحمار جاهز (§1)؛ العربة ذات العجلتين تُبنى من الصفر (خشب + عجلتان + مقبضان) وتُركَّب خلفه |
| **المباني الطينية السودانية** | لا بديل مطابق؛ تُبنى من الصفر من primitives على غرار المرحلة 1 (جدران طين، سقف مسطح، خزانات زرقاء). أقرب مرجع شكل فقط: كوخ Quaternius عبر Poly Pizza https://poly.pizza/m/wxi3kAu5ey (لم يُنزَّل — خارج نطاق هذه المهمة) |
| **شجرة النيم** | لا نموذج محدد؛ تُبنى من الصفر (جذع + تاج مظلي كثيف) أو تُكيَّف `tree_default`/`tree_oak` مؤقتاً |
| **الزير السوداني على حامله** | لا بديل مطابق في المصادر؛ زير المرحلة 1 من primitives يبقى الحل الأسلم |
| **كشك السوق السوداني** | لا بديل؛ يُبنى من الصفر (أربعة أعمدة + مظلة مائلة + طاولة + صناديق بضائع ملونة) |
| **شخصية عثمان (جلابية + عمة)** | لا بديل جاهز؛ تُبنى وتُحرَّك عبر Mixamo (محظور بالدخول، §2) |
| **حافلة ركاب صغيرة سودانية** | تُعدَّل من حافلة Quaternius المدرسية (محظورة بالحصة مؤقتاً، §2) أو تُبنى؛ مؤقتاً `car_van.glb` / `car_delivery.glb` |

## 5) ملاحظات الاستيراد والتحقق

- أمر التحقق: `~/workspace/tools-godot/godot --headless --import --path ~/workspace/kab-al-zogha` — **خروج 0، بلا أخطاء في أي نموذج من الـ 23** (أُعيد بعد إضافة الـ wrappers، خروج 0 أيضاً).
- تحذير واحد غير قاتل أثناء الاستيراد الأول: `Ignoring face with non-finite normal in LOD generation` (وجه منحط في أحد النماذج عند توليد LOD) — لم يمنع الاستيراد، وكل النماذج قيسَت وتحمّلت سليمة. يُراجَع إن ظهر تشوه بصري في نموذج معين.
- 3 أخطاء استيراد **سابقة وغير متعلقة بهذه المهمة**: صور مرجعية JPG في `references/` فشل تحميلها (`characters/07-…jpg`، `street_1/09-…jpg`، `street_4/04-…jpg`) — موجودة قبل هذه المهمة ولم تُمَس.
- سكربت القياس المؤقت `measure_models.gd` حُذف بعد الاستخدام؛ سكربتات اللعبة (`scripts/main.gd`، `player.gd`، `street_segment.gd`) لم تُمس إطلاقاً.
- النسب المطلوبة (CC-BY): توك توك Sketchfab فقط (إن نُزّل لاحقاً — يُسجَّل bhagathartworks في شاشة الحقوق). كل ما هو جاهز الآن CC0 — بلا نسب.
