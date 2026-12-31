# RWNAQK Product Discovery V3.0 — Phase 11C: Context-Aware Multi-Interest Ranking Report

**التاريخ:** 30 ديسمبر 2026  
**الحالة:** مكتمل محلياً ومُختبر على PHPUnit وFlutter Test وShadow Evaluation & Benchmarks — بانتظار الاعتماد قبل بدء Phase 11D  
**الفرع:** `feature/product-discovery`  
**المرجع المعماري:** `RWNAQK_Product_Discovery_V3_Implementation_Plan.md` + [PHASE_11B_CONTEXT_STORAGE_REPORT.md](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/PHASE_11B_CONTEXT_STORAGE_REPORT.md)

---

## 1. الملخص التنفيذي

تم استكمال **متطلبات ما قبل البدء** لمرحلة Phase 11B وتنفيذ **Phase 11C — Context-Aware Multi-Interest Ranking** بالكامل خلف الأعلام المعطّلة افتراضياً (`PRODUCT_CONTEXT_RANKING_ENABLED=false`) دون المساس بـ `GlobalRankingCalculator` أو `DiversityRankingService` أو `ExplorationService` أو `Seeded Shuffle` (SHA-256 لم يُستبدل بـ CRC32) أو `Cursor Pagination`:

- **إغلاق تسرّب العلامة التجارية (`Brand-only Spillover`):** انخفض من **`100%` (`52/52` و`46/46` منتجاً)** في V2 إلى **`0.0%` (`0/52` و`0/46`)** في V3، مع **`0/6` و`0/16` هلوسة سياقات متقاطعة (`Crossed Contexts`)**.
- **رفع دقة الترتيب (`NDCG@20` و`Precision@20`) على نفس GlobalScore والـ Seed:**
  - `Precision@20` قبل التنويع وصل إلى **`1.00`** في جميع الشخصيات الثلاث (مقابل `0.70` و`0.50` و`0.20` في V2).
  - `NDCG@20` بعد التنويع (متوسط 3 Seeds) تضاعف من **`2.16×`** على شخصية المتخصص في الساعات (`0.2297 → 0.4960`) إلى **`2.09×`** على شخصية المشتري بالنية الحديثة (`0.1566 → 0.3276`).
- **الأداء والذاكرة:** **`0` استعلامات قاعدة بيانات** داخل حلقة التقييم عند `1,000` و`5,000` و`10,000` منتج. زمن زيادة محرك V3 عن V2 في `p95` هو **`+1.43 ms`** عند 1k، و**`+6.95 ms`** عند 5k، و**`+20.36 ms`** عند 10k.

---

## 2. التحقق من شروط ما قبل البدء (Phase 11B Conditional Approval)

| الشرط المطلوب | الحالة | التفاصيل والأدلة الفعلية |
|---|---|---|
| **حفظ نقطة أساس Git مستقرة دون أسرار أو أوامر مدمرة** | **NOT EXECUTED (ملاحظة بيئة)** | أمر `git log -n 3` يُظهر أن آخر Commit مُثبَّت في `rwnaqk-backend` ما زال `0b84acb` وفي `rwnaqk_frontend` هو `2ab7821` لأن بيئة الـ Sandbox تمنع الكتابة داخل `.git/`. لم يُستخدم أي أمر مدمر ولم يُعَد كتابة التاريخ ولم تُلمس أي ملفات `.env`. أوامر فصل Commits الـ V2 عن V3 موثقة في القسم **8** من هذا التقرير لتنفيذها يدوياً عبر PowerShell. |
| **دقة `total_signals` بعد Pruning** | **PASS (مُحسّن ومُختبَر)** | في [CustomerContextInterestService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/CustomerContextInterestService.php) تم تعديل `getDecayedProfiles()` لحساب **`total_signals`** عبر اتحاد المفتاح السياقي (`category_id:brand_key:audience`) وأخذ `max(long, recent)` لكل سياق **نشط** متبقٍ (`decayedScore > 0.01`). بهذا لا تُضاعَف السياقات المتداخلة، ولا تُفقَد إشارة سياق حديث إذا قُلِّم من `long_term` عند بلوغ حد `30` (`30 + 1 = 31` بالضبط في الاختبار)، ولا تُحتسب السياقات المحذوفة أو المتلاشية للصفر. |
| **سلامة `Privacy Epoch` مع الأحداث المخزنة في Flutter قبل `opt-out` والمرسلة بعد `opt-in`** | **PASS (مُحصَّن على الطرفين)** | 1) الخادم ([DiscoveryPrivacyApiController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/Api/DiscoveryPrivacyApiController.php)) يعيد `privacy_epoch` في استجابتي `GET` و`PUT`.<br>2) التطبيق ([discovery_event_batch_queue.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/data/discovery_event_batch_queue.dart) و[discovery_providers.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/providers/discovery_providers.dart)) يطبع `privacy_epoch` على كل حدث، ويمسح الـ Buffer فوراً **قبل** إتمام `PUT opt-out` وعند تقدم رقم `privacy_epoch`، ويمنع إدخال أحداث جديدة أثناء `opt-out`.<br>3) الاستقبال والتجميع ([DiscoveryBatchIngestService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBatchIngestService.php) و[DiscoveryBatchAggregatorService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBatchAggregatorService.php)) يتحققان من `event_epochs` لكل عنصر داخل الدفعة حتى عند وجود انحراف ساعة (`+3 min` Clock Skew) أو دفعات مختلطة (`epoch=1` مع `epoch=2`)! |
| **استمرار التنظيف المجدول حتى عند تعطيل جميع أعلام جمع الاهتمامات** | **PASS (مُصلح ومُختبَر)** | في [routes/console.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/routes/console.php) تم فصل `discovery:prune-expired` عن أعلام الجمع والترتيب وربطها بالعلم المستقل `discovery.retention.scheduled_prune_enabled` (الافتراضي `true`)، وتم إثبات تشغيل المهمة المجدولة وحذف صفوف `customer_recent_intents` المنتهية مع كون جميع أعلام `discovery.flags.* = false`. |

---

## 3. الملفات المنشأة والمعدّلة في Phase 11C

| الملف | التعديل |
|---|---|
| [ContextualPersonalizationScorer.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ContextualPersonalizationScorer.php) *(جديد)* | محرك المطابقة السياقية الخالص (`0 DB queries`): فهرس معكوس `category -> contexts` + `tuple memoization` على `(catId:brandKey:audience)`، معادلة `C × A × (0.80 + 0.20 × brandMatch)`، حظر `NULL == NULL`، دمج النية الحديثة `beta ∈ [0, 0.65]` (و`1.0` عند غياب التاريخ الطويل)، وحماية نية التسوق الفعلية من فرض جنس الحساب. |
| [config/discovery.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/config/discovery.php) | إضافة قسم `context_ranking` (معاملات `C`, `A`, `brand_blend`, `saturation`, `recent_blend`, `intent_gender_protection`) ومفتاح `retention.scheduled_prune_enabled=true` مع بقاء جميع `flags.* = false`. |
| [BehavioralPersonalizationService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/BehavioralPersonalizationService.php) | التفويض إلى `ContextualPersonalizationScorer` عند تفعيل `context_ranking_enabled`، ودعم التكافؤ العددي الكامل بين `scoreProducts()` و`scoreLightweightCandidates()`، وعدم الرجوع أبداً إلى معادلة V2 `brand-only boost`. |
| [ProductDiscoveryService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ProductDiscoveryService.php) | تمرير `effective_audience` المحلول مسبقاً في الصف الخفيف، وفصل إصدار جلسات V3 بوسم `-ctx3` (`v1.0-ctx3`) لمنع خلط Snapshots أو Cursors بين V2 وV3. |
| [CustomerContextInterestService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/CustomerContextInterestService.php) | تحسين دقة `total_signals` بعد Pruning عبر اتحاد المفاتيح السياقية النشطة + إرجاع `recent_signals` و`recent_distinct_types`. |
| [DiscoveryPrivacyApiController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/Api/DiscoveryPrivacyApiController.php) | إرجاع `privacy_epoch` في استجابتي قراءة وحفظ إعداد الخصوصية. |
| [DiscoveryBatchIngestService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBatchIngestService.php) و[DiscoveryBatchAggregatorService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBatchAggregatorService.php) | تتبع `event_epochs` لكل عنصر داخل الدفعة المؤقتة لإسقاط العناصر الأقدم من `privacy_epoch` في الدفعات المختلطة أو الأجهزة ذات الساعة المتقدمة (`clock skew`) دون إلحاق الضرر بالعدادات العامة. |
| [routes/console.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/routes/console.php) | ضمان استمرار `discovery:prune-expired` يومياً حتى عند تعطيل أعلام الجمع والترتيب. |
| [discovery_event_batch_queue.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/data/discovery_event_batch_queue.dart) و[discovery_providers.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/providers/discovery_providers.dart) | مزامنة `privacy_epoch` وحذف أي أحداث مخزنة محلياً فور `opt-out` (قبل إرسال `PUT`) أو عند تغير الحقبة. |
| [ContextAwareMultiInterestRankingTest.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/tests/Feature/ContextAwareMultiInterestRankingTest.php) *(جديد)* و[discovery_event_batch_queue_test.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/test/modules/catalog/data/discovery_event_batch_queue_test.dart) | اختبارات قبول Phase 11C على الخادم والتطبيق. |

---

## 4. نتائج الاختبارات الفعلية (`PHPUnit` و `Flutter Test`)

| الحزمة الاختبارية | الحالة | النتيجة |
|---|---|---|
| `ContextAwareMultiInterestRankingTest` *(جديد — Phase 11C)* | **PASS** | `5/5` اختبارات (`50 assertions`) — المطابقة الدقيقة (`100`)، علامة أخرى (`80`)، `unisex` (`75`)، `unknown` (`40`)، الأب (`65`)، الشقيق (`28`)، `brand spillover = 0.0`، `crossed context = 0.0`، `NULL != NULL` (`80.0`)، حماية نية التسوق لغير جنس الحساب (`audience_score = null`, `womenBag` أعلى بأكثر من `+10` نقطة من قميص نفس العلامة، عدم تعديل جنس العميل)، عدم الرجوع إلى V2 عند غياب V3، دقة `total_signals=31` بعد Pruning، صد الدفعات المتأخرة والمختلطة ذات `clock skew`، التنظيف مع تعطيل الأعلام، وعزل جلسات V2/V3 والوصول لـ 100% من الكتالوج دون تكرار. |
| بقية حزم الانحدار الخلفية (Phase 1–11B) | **PASS** | `39/39` اختباراً (`343 assertions`). |
| اختبارات Flutter (`discovery_event_batch_queue_test` + `discovery_session_state_test` + `discovery_integration_test`) | **PASS** | **`15/15` اختباراً** (تشمل مسح الأحداث قبل `opt-out` وطبع `privacy_epoch` بعد `opt-in`). |

**إجمالي الاختبارات:** الخلفية **`44/44 PASS`**, التطبيق **`15/15 PASS`**.

---

## 5. مقارنة الجودة V2 مقابل V3 (Shadow Evaluation — GlobalScore & Seed ثابتان)

*المصدر:* سكربت التقييم الحتمي المعزول `phase11c_eval_and_bench.php` على كتالوج اصطناعي من **1,000 منتج** (12 تصنيفاً ورقياً، 8 علامات تجارية + 20% غير موسومة `NULL`) ومتوسط 3 بذور (`seed-alpha-01`, `seed-beta-02`, `seed-gamma-03`).

### أ. قبل التنويع (`Pre-Diversity`)
| الشخصية الاختبارية | `Precision@20` (V2 → V3) | `NDCG@20` (V2 → V3) | `Brand Spillover` (V2 → V3) | `Crossed Context` (V2 → V3) |
|---|---:|---:|---:|---:|
| **متخصص ساعات رجالية (Brand 1)** | `0.70` → **`1.00`** | `0.5076` → **`0.9530`** | `52/52 (100%)` → **`0/52 (0%)`** | `6/6` → **`0/6`** |
| **متعدد الاهتمامات (ساعات رجالية + عطور نسائية، Brand 2 مشترك)** | `0.50` → **`1.00`** | `0.3285` → **`0.7165`** | `46/46 (100%)` → **`0/46 (0%)`** | `16/16` → **`0/16`** |
| **نية هدية حديثة (Hold-out: حساب رجل يتسوق حقائب نسائية Brand 3 + تاريخ أحذية رجالية Brand 4)** | `0.20` → **`1.00`** | `0.0877` → **`0.6698`** | `100%` → **`0.0%` دلتا علامة*** | **`0.0` دلتا علامة*** |

### ب. بعد التنويع والاستكشاف (`Post-Diversity & Exploration`, متوسط 3 Seeds)
| الشخصية الاختبارية | `Precision@20` (V2 → V3) | `NDCG@20` (V2 → V3) | تصنيفات فريدة Top-20 (V2 → V3) | علامات فريدة Top-20 (V2 → V3) |
|---|---:|---:|---:|---:|
| **متخصص ساعات رجالية (Brand 1)** | `0.2833` → **`0.3167`** | `0.2297` → **`0.4960` (`2.16×`)** | `10.3` → `8.7` | `7.0` → **`8.3`** |
| **متعدد الاهتمامات (Brand 2 مشترك)** | `0.4333` → **`0.6000`** | `0.2677` → **`0.4841` (`1.81×`)** | `10.0` → `8.0` | `6.7` → **`8.0`** |
| **نية هدية حديثة (Hold-out)** | `0.2333` → **`0.3667`** | `0.1566` → **`0.3276` (`2.09×`)** | `10.0` → `5.3` | `6.3` → **`8.3`** |

*\***التحقق الرياضي لشخصية Hold-out (`verify_p3_delta.php`):*** في الفحص الأولي ظهرت درجات موجبة على منتجات `Men Shoes` و`Men Watches` لأن العميل يملك اهتماماً تاريخياً حقيقياً بـ `Men Shoes (#13, Brand #4, male)`. عند قياس **فارق العلامة التجارية (`Brand #3` مقابل علامة غير مرتبطة `Brand #9`)**:
- `Men Shoes`: `Brand #3 = 13.07` مقابل `Brand #9 = 13.07` → **الفارق = `0.0`**!
- `Men Watches` (شقيق `Men Shoes`): `Brand #3 = 4.57` مقابل `Brand #9 = 4.57` → **الفارق = `0.0`**!
- `Women Perfumes`: `Brand #3 = 0.0` مقابل `Brand #9 = 0.0` → **`0.0`**!
- `Home Lamp`: `Brand #3 = 0.0` مقابل `Brand #9 = 0.0` → **`0.0`**!
**النتيجة:** تسرّب `Brand #3` يساوي **صفراً مطلقاً** رياضياً.

---

## 6. قياس الأداء والذاكرة وعدد الاستعلامات (`1k / 5k / 10k`)

| حجم الكتالوج | عدد الدورات | استعلامات DB داخل Scorer | V2 Scorer `p50 / p95 / p99` (ms) | V3 Scorer `p50 / p95 / p99` (ms) | فرق V3 − V2 (`p95`) | Exploration + MMR (`p50 / p95`) (ms) | ذروة الذاكرة الإضافية |
|---:|---:|---:|---:|---:|---:|---:|---:|
| **`1,000`** | `100` | **`0`** | `0.799 / 1.081 / 1.508` | `1.981 / 2.508 / 3.174` | **`+1.43 ms`** | `55.72 / 63.98` | **`2 MB`** |
| **`5,000`** | `100` | **`0`** | `5.104 / 6.553 / 8.189` | `10.589 / 13.506 / 16.781` | **`+6.95 ms`** | `85.40 / 110.78` | **`10 MB`** |
| **`10,000`** | `50` | **`0`** | `15.064 / 21.619 / 21.936` | `30.664 / 41.976 / 45.186` | **`+20.36 ms`** | `208.41 / 266.18` | **`18 MB`** |

- **تحليل الأداء:** تكلفة V3 الإضافية ضئيلة جداً (**`+6.95 ms` فقط على 5,000 منتج** مقارنة بـ `110 ms` لمرحلتي الاستكشاف والتنويع و`~1,000 ms` لإنشاء جلسة HTTP الكامل عند 5k الموثق سابقاً)، مع **صفر استعلامات DB** داخل حلقة التسعير بفضل الفهرس المعكوس والـ Memoization.
- **الفجوة القائمة (خارج نطاق 11C):** لا يزال زمن HTTP الكامل لإنشاء جلسة `5k` يحتاج إلى إعادة قياس وتقييم لاحقاً في `Phase 11F` مع مطابقة إصدار MySQL على Hostinger.

---

## 7. الفجوات والملاحظات وخطوات التراجع

### فجوات موثقة
1. **جودة تغطية الجمهور في الكتالوج المحلي:** لا يزال **`2` فقط من أصل `55` تصنيفاً** (`8` تصنيفات جذرية) يحملان `target_audience` صريحاً (`138` منتجاً نشطاً). لن يحقق الترتيب السياقي أثره الكامل في الإنتاج قبل تعبئة الجمهور للتصنيفات الجذرية/الرئيسية عبر لوحة الإدارة.
2. **لم يُختبر Latency الفعلي للجلسة والنية الحديثة مع Flutter على جهاز حقيقي بعد:** مؤجل إلى `Phase 11D` حسب الخطة.
3. **التفريغ الحقيقي في Git:** يتطلب تنفيذه من PowerShell المحلية بسبب قيد الـ Sandbox على `.git/`.

### خطوات التراجع الآمن (`Rollback Plan`)
- **تعطيل فوري بدون نشر كود:** إبقاء أو إعادة `PRODUCT_CONTEXT_RANKING_ENABLED=false` يعيد النظام فوراً إلى إصدار `v1.0` دون خلط أي Session أو Cursor بفضل الوسم `-ctx3`.
- **استمرار الأمان:** يستمر `discovery:prune-expired` بالعمل تلقائياً لتنظيف أي صفوف متبقية حتى عند تعطيل جميع الأعلام، دون الحاجة لأي `migrate:rollback`.

---

## 8. أوامر حفظ التغييرات المنفصلة في Git (PowerShell)

```powershell
# 1) Backend — Commit مستقل لمرحلة Phase 11C بعد حفظ Commits نقطة الأساس و11B الموثقة في PHASE_11B_CONTEXT_STORAGE_REPORT.md
Set-Location "d:\project\laravel\app-rwnaqk\rwnaqk-backend"
git add `
  config/discovery.php `
  routes/console.php `
  Modules/Shop/app/Services/Discovery/ContextualPersonalizationScorer.php `
  Modules/Shop/app/Services/Discovery/BehavioralPersonalizationService.php `
  Modules/Shop/app/Services/Discovery/ProductDiscoveryService.php `
  Modules/Shop/app/Services/Discovery/CustomerContextInterestService.php `
  Modules/Shop/app/Services/Discovery/DiscoveryBatchIngestService.php `
  Modules/Shop/app/Services/Discovery/DiscoveryBatchAggregatorService.php `
  Modules/Shop/app/Http/Controllers/Api/DiscoveryPrivacyApiController.php `
  Modules/Shop/tests/Feature/ContextAwareMultiInterestRankingTest.php
git commit -m "feat(discovery-v3): implement phase 11c context-aware multi-interest ranking scorer"

# 2) Frontend & Reports
Set-Location "d:\project\laravel\app-rwnaqk\rwnaqk_frontend"
git add `
  lib/modules/catalog/data/discovery_event_batch_queue.dart `
  lib/modules/catalog/providers/discovery_providers.dart `
  test/modules/catalog/data/discovery_event_batch_queue_test.dart `
  PHASE_11C_CONTEXT_RANKING_REPORT.md `
  IMPLEMENTATION_STATUS.md
git commit -m "feat(discovery-v3): harden client privacy epoch purge and add phase 11c report"
```
