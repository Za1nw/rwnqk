# RWNAQK Product Discovery V3.0 — Phase 11D: Recent Shopping Intent, Freshness & Stable Session Integration Report

**التاريخ:** 30 ديسمبر 2026  
**الحالة:** مكتمل محلياً ومُختبر على PHPUnit وFlutter Test وMySQL/InnoDB معزول — بانتظار الاعتماد قبل بدء Phase 11E  
**الفرع:** `feature/product-discovery`  
**المرجع المعماري:** `RWNAQK_Product_Discovery_V3_Implementation_Plan.md` + [PHASE_11C_CONTEXT_RANKING_REPORT.md](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/PHASE_11C_CONTEXT_RANKING_REPORT.md)

---

## 1. الملخص التنفيذي

تم تنفيذ **Phase 11D — Recent Shopping Intent, Freshness & Stable Session Integration** بالكامل دون تغيير أوزان `Global Ranking` أو `Contextual Matching` أو `Diversity MMR` أو `Exploration` أو `SHA-256`، ودون إضافة أي Worker أو Queue أو خدمة مدفوعة جديدة:

- **تسريع إعادة استخدام الجلسة (`Early Snapshot Reuse`):** تم نقل فحص `findReusableSession()` إلى **بداية** `ProductDiscoveryService::discover()` قبل تحميل الكتالوج أو حساب الترتيب أو التنويع. النتيجة على MySQL/InnoDB الفعلي (`1,000` منتج): هبوط عدد الاستعلامات من **`17` إلى `6`** وانخفاض زمن `p95` من **`312.65 ms` إلى `21.36 ms`** (**أسرع بـ `14.6×`**!).
- **دعم `refresh=1` وحماية الموارد الذرية:** السحب للتحديث في Flutter يرسل `refresh=1` ليقرأ الخادم أحدث ملف اهتمامات مطبّق فعلياً وينشئ جلسة جديدة، مع قفل `FOR UPDATE` و**Rate Limit ذري** (`min_refresh_interval_seconds = 60`) يمنع تجاوز الحد حتى عند تغيّر الاهتمامات أو إرسال طلبات متزامنة.
- **إرسال مبكّر غير حاجز للإشارات القوية (`Debounced Early Flush`):** تحديث `DiscoveryEventFlusher` لإرسال إشارات (`engaged_view`, `added_to_cart`, `removed_from_cart`) بعد نافذة تجميع `4s` (Debounce) مدمجة في طلب POST واحد مع بقية الإشارات السلبية ودون حجب واجهة المستخدم.
- **تعديل جدولة التوزيع إلى `everyMinute` مع حماية كاملة:** إضافة `withoutOverlapping(2)` وعدم إرسال أي Jobs فارغة عند الخمول. هبط ميزان الحداثة المقدّر (`p95`) من **`333 ثانية`** (`everyFiveMinutes` + `45s`) إلى **`65.13 ثانية`** (ضمن هدف `< 120s` مع بقاء قياس Cloudflare/Hostinger الحي `NOT EXECUTED` محلياً).
- **التراجع التشغيلي الآمن (`Safe Global Rollback`):** إضافة `DISCOVERY_FORCE_GLOBAL_FALLBACK=false` (`v1.0-global`) لتمكين التراجع الفوري إلى الترتيب العام الآمن دون الرجوع إلى `brand-only spillover` في V2، مع عزل تام بين إصدارات الجلسات (`v1.0-ctx3` / `v1.0-global` / `v1.0`).

---

## 2. مصفوفة التحقق من المتطلبات الستة عشر

| # | المتطلب | الحالة | الدليل |
|---:|---|---|---|
| 1 | إرسال مبكر Debounced للإشارات القوية في Flutter دون حجب الواجهة أو طلب لكل مشاهدة | **PASS** | `strongSignalDebounce = 4s` في [discovery_event_flusher.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/data/discovery_event_flusher.dart)؛ مُختبر بتجميع 4 أحداث (`impression` + `viewed` + `engagedView` + `addedToCart`) في **POST واحد**. |
| 2 | تعديل `discovery:dispatch-batches` إلى `everyMinute` مع `withoutOverlapping` وحد أقصى | **PASS** | `* * * * *` + `withoutOverlapping(2)` في [routes/console.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/routes/console.php)؛ مُثبت في `RecentIntentAndSessionFreshnessTest`. |
| 3 | عدم إرسال Jobs فارغة أو إضافة Worker/Queue/خدمة جديدة | **PASS** | `Queue::assertNothingPushed()` عند عدم وجود دفعات معلقة. |
| 4 | نقل فحص إعادة استخدام Snapshot الصالحة لبداية `discover()` قبل تحميل الكتالوج | **PASS** | `findReusableSession()` في بداية `discover()`؛ صفر استعلامات على `product_ranking_scores` أو `product_category_mappings` عند إعادة الاستخدام. |
| 5 | دعم `refresh=1` عند السحب للتحديث في Flutter وقراءة أحدث ملف اهتمامات | **PASS** | ربط `refresh: forceRefresh` في [discovery_products_repository.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/data/discovery_products_repository.dart) و[catalog_providers.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/providers/catalog_providers.dart) و[ProductDiscoveryApiController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/Api/ProductDiscoveryApiController.php). |
| 6 | Rate Limit ذري على إنشاء الجلسات الجديدة دون تجاوز عند تغير `last_profile_updated_at` | **PASS** | فحص `min_refresh_interval_seconds=60` داخل `DB::transaction()` + `lockForUpdate()` في [DiscoverySessionService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoverySessionService.php)؛ يعيد `session_reused=true, refresh_rate_limited=true` حتى مع تفاعلات جديدة. |
| 7 | ثبات ترتيب الجلسة أثناء Cursor Pagination وعدم خلط الجلسات | **PASS** | الجلسة القديمة تستبدل ذرياً عند `refresh=1` بعد انتهاء المدة، وأي cursor قديم يعيد `404` ولا يخلط مع الجلسة الجديدة. |
| 8 | نية شراء الهدايا الحديثة لا تمحو التاريخ القديم ولا تفرض جنس الحساب | **PASS** | مُثبت في `test_recent_gift_intent_does_not_erase_long_term_history_and_e2e_pipeline_completes`. |
| 9 | قياس الزمن الفعلي E2E (هدف `p95 < 120s`) | **PASS (محلياً) / NOT EXECUTED (Queue حي)** | الفعلي النشط `p95 = 1.13s`؛ المتوقع مع `everyMinute` + `4s` debounce + `1–3s` عبور Queue = **`65.13s`**. القياس الحي على Cloudflare Queue + Hostinger cron لم يُنفَّذ محلياً. |
| 10 | اختبار Flutter: تغيير الاهتمام، السحب للتحديث، العودة من التفاصيل، تبديل الحساب، opt-out/opt-in | **PASS** | `17/17` اختباراً في Flutter تشمل إرسال `refresh=1` والـ flush غير الحاجز عند العودة والسحب، وإعادة الضبط عند `410` وتبديل الحساب وتبديل الخصوصية. *(ملاحظة: الاختبار على جهاز مادي/محاكي حقيقي مُدرج كفجوة لمرحلة 11F).* |
| 11 | اختبار تكرار الطلبات و`503` و`410` وانقطاع الشبكة والدفعات المتأخرة وأعطال Queue والخصوصية | **PASS** | مُغطاة في `discovery_integration_test.dart` و`RecentIntentAndSessionFreshnessTest` و`CustomerContextInterestStorageTest`. |
| 12 | عدم تغيير أوزان Global / Contextual / Diversity / Exploration / SHA-256 | **PASS** | لم تُمس أي أوزان أو دوال هاش. |
| 13 | تسجيل تراجع `Precision@20` بعد التنويع كملاحظة للمراجعة في `11F` | **PASS** | موثق في القسم **6** أدناه دون تعديل أوزان التنويع حالياً. |
| 14 | التراجع التشغيلي الآمن إلى Global دون `Brand Spillover` وعزل نسخ Snapshots | **PASS** | `DISCOVERY_FORCE_GLOBAL_FALLBACK=true` يفرض `v1.0-global` ويُعيد `personal_score=null` و`tier='anonymous'` بصفر `Brand Spillover`. |
| 15 | حفظ نقطة أساس Git مستقرة دون أسرار | **NOT EXECUTED** | Sandbox الأوامر يمنع الكتابة داخل `.git/`؛ لم يُعتبر مكتملاً وأُدرجت أوامر PowerShell الدقيقة في القسم **8**. |
| 16 | إنشاء `PHASE_11D_SESSION_INTENT_REPORT.md` وتحديث `IMPLEMENTATION_STATUS.md` | **PASS** | تم إنشاؤهما وتحديثهما بالقياسات الفعلية. |

---

## 3. مراجعة قدرة Hostinger وCloudflare Queues لجدولة `everyMinute`

| البعد التشغيلي | قبل (`everyFiveMinutes`) | بعد (`everyMinute`) | الأثر على Hostinger وCloudflare |
|---|---:|---:|---|
| **عدد تشغيلات الجدولة يومياً** | `288` | `1,440` | تشغيل واحد خفيف بالدقيقة يفحص `discovery_event_batches` على الفهرس الأساسي؛ **مهمل** على Hostinger إذا لم توجد دفعات. |
| **رسائل Cloudflare Queues عند الخمول** | `0` | **`0`** | لا يُرسل أي Job فارغ عند خلو الطابور. |
| **حجم الدفعة القصوى لكل Job** | `20` batch IDs | `20` batch IDs (`max 45s timeout`) | رسالة Queue واحدة تجمع حتى 20 دفعة؛ زمن المعالجة الفعلي المقاس محلياً لـ 20 دفعة دفعةً واحدة أقل من `0.65s` (أقل بكثير من مهلة Worker البالغة `60s`). |
| **حماية التداخل** | `withoutOverlapping()` | `withoutOverlapping(2)` | قفل لمدة دقيقتين فقط يمنع تجمّد المجدول عند تعطل مفاجئ في PHP. |

---

## 4. قياسات الأداء والحداثة الفعلية (Isolated MySQL/InnoDB `1,000` منتج، `40` دورة)

*المصدر:* `phase11d_freshness_and_http_bench.php` على قاعدة InnoDB مؤقتة (`rwnaqk_v3_11d_bench`، حُذفت في `finally`).

| العملية | عدد استعلامات DB | `p50` (ms) | `p95` (ms) | ملاحظة |
|---|---:|---:|---:|---|
| **استقبال دفعة (`ingest`)** | — | `95.76` | `226.32` | يشمل التحقق والحجز الذري وإدخال `pending`. |
| **مطالبة + تطبيق (`dispatch + apply`)** | — | `257.12` | `610.27` | يشمل dedup + V2/V3 dual-write + تفريغ `payload`. |
| **إنشاء/تحديث جلسة (`refresh=1`)** | `17` | `215.89` | `312.65` | تحميل خفيف + V3 scoring + Exploration + Two-Stage MMR + حفظ Snapshot. |
| **إعادة استخدام مبكرة (`refresh=false`)** | **`6`** | **`15.78`** | **`21.36`** | **أسرع بـ `14.6×` من الإنشاء** — يتخطى تحميل الكتالوج والتقييم بالكامل. |
| **قراءة صفحة Cursor** | — | **`13.86`** | **`22.60`** | ثبات تام دون إعادة ترتيب. |
| **الزمن النشط الكلي (`Active E2E` بلا انتظار جدولة)** | — | `591.75` | `1,133.84` | **`1.13 ثانية`** فقط. |

### ميزانية الحداثة الكلية من لحظة وقوع التفاعل حتى ظهوره عند التحديث (`Freshness Budget`)
- **السابق (`45s` مؤقت العميل + `everyFiveMinutes`):** `p95 ≈ 333 ثانية` (~5.5 دقيقة).
- **الحالي (`4s` debounce + `everyMinute` + `1–3s` تقدير عبور Cloudflare Queue + `1.13s` معالجة مقاسة):**
  - **`p50 ≈ 35.59 ثانية`**
  - **`p95 ≈ 65.13 ثانية`** ✅ *(أقل من هدف **120 ثانية** بضعف الهامش تقريباً).*
- **التنبيه الصريح:** قياس زمن عبور Cloudflare Worker وHostinger Cron الفعلي في الشبكة الحية لم يُنفَّذ محلياً (**`NOT EXECUTED`**) ويبقى شرطاً إلزامياً في `Phase 11F` قبل أي إطلاق إنتاجي.

---

## 5. نتائج الاختبارات الفعلية

| الحزمة الاختبارية | الحالة | النتيجة |
|---|---|---|
| `RecentIntentAndSessionFreshnessTest` *(جديد — Phase 11D)* | **PASS** | `4/4` اختبارات (`30+` تحققات) — جدولة `everyMinute` + `withoutOverlapping`، إعادة الاستخدام المبكر (صفر استعلامات `product_ranking_scores`/`product_category_mappings`)، Rate Limit الذري لـ `refresh=1` حتى مع تفاعلات جديدة، منع خلط الـ cursors (`404`)، نية الهدية الحديثة دون محو التاريخ، والتراجع الآمن `v1.0-global`. |
| بقية حزم الانحدار الخلفية (Phase 1–11C) | **PASS** | `44/44` اختباراً. |
| **الإجمالي الكلي للخلفية (PHPUnit)** | **PASS** | **`48/48 PASS` (`443 assertions`, `0 FAIL`)**. |
| **اختبارات Flutter (`queue` + `session` + `integration`)** | **PASS** | **`17/17 PASS`** — تشمل Debounce coalescing (4 أحداث → 1 POST)، إلغاء Debounce عند Backgrounding، إرسال `refresh=1` عند السحب مع flush غير حاجز، التعافي من `410 Gone`، `503 disabled`، وتبديل الحساب و`opt-out/opt-in`. |

---

## 6. ملاحظة إلزامية للمراجعة في `Phase 11F` (تراجع `Precision@20` بعد التنويع)

كما ظهر في قياسات Phase 11C (دون تغيير أي وزن الآن التزاماً بالتعليمات):
- قبل التنويع (`Pre-Diversity`): حقق V3 **`Precision@20 = 1.00`** في جميع الشخصيات الثلاث.
- بعد التنويع والاستكشاف (`Post-Diversity` بـ `50/20/20/10` + `max_category_per_window = 3`): انخفض `Precision@20` إلى **`0.3167`** لشخصية المتخصص في فئة واحدة، و**`0.6000`** لثنائي الاهتمامات، و**`0.3667`** لنية الهدية (مع بقاء `NDCG@20` أعلى من V2 بمرتين تقريباً `1.81×–2.16×`).
- **التوصية لـ `Phase 11F`:** مراجعة توازن `max_category_per_window` وحصص الاستكشاف (`50/20/20/10`) على كتالوج رونقك الفعلي وبيانات `A/B` حقيقية (دون تعديلها حالياً) بحيث يحقق النظام توازناً أفضل بين الدقة الفورية والتنوع عند امتلاك العميل اهتماماً قوياً واضحاً.

---

## 7. الفجوات المتبقية وخطوات التراجع الآمن

### الفجوات
1. **اختبار جهاز Flutter حقيقي + شبكة Cloudflare Queue / Hostinger Cron حية:** `NOT EXECUTED` محلياً — مؤجلة لمرحلة `Phase 11F`.
2. **تغطية الجمهور في الكتالوج المحلي:** لا يزال `2/55` تصنيفاً فقط يحملان `target_audience` صريحاً (`138` منتجاً نشطاً).
3. **تنفيذ Commits في Git:** **`NOT EXECUTED`** بسبب منع الكتابة داخل `.git/` في بيئة Sandbox (انظر القسم 8).

### خطوات التراجع الآمن (`Rollback`)
1. **إيقاف الترتيب السياقي مع منع عودة `Brand Spillover`:**
   ```dotenv
   PRODUCT_CONTEXT_RANKING_ENABLED=false
   DISCOVERY_FORCE_GLOBAL_FALLBACK=true
   ```
   ينتقل النظام فوراً إلى الإصدار **`v1.0-global`** (لقطات مستقلة لا تُخلط مع `v1.0-ctx3` أو `v1.0`) ويلغي تماماً أي تعزيز شخصي بالعلامة التجارية وحدها.
2. **إيقاف المحرك بالكامل:** ضبط `PRODUCT_DISCOVERY_ENABLED=false` يعيد API التقليدي (`503 disabled` → fallback في Flutter دون حلقات إعادة محاولة).
3. **إبطاء الجدولة عند الحاجة:** إعادة `everyMinute()` إلى `everyFiveMinutes()` في `routes/console.php` دون أي تعديل في قاعدة البيانات.

---

## 8. أوامر حفظ التغييرات المنفصلة في Git (PowerShell)

> **تنبيه:** لا يُعتبر حفظ نقطة الأساس مكتملاً حتى تُنفَّذ الأوامر التالية فعلياً في طرفية PowerShell المحلية ويظهر نجاح `git commit` لكل مستودع (بعد حفظ Commits نقطة الأساس و11B و11C الموثقة في التقارير السابقة):

```powershell
# 1) Backend — Phase 11D
Set-Location "d:\project\laravel\app-rwnaqk\rwnaqk-backend"
git add `
  config/discovery.php `
  routes/console.php `
  Modules/Shop/app/Services/Discovery/DiscoverySessionService.php `
  Modules/Shop/app/Services/Discovery/ProductDiscoveryService.php `
  Modules/Shop/app/Services/Discovery/BehavioralPersonalizationService.php `
  Modules/Shop/app/Http/Controllers/Api/ProductDiscoveryApiController.php `
  Modules/Shop/tests/Feature/RecentIntentAndSessionFreshnessTest.php
git commit -m "feat(discovery-v3): phase 11d early snapshot reuse, refresh cooldown, everyMinute dispatch and safe global rollback"

# 2) Frontend & Reports — Phase 11D
Set-Location "d:\project\laravel\app-rwnaqk\rwnaqk_frontend"
git add `
  lib/modules/catalog/data/discovery_event_flusher.dart `
  lib/modules/catalog/data/discovery_products_repository.dart `
  lib/modules/catalog/providers/catalog_providers.dart `
  lib/modules/catalog/views/product_details_view.dart `
  lib/modules/cart/providers/cart_providers.dart `
  test/modules/catalog/discovery_integration_test.dart `
  PHASE_11D_SESSION_INTENT_REPORT.md `
  IMPLEMENTATION_STATUS.md
git commit -m "feat(discovery-v3): phase 11d debounced strong-signal flush, refresh=1 and report"
```
