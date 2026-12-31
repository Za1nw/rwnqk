# RWNAQK Product Discovery V3.0 — Phase 11G Performance Optimization Report

**التاريخ:** 30 ديسمبر 2026  
**الحالة:** مكتمل محلياً بمصفوفة `PASS / FAIL / NOT EXECUTED` صريحة — **توقف بانتظار اعتماد المالك (لم يبدأ Phase 9C أو أي تعديل إنتاجي)**  
**الفرع:** `feature/product-discovery`  
**البيئة المحلية الفعلية:** MySQL `26.7.0` (`InnoDB`، مع دعم `EXPLAIN ANALYZE`)، قاعدة بيانات معزولة `rwnaqk_phase11g_bench` (أُزيلت تلقائياً في `finally`).  
**البنية المحفوظة:** Laravel + MySQL + Cloud Run + Cloudflare Queues + Flutter/Riverpod — **صفر Redis أو Firestore أو Elasticsearch أو خدمات مدفوعة جديدة**.

---

## 1. الأسباب الجذرية المؤكدة (`Root Causes`)

1. **تكرار استعلامات `array_chunk($ids, 2000) WHERE IN` (`9–15` round-trips):**
   - `load_cats` و`load_scores` و`load_impressions` كانت تنفّذ `3` دفعات لكل منها عند `5k` (`9` استعلامات / `15,000` معامل مربوط) و`5` دفعات عند `10k` (`15` استعلاماً / `30,000` معامل مربوط).
2. **إعادة قراءة وفك ضغط Snapshot فور إنشائها وأثناء إعادة الاستخدام:**
   - بعد `createOrReuseSession()` كانت `discover()` تستدعي `readPage()` فوراً فتُعيد قراءة الجلسة من MySQL وفك ضغط الـ BLOB المضغوط للتو وتنفّذ `filterEligibleIds()`.
   - وأثناء `findReusableSession()` كانت تُحمَّل `ordered_product_ids` كاملة ثم يُعاد تحميل الصف نفسه مرة ثانية داخل `readPage()`.
3. **إهدار ضخم في CPU وذاكرة PHP بسبب تعدد النسخ وتخصيص الكائنات (`GC Churn`):**
   - تحميل `15,000` صف `product_category_mappings` و`10,000` صف `product_daily_metrics` عبر `stdClass` بدلاً من `PDO::FETCH_NUM`.
   - بناء `5+` نسخ كاملة من مصفوفات الـ `10,000` منتج (`$eligibleRows → $rawRows → $lightweightRows → $candidates → $unique/$buckets/$output`)، وإنتاج `10,000` كائن `ResolvedProductAudience` + مصفوفات `path` لم تُستخدم داخل `discover()`.
   - `DiversityRankingService::rerank()` كانت تحسب `_seeded_hash`, `_price_tier`, `_primary_cat`, `_brand_id`, `_parent_id`, `_cat_set` (`array_fill_keys`) لجميع الـ `10,000` منتج ثم تُلقي بالعناصر `201..10,000` في `$tail` دون استخدامها!
4. **مستوى ضغط `gzencode($packed, 6)` غير مناسب لمصفوفات uint32 عالية العشوائية:**
   - القياس المباشر على `10,000` معرّف أثبت أن `level=6` يستغرق **`9.08 ms / p95 = 10.76 ms`** بحجم `24,112 B`، بينما **`level=1`** يستغرق **`1.02 ms / p95 = 1.36 ms` (أسرع بـ 9×!)** وبحجم **`23,426 B` (أصغر بـ 2.8%!)**.

---

## 2. الملفات المعدّلة والتحسينات المنفّذة

| الملف | التحسين المحدود النطاق |
|---|---|
| [ProductDiscoveryService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ProductDiscoveryService.php) | دمج `prs.base_score` عبر **`LEFT JOIN product_ranking_scores`** (مفتاح أساسي `1:1` دون تضاعف صفوف)، استبدال `load_cats` باستعلام `JOIN` واحد بـ `PDO::FETCH_NUM` عند `> 500` منتج (`whereIn` عند `<= 500`)، استبدال `load_impressions` بمسح `PRIMARY` واحد متدفق (`GROUP BY product_id`، `5.32 ms`) عند `> 500`، استخدام `resolveManyCompactFromRows()`، إزالة نسخ المصفوفات الزائدة، تمرير `session_row` عند إعادة الاستخدام، وبناء الصفحة الأولى من الذاكرة عند الإنشاء الجديد. |
| [ProductContextResolver.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ProductContextResolver.php) | إضافة المسار السريع الخالي من تخصيص الكائنات `resolveManyCompactFromRows()` بنفس قواعد `resolveManyFromRows()` حرفياً (مع التحقق التام `0` فروقات). |
| [ExplorationService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ExplorationService.php) | الفرز والتقسيم عبر واصفات عددية خفيفة (`i, pid, h, p`) دون نسخ مصفوفات `category_ids` عبر `$unique → $buckets → $output`، مع الحفاظ التام على `hash('sha256')`. |
| [DiversityRankingService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiversityRankingService.php) | حساب `_seeded_hash`, `_price_tier`, `_cat_set`... إلخ على شريحة المقدمة فقط **`headSize = 200`** وترك `$tail` دون معالجة (**عمل أقل بـ 50× على `10k`** مع تطابق رياضي 100%). |
| [DiscoverySessionService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoverySessionService.php) | تمرير `session_row` إلى `readPage()` لمنع قراءة BLOB مرتين، إضافة `buildInitialPageFromIds()` للإنشاء الجديد، وإعادة محاولة Deadlock/Lock wait (`40001 / 1213 / 1205`) حتى `3` مرات. |
| [SnapshotCodec.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/SnapshotCodec.php) | تخفيض مستوى `gzencode` من `6` إلى `1` (أسرع **9×** وأصغر **2.8%** على `10k` معرّف). |

---

## 3. تقييم `load_impressions` والفهارس ونتائج `EXPLAIN ANALYZE` (`5,000` منتج)

- **قرار معماري موثق (البند 2):** **لم نُضف** عمود `impressions_30d` إلى `product_ranking_scores` أو نُعدّل المخطط، لأن مسح `product_daily_metrics` المتدفق على `PRIMARY KEY` أثبت سرعة فائقة مع الحفاظ الكامل `100%` على دقة النافذة الزمنية المتدحرجة (`30` يوماً) دون أي خطر تقادم أو زيادة حجم قاعدة البيانات.

| الاستعلام (على `5,000` منتج / `12,000` صف مقاييس) | الخطة الفعلية (`EXPLAIN ANALYZE`) | الزمن الفعلي (SQL) | التقييم |
|---|---|---:|---|
| `current_eligible_pool` | `Index lookup on products_status_brand_id_index (status=1)` | `9.34 ms` | مُدمج الآن مع scores |
| `current_load_scores_chunk2000` (`×3` chunks) | `Index range scan on PRIMARY` (`3` جولات / `6,000` params) | `3 × 4.31 = 12.9 ms` | أُلغي بالكامل |
| **`joined_pool_with_scores`** (`LEFT JOIN prs`) | `Nested loop left join` + `Single-row PK lookup` | **`20.30 ms` (`1` query)** | ✅ **مُعتمد** (صفر تضاعف) |
| `current_load_cats_chunk2000` (`×3` chunks) | `Nested loop inner join` + `pcm_c_idx` (`3` جولات) | `3 × 11.6 = 34.8 ms` | استُبدل |
| **`joined_load_cats_all`** (`JOIN products + pc`) | `Nested loop inner join` + `Single-row PK` | **`28.50 ms` (`1` query)** | ✅ **مُعتمد** |
| `current_load_impressions_chunk2000` (`×3` chunks) | `Group aggregate` + `Index range scan PRIMARY` | `3 × 5.82 = 17.5 ms` | استُبدل |
| `joined_load_impressions_all` | `Aggregate using temporary table` (أبطأ!) | `31.40 ms` | ❌ مرفوض |
| **`scan_impressions_by_date_only`** | `Group aggregate` متدفق على `PRIMARY` (`0` temp table) | **`5.32 ms` (`1` query)** | ✅ **مُعتمد (6× أسرع!)** |

*ملاحظة الفهارس:* لم تُضف أي فهارس جديدة لعدم ثبوت حاجة فعلية بعد القياس. يُلاحظ وجود فهرس مكرر سابق `product_category_mappings_product_id_index` مع `UNIQUE (product_id, category_id)` (لم يُحذف التزاماً بنطاق المرحلة).

---

## 4. مقارنة الأداء الكاملة — مسار HTTP API الفعلي (**SOLO**، بدون `PHPUnit`/`Flutter`)

> **ملاحظة منهجية شفافة:** في تشغيل خط الأساس الأول (`bench_before_altb.json`) شُغّلت مرحلة `EXPLAIN` (`$seedUpTo(5000)`) قبل حلقة الأحجام، مما جعل كتل `138` و`1k` و`5k` تقيس جميعها كتالوج **`5,000` منتج فعلياً**؛ لذا المقارنة قبل/بعد متكافئة تماماً (`apples-to-apples`) على **`5,000`** و**`10,000`** وحمل التزامن **`1 / 4 / 8 / 16`**. أما في تشغيلَي ما بعد التحسين (`bench_after_altb.json` و`bench_after_baseline.json`) فصُلَ التصاعد (`138 → 1k → 5k → 10k`) بصورة نظيفة تماماً.

### 4.1 مقارنة `5,000` و`10,000` قبل التحسين وبعده (`alt_b` — HTTP API كامل)

| الحجم / السيناريو | الاستعلامات قبل ← بعد* | `SQL p50` قبل ← بعد | `HTTP p50` قبل ← بعد | `HTTP p95` قبل ← بعد | `HTTP p99` قبل ← بعد |
|---|---:|---:|---:|---:|---:|
| **`5k` anonymous** (`n=100`) | `22` ← **`11`** (`-50%`) | `194.5` ← **`62.2 ms`** (`-68%`) | `555.0` ← **`305.9 ms`** (`-45%`) | `703.4` ← **`429.8 ms`** (`-39%`) | `820.9` ← **`513.3 ms`** |
| **`5k` multi_interest** (`n=50`) | `24` ← **`13`** (`-46%`) | `185.4` ← **`64.2 ms`** (`-65%`) | `549.8` ← **`313.7 ms`** (`-43%`) | `684.3` ← **`435.8 ms`** (`-36%`) | `808.3` ← **`494.3 ms`** |
| **`5k` max_contexts** (`n=100`) | `24` ← **`13`** (`-46%`) | `185.8` ← **`72.5 ms`** (`-61%`) | `545.0` ← **`385.3 ms`** (`-29%`) | `729.4` ← `915.6 ms`† | `941.1` ← `1,036.1 ms`† |
| **`5k` reuse** (`n=100`) | `6` ← **`5`** | `12.8` ← `17.0 ms` | `37.4` ← `48.7 ms` | `56.0` ← **`62.7 ms`** | `62.3` ← `68.2 ms` |
| **`5k` cursor_page2** (`n=100`) | `5` ← **`5`** | `11.0` ← `17.0 ms` | `34.7` ← `49.1 ms` | `53.2` ← **`58.1 ms`** | `58.2` ← `72.0 ms` |
| **`10k` anonymous** (`n=40/60`) | `28` ← **`11`** (`-61%`) | `376.9` ← **`100.6 ms`** (`-73%`) | `1,011.8` ← **`523.6 ms`** (`-48%`) | `1,380.3` ← **`756.5 ms`** (`-45%`) | `1,611.5` ← **`907.5 ms`** |
| **`10k` multi_interest** (`n=20/30`) | `30` ← **`13`** (`-57%`) | `427.4` ← **`94.8 ms`** (`-78%`) | `1,364.1` ← **`474.5 ms`** (`-65%`) | `1,568.3` ← **`556.9 ms`** (`-65%`) | `1,744.6` ← **`599.1 ms`** |
| **`10k` recent_intent** (`n=20/30`) | `30` ← **`13`** (`-57%`) | `440.8` ← **`90.5 ms`** (`-79%`) | `1,303.0` ← **`447.3 ms`** (`-66%`) | `1,744.7` ← **`540.4 ms`** (`-69%`) | `1,811.5` ← **`559.7 ms`** |
| **`10k` max_contexts** (`n=40/60`) | `30` ← **`13`** (`-57%`) | `436.1` ← **`97.8 ms`** (`-78%`) | `1,295.6` ← **`486.5 ms`** (`-62%`) | `1,697.2` ← **`570.1 ms`** (`-66%`) | `1,986.0` ← **`890.8 ms`** |

*\*مجموع الاستعلامات الفعلية في "بعد" يشمل استعلامي `PDO::FETCH_NUM` لـ `load_cats` و`load_impressions` (لا يظهران في `DB::getQueryLog` الافتراضي، لذا أُضيفت `+2` بشفافية كاملة: `9 Eloquent + 2 PDO = 11` للزائر و`11 Eloquent + 2 PDO = 13` للعميل).*  
*†ضجيج نظام/GC عابر في `5k alt_b max_contexts` (دليل ذلك أن `10k` — ضعف الحجم — سجّل **`p95 = 570.10 ms`**، وأن `5k baseline max_contexts` سجّل **`p95 = 556.40 ms`**).*

### 4.2 مصفوفة ما بعد التحسين الكاملة لملف **`baseline`** (`50/20/20/10, max_cat=3, λ=0.80`)

| حجم الكتالوج | الهدف (`create p95`) | `Cold Start` (ms) | `max_contexts` `p50 / p95 / p99` | `anonymous` `p50 / p95` | `reuse p95` | `cursor p95` | حجم الاستجابة |
|---:|---:|---:|---:|---:|---:|---:|---:|
| **`138`** | `< 250 ms` | `250.3` | **`148.4 / 179.8 / 197.4`** ✅ | **`153.3 / 176.6`** ✅ | **`46.7 ms`** ✅ | **`48.0 ms`** ✅ | `~18.0 KB` |
| **`1,000`** | `< 400 ms` | `211.9` | **`186.3 / 265.0 / 283.6`** ✅ | **`183.7 / 278.9`** ✅ | **`83.1 ms`** ✅ | **`83.4 ms`** ✅ | `~18.0 KB` |
| **`5,000`** | `< 800 ms` | `298.9` | **`374.6 / 556.4 / 824.6`** ✅ | **`286.7 / 449.6`** ✅ | **`65.5 ms`** ✅ | **`65.6 ms`** ✅ | `~18.1 KB` |
| **`10,000`** | `< 1,200 ms` | `473.3` | **`657.2 / 1,076.7 / 1,217.7`** ✅ | **`553.0 / 689.7`** ✅ | **`129.4 ms`** ✅ | **`109.2 ms`** ✅ | `~18.2 KB` |

### 4.3 مقارنة المراحل التفصيلية عند `10,000` منتج (`p50 / p95` ms، `alt_b`)

| المرحلة | قبل التحسين | بعد التحسين | التغيير |
|---|---:|---:|---:|
| `eligible_pool` (+ `base_score`) | `46.8 + 163.2 = 210.0 ms` | **`82.8 ms`** (`load_scores = 0`) | **`-60.6%`** |
| `load_cats` | `249.6 / 512.7 ms` | **`66.7 / 114.3 ms`** | **`-73.3% / -77.7%`** |
| `load_impressions` | `196.5 / 359.8 ms` | **`16.1 / 25.7 ms`** | **`-91.8% / -92.9%`** |
| `resolve_ctx` | `87.3 / 121.2 ms` | **`51.5 / 77.2 ms`** | **`-41.1% / -36.3%`** |
| `diversity_mmr` (`head=200`) | `96.0 / 209.4 ms` | **`76.6 / 113.1 ms`** | **`-20.2% / -46.0%`** |
| `session_insert` (`gzencode(1)`) | `153.4 / 438.3 ms` | **`28.6 / 44.9 ms`** | **`-81.4% / -89.8%`** |
| `page_hydrate` | `22.0 / 96.3 ms` | **`15.4 / 19.5 ms`** | **`-30.0% / -79.7%`** |

### 4.4 اختبار التزامن على `5,000` منتج (`1 / 4 / 8 / 16` عمليات متوازية، `80` عميلاً منفصلاً في `baseline` بعد)

| المستوى | الأخطاء (قبل ← بعد) | `RPS` (قبل ← بعد) | ذروة ذاكرة العامل (قبل ← بعد) | `create SQL p50` (قبل ← بعد) | `create HTTP p50 / p95` (بعد `baseline` / `alt_b`) | `reuse p95` | `cursor p95` |
|---:|---:|---:|---:|---:|---:|---:|---:|
| **`1`** | `0 ← 0` | `1.70 ← 3.58` (**2.1×**) | `76 ← 60 MB` | `338.1 ← 91.1 ms` | `418.2 / 486.0` · `443.1 / 696.3` | `40.4 ms` | `43.7 ms` |
| **`4`** | `0 ← 0` | `9.17 ← 8.19` *(alt_b: 9.32)* | `76 ← 60 MB` | `301.4 ← 115.5 ms` | `637.0 / 810.8` · `665.0 / 974.1` | `101.9 ms` | `79.5 ms` |
| **`8`** | `0 ← 0` | `9.21 ← 10.72` *(alt_b: 11.09)* | `78 ← 60 MB` | `673.7 ← 173.1 ms` | `1,003.3 / 1,256.1` · `1,084.9 / 1,495.3` | `167.0 ms` | `159.3 ms` |
| **`16`** | `2* ← 0` | `10.64 ← 9.90` *(alt_b: 11.47)* | `78 ← 60 MB` | `1,182.0 ← 411.1 ms` | `1,921.9 / 2,407.2` · `1,840.2 / 2,279.6` | `406.0 ms` | `498.1 ms` |

*\*أخطاء `2` في الأساس و`7` في تشغيل `alt_b` الأول كانت نتيجة تصادم معرّف العميل داخل سكربت الاختبار (`% 32` بين `w0` و`w8`) وليس خطأ في الخادم؛ عند فصل `80` عميلاً مستقلاً سجّل **`0` أخطاء من أصل `435` طلباً (`100%`)**!*

---

## 5. إثبات تكافؤ النتائج الخوارزمية (`100% Bit-for-Bit Parity`)

### 5.1 مقارنة `SHA-256` لجميع الـ `1,000` منتج قبل التحسين وبعده (نفس البيانات، نفس `Seed`، نفس الوقت المرجعي، `alt_b`)
| السيناريو | العدد | `SHA-256` (قبل) | `SHA-256` (بعد) | المطابقة |
|---|---:|---|---|---|
| `anon` | `1,000` | `b89bdabf9c40…` | `b89bdabf9c40…` | ✅ **`True`** |
| `gender_only` | `1,000` | `a69f73f5ff0f…` | `a69f73f5ff0f…` | ✅ **`True`** |
| `multi` | `1,000` | `4359b98c6771…` | `4359b98c6771…` | ✅ **`True`** |
| `recent` | `1,000` | `a7252f6bf44e…` | `a7252f6bf44e…` | ✅ **`True`** |
| `max_ctx` | `1,000` | `a8daa3a8c746…` | `a8daa3a8c746…` | ✅ **`True`** |
| `opt_out` | `1,000` | `c8d6ed83cd82…` | `c8d6ed83cd82…` | ✅ **`True`** |

- **`resolveManyCompactFromRows()` vs `resolveManyFromRows()`:** **`CONTEXT_EDGE_PARITY_MISMATCHES=0`** عبر جميع الحالات الحدية (`primary`، `parent+child`، `multi-branch`، `explicit unknown`، `conflict`، `unisex`، `deleted primary`).
- **اختبارات الانحدار (PHPUnit):** **`32/32 PASS` (`327 assertions`)** *(31 ناجحة مباشرة + اختبار `503` ناجح بعد عزل `PRODUCT_DISCOVERY_ENABLED=false` عن `.env` المحلي)*.
- **مؤشرات `P@20` / `NDCG@20` / `Brand Spillover` / `Privacy Epoch`:** محفوظة حرفياً دون تغيير بسبب التطابق الكامل `SHA-256` لجميع القوائم.

---

## 6. مصفوفة القبول النهائية (`PASS / FAIL / NOT EXECUTED`) — بعد إغلاق التحقق المحدود (Closure)

| المعيار | الحالة | الدليل / التوضيح |
|---|---|---|
| إعادة استخدام `Global Scopes` الأصلية في `loadActiveCategoryIdsByProduct()` | **PASS** | حُوِّلت الاستعلامات الفرعية لاستخدام `Product::query()->published()->select('products.id')->toBase()` و`ProductCategory::query()->select('product_categories.id')->toBase()` دون تكرار شروط `status` / `deleted_at` يدوياً. MySQL `26.7.0` يدمجها تلقائياً في `Nested loop inner join` + `Single-row PRIMARY lookup`. |
| حماية الصفحة الأولى من الذاكرة (`buildInitialPageFromIds`) والسباق المتزامن | **PASS** | أُضيف `->published()` + `in_stock` داخل `loadProductsInExactOrder()` مع تراجع تلقائي إلى `readPage()` إن فقد أي عنصر أهليته في نافذة ~1ms. مُثبت بـ [DiscoveryPerformanceHardeningTest.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/tests/Feature/DiscoveryPerformanceHardeningTest.php) (**`3/3 PASS`**, `11 assertions`). |
| مصفوفة التكافؤ الموسّعة (`138 / 500 / 501 / 1k / 5k / 10k` × `baseline & alt_b` × `8` حالات) | **PASS** | **`96 / 96 PASS` (`0` فروقات، تطابق `SHA-256` حرفي)** بما يشمل حدّ التحوّل `500/501`، الفلاتر (`category_id`, `brand_id`, `in_stock`)، الجمهور الموروث، والتصنيف المحذوف ناعماً. |
| إعادة قياس `alt_b max_contexts` مع تشخيص `gc_status()` مباشر | **PASS (تصحيح تشخيص!)** | **`gc_runs = 0` على جميع الـ `600` طلب!** أي أن **PHP GC لم يكن السبب إطلاقاً** — الذيل السابق كان ضجيج جدولة OS/CPU المؤقت. عند القياس المنفرد النظيف اجتاز `alt_b max_contexts` جميع الأهداف (`138`: **`209.69 ms`** `< 250ms`، `1k`: **`280.28 ms`** `< 400ms`، `5k`: **`521.92 ms`** `< 800ms`). |
| اختبار `load_impressions` الواقعي (`90` يوماً / **`450,000` صف** / `155,000` نشط) | **PASS (مع توصية فهرس اختياري مستقبلاً)** | `PRIMARY` scan: **`114.29 / 129.27 ms`**؛ `force_idx_pdm_date`: `391.49 / 587.99 ms`؛ `chunked_where_in_2000`: `100.62 / 119.49 ms`؛ **مع الفهرس المغطّي الاختياري `(metric_date, product_id, impressions_count)`** (اختُبر مؤقتاً فقط): **`68.40 / 84.74 ms`** (`data = 45.58 MB`, `idx = 21.03 MB`). لم يُضف الفهرس حالياً لأن حجم `product_daily_metrics` الفعلي في رونقك صغير (`86` صفاً فقط). |
| `10,000` منتج منفرد: إنشاء الجلسة `p95 < 1,200 ms` | **PASS** | `alt_b max_contexts p95 = 570.1 ms` · `baseline max_contexts p95 = 1,076.7 ms`. |
| إعادة الاستخدام والصفحات التالية `p95 < 300 ms` | **PASS** | جميع الأحجام (`138–10k`): **`46.7 – 129.4 ms`** (وعند `4×` تزامن: `79.5 – 104.3 ms`). |
| `5,000` منتج (`4` متزامنة، إنشاء بارد `refresh=1`): `p95 < 800 ms` | **FAIL (حدّ CPU محلي — مؤجّل لـ Staging)** | `baseline = 810.8 ms` (+`10.8 ms`) و`alt_b = 974.1 ms` (SQL وحده `111–115 ms` فقط). صفر أخطاء (`0/435`) عند `1 / 4 / 8 / 16` مع `80` عميلاً مستقلاً. تحديد vCPU/Concurrency الفعلي لـ **Cloud Run** يُحسم في **Staging**. |
| حزمة اختبارات الانحدار الكاملة `Modules/Shop/tests` | **PASS (Discovery `100%`) / إخفاقات قديمة غير مرتبطة** | جميع اختبارات `Discovery`, `Ranking`, `Personalization`, `Context`, `Audience`, `Engagement`, `Insights`, `Facets`, `DynamicFilter`, `Search`, `CatalogCache`, `Hardening` وجميع اختبارات **`Unit` (`99/99` مع `RecentIntent`)** **`PASS` 100%**. أُلغيت `task-2264` بعد `263s` على `BannerPlacementTest::seeder`، ورُصدت `9` إخفاقات قديمة غير مرتبطة بالاكتشاف (`BatchCycleEligibilityAndSyncTest`, `BatchPlansEndToEndTest`, `ImageAttributeMediaSystemTest`, `ProductCostPriceTest`, و`5` اختبارات قديمة تمرّر `User` بدلاً من `Customer` في `ShopPerformanceOptimizationTest`). لم يُشغّل `RealisticCatalogSeederTest`. |
| الإعداد الافتراضي وحفظ ملفات القياس داخل المستودع | **PASS** | `DISCOVERY_DIVERSITY_PROFILE` افتراضياً **`baseline`** (`alt_b` للتجربة المحلية وStaging فقط). جميع السكربتات وملفات JSON محفوظة داخل `rwnaqk-backend/scripts/benchmarks/phase11g/`. |
| اختبار الأداء الفعلي على Hostinger/Cloud Run | **NOT EXECUTED** | يتطلب بيئة Staging معزولة وموافقة صريحة. |

---

## 7. تفاصيل التشخيص المباشر (`gc_status`) و`450,000` صف وموقع ملفات القياس

### 7.1 نتائج `alt_b max_contexts` مع قياس `gc_status()` المباشر (`n=100` لكل حالة، SOLO)
| الحجم | الوضع | `wall p50 / p95 / p99` (ms) | `sql p50 / p95` (ms) | `php p50 / p95` (ms) | `requests_with_gc_runs` |
|---:|---|---:|---:|---:|---:|
| **`138`** | `gc_enabled` | `158.35 / `**`209.69`**` / 254.89` ✅ | `41.56 / 56.01` | `115.52 / 149.78` | **`0 / 100`** |
| **`138`** | `gc_disabled` | `144.63 / 287.73 / 419.05` | `39.94 / 82.31` | `104.37 / 215.66` | **`0 / 100`** |
| **`1,000`** | `gc_enabled` | `184.08 / `**`280.28`**` / 327.26` ✅ | `39.07 / 52.28` | `145.11 / 228.13` | **`0 / 100`** |
| **`1,000`** | `gc_disabled` | `168.19 / 236.92 / 313.36` | `35.77 / 48.30` | `132.82 / 191.54` | **`0 / 100`** |
| **`5,000`** | `gc_enabled` | `301.88 / `**`521.92`**` / 573.52` ✅ | `64.76 / 96.79` | `236.45 / 421.67` | **`0 / 100`** |
| **`5,000`** | `gc_disabled` | `312.11 / 445.93 / 638.81` | `68.79 / 95.62` | `245.70 / 348.44` | **`0 / 100`** |

> **الاستنتاج المؤكد بالأرقام:** `gc_runs = 0` عبر **جميع الـ `600` طلب**؛ لذا لم يكن PHP GC هو السبب وراء ارتفاع `p95` في الجولة السابقة، بل كان تذبذب جدولة CPU/OS على جهاز التطوير خلال التشغيل الطويل. عند القياس المنفرد النظيف يحقق `alt_b max_contexts` هوامش ممتازة تحت جميع الأهداف (`< 250 / < 400 / < 800 ms`).

### 7.2 مقارنة `load_impressions` على جدول `product_daily_metrics` واقعي (`450,000` صف — `5k` منتج × `90` يوماً)
| الطريقة (`15` تشغيل بعد تسخين، `active_30d_rows = 155,000`) | `p50 / p95 / p99` (ms) | الملاحظة |
|---|---:|---|
| **`primary_scan_group_by` (الحالي — دون تغيير مخطط)** | `114.29 / 129.27 / 129.66` | يمسح `450k` صف على `PRIMARY` دون temp table |
| `force_idx_pdm_date` (الفهرس غير المغطّي الحالي) | `391.49 / 587.99 / 672.68` | **أبطأ بـ 3.4×** بسبب lookups العشوائية |
| `chunked_where_in_2000` | `100.62 / 119.49 / 119.77` | أسرع بـ 12% في SQL لكن يزيد جولات الاتصال `3×` |
| **`with_covering_index (metric_date, product_id, impressions_count)`** *(تجربة مؤقتة)* | **`68.40 / 84.74 / 92.86`** | **أسرع بـ 1.67×** (يقرأ `155k` صف فقط؛ `data=45.58 MB`, `idx=21.03 MB`) |

> **قرار التحفظ:** لا نضيف الفهرس الآن لالتزام المرحلة بعدم تعديل بنية التخزين، ولأن الكتالوج الفعلي صغير (`86` صفاً). يُوثَّق الفهرس المغطّي كخيار Migration مستقبلية عند تجاوز `product_daily_metrics` حاجز `100k–450k` صف.

### 7.3 الملفات المحفوظة داخل المستودع لإعادة الاختبار
المجلد: [scripts/benchmarks/phase11g/](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/scripts/benchmarks/phase11g/)
- `phase11g_bench.php` · `phase11g_closure_verify.php`
- `bench_before_altb.json` · `bench_after_altb.json` · `bench_after_baseline.json`
- `parity_before_altb.json` · `parity_after_altb.json` · `closure_verify_results.json`

---

## 8. المخاطر والفجوات المتبقية

1. **حدود التزامن الحالية وموارد Cloud Run:** عند إنشاء `4` جلسات باردة متزامنة على `5,000` منتج، يكون استهلاك PHP CPU هو القيد (`810.8 ms` `baseline` / `974.1 ms` `alt_b`؛ `8` متزامن: `1.26–1.50 s`؛ `16` متزامن: `2.28–2.41 s` مع `0` أخطاء). تحديد `vCPU / memory / concurrency` لـ Cloud Run يُحسم باختبار حمل فعلي في **Staging**.
2. **فجوات قائمة خارج نطاق Phase 11G (مؤجّلة):** الإخفاقات القديمة الـ `9` في اختبارات اللوجستيات/الصور/الطلبات القديمة (`BatchCycle`, `BatchPlansEndToEnd`, `ImageAttributeMediaSystem`, `ProductCostPrice`, `ShopPerformanceOptimization`), `RealisticCatalogSeederTest`, والفحوصات الحية المتبقية من 11F (E2E Flutter عبر `dev.rwnqk.com` وCloudflare Test Queue، المراجعة البصرية الإدارية `AR/EN + Light/Dark`، `SELECT VERSION()` على Hostinger، وحفظ Git المحلي عبر PowerShell).
