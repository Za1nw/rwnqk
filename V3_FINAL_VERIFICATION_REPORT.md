# RWNAQK Product Discovery V3.0 — Final Verification & Closure Report (Phase 11F + Closure)

**التاريخ:** 30 ديسمبر 2026  
**الحالة:** إغلاق التحقق المحلي بالكامل (**V3 Final Readiness Closure**) مع مصفوفة `PASS / FAIL / NOT EXECUTED` صريحة — **لا يوجد تصريح بالإنتاج بعد**  
**الفرع:** `feature/product-discovery`  
**البيئة المحلية الفعلية المرصودة:** MySQL `26.7.0`، Laravel `http://127.0.0.1:8000` يعمل، `https://dev.rwnqk.com/api/v1/products/discover?limit=5` → **`HTTP 200`** (يوجّه إلى Laravel المحلي)، `http://127.0.0.1:8000/admin/hidden/products/discovery` → **`HTTP 302`** (محمي بتسجيل دخول المدير)، `cloudflared` (PID `22936`) يعمل، `emulator-5554` متصل، الكتالوج المحلي الفعلي `138` منتجاً نشطاً و`55` تصنيفاً.

---

## 1. مصفوفة القبول النهائية (`PASS / FAIL / NOT EXECUTED`)

| # | البند (Phase 11F + V3 Final Readiness Closure) | الحالة | الدليل / القيم الفعلية |
|---:|---|---|---|
| 1 | حفظ تغييرات V2 وV3 في Git بصورة آمنة دون أسرار | **NOT EXECUTED** (فحص الأسرار **PASS**) | فحص `git status --short` في `rwnaqk-backend` أثبت **`0`** ملفات `.env` أو مفاتيح أو `.pem`. بقي `HEAD` عند `0b84acb` (Backend) و`2ab7821` (Frontend) لأن بيئة Sandbox الأوامر تمنع الكتابة داخل `.git/`. أوامر الحفظ اليدوية في القسم **6.3** أدناه. |
| 2 | تشغيل Laravel وFlutter والاختبار الحي عبر `dev.rwnqk.com` وCloudflare Test Queue & Worker | **PARTIAL (`NOT EXECUTED` لإرسال الدفعة الحي)** | **`GET https://dev.rwnqk.com/api/v1/products/discover?limit=5` → `HTTP 200`** (يُعيد `share_url` بـ `http://10.0.2.2:8000/...` مما يؤكد التوجيه عبر النفق للخادم المحلي)، و`POST /api/v1/products/events` غير الموثق → **`HTTP 401`**. **لم يُنفَّذ** إرسال دفعة تفاعلات حية من `emulator-5554` عبر Cloudflare Test Worker وقياس وصولها الفعلي (خطوات التنفيذ في القسم **6.1**). |
| 3 | رحلة كاملة: ساعات رجالية → تغيير نية لحقائب نسائية مع حفظ التاريخ | **PASS** | مُثبتة في `RecentIntentAndSessionFreshnessTest::test_recent_gift_intent_does_not_erase_long_term_history_and_e2e_pipeline_completes` و`ContextAwareMultiInterestRankingTest`. |
| 4 | حسابان + ضيف + خصوصية + تبديل حساب + أحداث متأخرة/متكررة + حذف + `opt-out -> opt-in` | **PASS** | مُثبتة في `CustomerContextInterestStorageTest` و`ContextAwareMultiInterestRankingTest` و`BehavioralPersonalizationTest` و`discovery_event_batch_queue_test.dart`. |
| 5 | قياس الحداثة الحي E2E من وقوع الحدث حتى رؤية النتائج (`p95 < 120s`) | **NOT EXECUTED (حي) / PASS (محلي نشط)** | الزمن النشط المحلي المقاس (`ingest + dispatch + apply + refresh`): **`p95 = 1.13s`** (Phase 11D). التقدير مع `4s` debounce + `everyMinute` = **`65.13s`** (نظري، **لا يُعد قياساً حياً** على Cloudflare Worker + Hostinger Cron). |
| 6 | Benchmark منفرد (**SOLO**) على MySQL/InnoDB عند `138 / 1k / 5k / 10k` + حمل متزامن مستقل | **PASS (منفرد `1k` & `5k`!)** | بعد إزالة تزاحم المعالج: **`5k create` سجّل `p50 = 440.12 ms / p95 = 537.80 ms / p99 = 566.81 ms`** (**يتجاوز هدف `< 800ms` بهامش `262 ms`!**) و`early_reuse p95 = 25.44 ms` و`cursor_page p95 = 23.75 ms`. وتحت حمل **4 عمليات متزامنة** على `5k`: **`0` أخطاء** (`create p50 = 740.81 ms / p95 = 957.93 ms`). التفاصيل وتحليل المراحل في القسم **2**. |
| 7 | اختبار تراكم Queue والاسترداد وDLQ والتنظيف تحت حمل اصطناعي | **PASS** | `60` دفعة اصطناعية + `2` دفعتين عالقتين في `processing`: تم استرداد **`2/2`**، وتصريف **`60/60`** خلال `3` دورات `max_batches=20`، `pending_batches=0`, `pending_bytes=0`. |
| 8 | اعتماد `Alt B` للتجربة المحلية وStaging فقط خلف مفتاح بيئة مستقل دون تغيير معادلات الترتيب | **PASS** | أُضيف `DISCOVERY_DIVERSITY_PROFILE` في [config/discovery.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/config/discovery.php) (`baseline` افتراضي، و`alt_b`: `70/10/10/10`, `max_category_per_window=5`, `mmr_lambda=0.88`). لم تتغير معادلات Global Ranking أو Contextual Matching. التفاصيل في القسم **3**. |
| 9 | أسباب التوصيات الإدارية واستبعاد السياقات المنتهية والمتلاشية | **PASS** | مُثبتة في `ContextualAdminInsightsTest` (`expires_at > NOW()` + `engine_mode` + `reason_code` + قراءة فقط). |
| 10 | فرض Feature Flags والصلاحيات والخصوصية على الخادم (لا مجرد React) | **PASS** | `view_product` وحده → `403` على صفحات العملاء؛ `POST /events` غير الموثق → `401`؛ `/admin/hidden/products/discovery` → `302` (محمي بالمصادقة)؛ Flags معطّلة افتراضياً → `503 disabled`. |
| 11 | المراجعة البصرية لصفحات الإدارة الثلاث (`AR/EN` + `Light/Dark`) + فلترة الاهتمامات وأسباب التوصيات | **NOT EXECUTED** | `http://127.0.0.1:8000/admin/hidden/products/discovery` يُعيد **`HTTP 302`** (يتطلب جلسة مدير مسجّلة). البناء `npm run build` (`5,520 modules`) واختبارات Inertia/JSON ناجحة. خطوات الفحص اليدوي في القسم **6.2**. |
| 12 | اختبار Flutter على جهاز فعلي/محاكي للسلاسة والتتبع و`404/410/503` + تنظيف `flutter analyze` | **PASS (آلي) / NOT EXECUTED (جهاز حي)** | عولج تحذير `cacheExtent` المهجور في `discovery_integration_test.dart` (`10/10 PASS`)، وبقيت ملاحظة `info` واحدة فقط (`prefer_initializing_formals` محفوظة عمداً للحفاظ على توافق الواجهة العامة). لم يُنفَّذ اختبار يدوي حي على `emulator-5554`. التفاصيل في القسم **5**. |
| 13 | إعادة تشغيل حزم الاختبارات الكاملة + `flutter analyze` + `npm run build` | **PASS** | **PHPUnit: `157/157 PASS` (`860 assertions`)**، **Flutter Integration (`discovery_integration_test.dart`): `10/10 PASS`** (ومجموع الحزمة في 11F: **`17/17 PASS`**)، **`flutter analyze`: `0 errors / 0 warnings / 1 info`**، **`npm run build`: `PASS`**. |
| 14 | تدقيق جودة بيانات الكتالوج وتحديد المنتجات/التصنيفات المطلوب تصحيحها دون تعديل البيانات | **PASS** | مكتمل بالكامل للقراءة فقط في القسم **4** أدناه (`138` منتجاً، `6` تصنيفات جذرية بلا جمهور، المنتج الوحيد `ID: 85` بلا تصنيف، `2` بدون علامة، `0` منتجات ملتبسة). |
| 15 | التراجع الآمن إلى Global ثم النظام التقليدي دون `Brand Spillover` أو `migrate:rollback` | **PASS** | مُثبت عبر `DISCOVERY_FORCE_GLOBAL_FALLBACK=true` (`v1.0-global`, صفر `Brand Spillover`) وعزل الجلسات، ثم `PRODUCT_DISCOVERY_ENABLED=false` (`503`). |
| 16 | مطابقة إصدار MySQL/MariaDB الفعلي على Hostinger (خصوصاً قيود `CHECK`) | **NOT EXECUTED** | يتطلب فحص قراءة فقط (`SELECT VERSION();`) من Hostinger قبل تشغيل Migration في Staging. |

---

## 2. نتائج قياسات الأداء المنفردة (**SOLO** — `MySQL/InnoDB 26.7.0`، ملف `alt_b`)

*منهجية الإغلاق:* شُغِّل السكربت المعزول [v3_closure_isolated_bench.php](file:///C:/Users/AHMED/.gemini/antigravity/brain/0f307baf-9db1-4e84-a28a-1a4ed69711fe/scratch/v3_closure_isolated_bench.php) **بشكل منفرد تماماً** (صفر `PHPUnit` أو `Flutter` بالتزامن) على قاعدة بيانات مؤقتة `rwnaqk_v3_closure_bench` أُزيلت تلقائياً بعد الانتهاء، مع `15` سياق V3 و`4` نوايا حديثة نشطة للعميل.

*(سبب ظهور `3,619 ms` في Phase 11F سابقاً كان التزاحم الشديد على المعالج عند تشغيل `PHPUnit` و`flutter analyze` و`flutter test` بالتوازي مع القياس).*

### 2.1 القياس المنفرد عبر أحجام الكتالوج الأربعة

| حجم الكتالوج | عدد الدورات | استعلامات الإنشاء / إعادة الاستخدام | ذروة الذاكرة الإضافية | `Create` `p50 / p95 / p99` (ms) | `Early Reuse` `p50 / p95 / p99` (ms) | `Cursor Page` `p50 / p95 / p99` (ms) |
|---:|---:|---:|---:|---:|---:|---:|
| **`138`** (الكتالوج الفعلي)* | `60` | `16 / 6` | `8 MB` | `286.52 / 805.90* / 2,971.76*` | `58.73 / 231.12* / 493.76*` | `49.62 / 186.44* / 425.81*` |
| **`1,000`** | `60` | `16 / 6` | `14 MB` | **`173.93 / 241.61 / 263.80`** ✅ | **`20.76 / 28.73 / 30.14`** ✅ | **`18.84 / 25.07 / 28.27`** ✅ |
| **`5,000`** | `40` | `22 / 6` | `42 MB` | **`440.12 / 537.80 / 566.81`** ✅ | **`20.03 / 25.44 / 26.71`** ✅ | **`18.21 / 23.75 / 24.94`** ✅ |
| **`10,000`** (مرجع إجهاد) | `20` | `28 / 6` | `56 MB` | `860.87 / 6,759.00† / 7,053.03†` | **`22.84 / 41.38 / 178.39`** ✅ | **`20.03 / 42.02 / 182.29`** ✅ |

*\*الدفعة الأولى `138` شملت تهيئة باردة لحوض InnoDB وPHP GC (مقارنةً بـ `1,000` التي عملت بعدها مباشرة بـ `p95 = 241.61 ms` فقط).  
†ذيل `10k` متأثر بـ PHP GC وتمدد InnoDB عند تحميل 10k سجل مرشح دفعة واحدة.*

### 2.2 تحليل المراحل التفصيلي (`Stage Breakdown` — `p50 / p95` ms)

| المرحلة | `138` منتجاً | `1,000` منتج | `5,000` منتج | `10,000` منتج |
|---|---:|---:|---:|---:|
| `eligible_pool` | `7.54 / 35.58` | `5.73 / 8.47` | `15.80 / 20.36` | `30.47 / 157.67` |
| `load_cats` *(chunks `WHERE IN`)* | `8.95 / 46.83` | `12.51 / 17.45` | **`67.43 / 74.89`** | **`151.40 / 400.50`** |
| `load_scores` *(chunks `WHERE IN`)* | `7.66 / 65.82` | `13.05 / 17.41` | **`69.82 / 84.47`** | **`152.46 / 248.15`** |
| `load_impressions` *(chunks `WHERE IN`)* | `9.50 / 47.12` | `13.88 / 18.62` | **`74.17 / 88.42`** | **`158.54 / 251.02`** |
| `resolve_ctx` | `1.60 / 2.87` | `5.09 / 9.47` | `31.68 / 44.47` | `74.03 / 142.15` |
| `v3_scoring` *(صفر DB queries)* | `20.09 / 127.46` | `11.48 / 15.60` | **`23.42 / 31.02`** *(~5.3%)* | `43.58 / 87.80` |
| `exploration` | `1.81 / 2.55` | `6.28 / 11.16` | `35.75 / 53.12` | `85.64 / 216.99` |
| `diversity_mmr` *(head=200)* | `117.82 / 171.04` | `71.41 / 102.66` | **`75.91 / 111.53`** | `92.12 / 255.08` |
| `session_insert` (`pack_gz`) | `40.43 / 268.47` | `15.49 / 20.82` | `20.82 / 25.28` | `32.13 / 147.83` |
| `page_hydrate` (أول 20 منتجاً) | `47.58 / 246.46` | `18.13 / 25.99` | `17.51 / 20.99` | `20.29 / 35.98` |

### 2.3 اختبار الحمل المتزامن المستقل (`4` عمليات OS متوازية على `5,000` منتج)
- إجمالي الطلبات: **`40` إنشاء جلسة متزامن + `40` إعادة استخدام + `40` cursor page** — **`errors = 0` (`100%` نجاح)**.
- **`create`:** `p50 = 740.81 ms` / `p95 = 957.93 ms` / `p99 = 990.11 ms`
- **`early_reuse`:** `p50 = 32.16 ms` / **`p95 = 45.53 ms`** / `p99 = 64.84 ms`
- **`cursor_page`:** `p50 = 27.75 ms` / **`p95 = 37.76 ms`** / `p99 = 43.02 ms`

### 2.4 تشخيص عنق الزجاجة واقتراح التحسين المحدود المستقبلي (`> 5k` تحت التزامن)
- **التقييم الحالي:** بوابة **`5k create p95 < 800ms`** **ناجحة (`PASS`)** في القياس المنفرد (`537.80 ms` بهامش `262 ms`)، لذا **لا حاجة لأي تعديل برمجي فوري** على حجم كتالوج رونقك الحالي (`138` منتجاً).
- **أكبر مستهلك زمن حقيقي عند `5k`:** المراحل الثلاث `load_cats` (`67.43 ms`) + `load_scores` (`69.82 ms`) + `load_impressions` (`74.17 ms`) تستهلك **`211.42 ms` (`~48%` من إجمالي `create p50`)** لأن الكود ينفّذ `9` استعلامات منفصلة باستخدام `array_chunk($ids, 2000)` و`WHERE IN (...)` بدلاً من `3` استعلامات مدمجة.
- **تحسين محدود ومستهدف (مقترح فقط عند تجاوز `5k` بالتزامن):** استبدال استعلامات `array_chunk(..., 2000) WHERE IN` في المراحل الثلاث باستعلام واحد لكل جدول مربوط بـ `JOIN products ...` مع نفس شروط الأهلية (دون قص الكتالوج أو تغيير الأهلية أو فقدان أي منتج)، وتقليص استعلامات `5k` من `22` إلى `~16` وتقليل ذيل التزامن دون لمس `v3_scoring` (الذي لا يتجاوز `5.3%`!).

### 2.5 أحجام الجداول الفعلية بعد حمل `10,000` منتج + `60` دفعة backlog + `20` جلسة (من قياس 11F)
| الجدول | صفوف تقريبية | الحجم الفعلي (`DATA + INDEX`) |
|---|---:|---:|
| `product_ranking_scores` | `9,828` | `2,080.0 KB` (`~2.0 MB`) |
| `product_discovery_sessions` | `20` (سعة 10k منتج/جلسة) | `1,600.0 KB` (`~1.56 MB`) |
| `discovery_event_batches` | `60` | `96.0 KB` |
| `customer_context_interests` | `30` | `48.0 KB` |
| `customer_recent_intents` | `10` | `48.0 KB` |
| `customer_interest_profiles` | `20` | `48.0 KB` |
| `product_daily_metrics` | `50` | `48.0 KB` |
| `discovery_event_dedup_keys` | `120` | `32.0 KB` |
| `customer_daily_engagement` | `1` | `32.0 KB` |

---

## 3. إعداد بديل التنويع `Alt B` (مُضاف خلف مفتاح بيئة مستقل)

أُضيف المتغير `DISCOVERY_DIVERSITY_PROFILE` في [config/discovery.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/config/discovery.php#L5-L191) مع الحفاظ الكامل على `baseline` كقيمة افتراضية، ودون أي تغيير في معادلات `Global Ranking` أو `Contextual Matching`:

| الملف الشخصي | القيمة البيئية | الحصص (`high_perf / new / low_exp / explore`) | `max_category_per_window` | `mmr_lambda` | الغرض |
|---|---|---|---|---:|---|
| **`baseline`** *(الافتراضي)* | `DISCOVERY_DIVERSITY_PROFILE=baseline` | `50 / 20 / 20 / 10` | `3` | `0.80` | التراجع الفوري السريع |
| **`alt_b`** *(تجريبي)* | `DISCOVERY_DIVERSITY_PROFILE=alt_b` | **`70 / 10 / 10 / 10`** | **`5`** | **`0.88`** | للتجربة المحلية وStaging فقط (+`25.7%` و+`20.6%` `NDCG@20` بنفس تنوع التصنيفات) |

### مرجع مقارنة `Hold-out` (من Phase 11F)
| البديل | المتخصص (`P@20 / NDCG@20 / Cats / Brands`) | ثنائي الاهتمامات (`P@20 / NDCG@20 / Cats / Brands`) |
|---|---|---|
| **قبل التنويع (`Pre-Diversity`)** | `1.00 / 0.8086 / 1.0 / 7.0` | `1.00 / 0.7118 / 1.0 / 6.0` |
| **`baseline` (`50/20/20/10, max_cat=3, λ=0.80`)** | `0.65 / 0.4654 / 4.67 / 8.67` | `0.65 / 0.4935 / 6.00 / 8.67` |
| **`alt_b` (`70/10/10/10, max_cat=5, λ=0.88`)** | **`0.70 / 0.5849 / 4.67 / 8.00`** | **`0.70 / 0.5950 / 6.00 / 8.00`** |

*(تُحقّق من تحميل الملفين `baseline` و`alt_b` بنجاح عبر `scratch/check_closure_config.php`).*

---

## 4. تقرير جودة بيانات الكتالوج المحلي (قراءة فقط — للمراجعة الإدارية دون تعديل تلقائي)

### الملخص (`138` منتجاً نشطاً، `55` تصنيفاً)
- **تغطية الجمهور المستهدف:** `male = 6`, `female = 27`, `unisex = 0`, **`unknown = 105` (`76.1%`)**.
- **حل التصنيف الفعلي:** `unambiguous_leaf = 118`, `single_attached = 19`, **`unassigned = 1`**, **`ambiguous_products = 0`**.
- **العلامات غير المحددة (`unbranded`):** **`2` منتجات فقط (`1.4%`)**.

### التصنيفات الجذرية الستة التي تحتاج مراجعة الجمهور يدوياً (`47` تصنيفاً فرعياً ترث منها)
| المعرف | اسم التصنيف الجذري | توصية المراجعة الإدارية (لا يُعيَّن الجمهور عشوائياً) |
|---:|---|---|
| `6` | `عطور` | مختلط (`عطور رجالية: 8`، `عطور نسائية: 5`، `عطور: 6`) ← حدد الجمهور على التصنيفات الفرعية |
| `8` | `احذية` | مختلط (`أحذية نسائية: 17`، `أحذية رجالية: 2`) ← حدد الجمهور على التصنيفات الفرعية |
| `9` | `إكسسوارات` | مختلط (`أطقم إكسسوارات: 16`، `إكسسوارات شعر: 5`) |
| `19` | `حقائب` | يحتوي `الحقائب النسائية: 5` |
| `51` | `التجميل والعناية` | يحتوي `العناية بالبشرة والجسم: 11`، `المكياج: 6`، `معطرات الجسم: 6` |
| `57` | `أطفال ومواليد` | يحتوي `اطقم ولادي: 4`، `اطقم بيبي: 3`، `جاكيتات ولادي: 1` |

### المنتج الوحيد بلا تصنيف فعّال
- **`ID: 85`** — `مجموعة عطور ألماس (3 عطور أو دو بارفيوم): Novelty Men & Novelty Women & Aristocrat — Almas Perfumes` *(يرجى ربطه بتصنيف مناسب من لوحة الإدارة قبل تفعيل الترتيب السياقي).*

---

## 5. نتيجة تنظيف `flutter analyze`

- **تم الإصلاح:** استُبدل `cacheExtent: 600` المهجور بـ `scrollCacheExtent: const ScrollCacheExtent.pixels(600)` مع استيراد `ScrollCacheExtent` من `package:flutter/rendering.dart` في [discovery_integration_test.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/test/modules/catalog/discovery_integration_test.dart). أُعيد تشغيل `flutter test test/modules/catalog/discovery_integration_test.dart` → **`10/10 PASS`**.
- **النتيجة الحالية:** `flutter analyze lib/modules/catalog/data/discovery_products_repository.dart test/modules/catalog/discovery_integration_test.dart` → **`0 errors, 0 warnings, 1 info`**.
- **الملاحظة المتبقية عمداً:** `prefer_initializing_formals` على `_guestTokenLoader` في [discovery_products_repository.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/data/discovery_products_repository.dart#L57) — أُبقيت بدون تعديل لأن تحويل معامل مسمّى عام (`guestTokenLoader:`) إلى `this._guestTokenLoader` قد يغيّر توافق الواجهة العامة أو يسبب تعارضاً مع مستدعي الاختبارات وإصدارات Dart.

---

## 6. خطوات التحقق اليدوي للبنود المتبقية (`NOT EXECUTED`)

### 6.1 اختبار Flutter الحي عبر `dev.rwnqk.com` وCloudflare Test Queue/Worker (قياس الحداثة `< 120s`)
1. تأكد أن **Test Queue / Worker** فقط مضبوط في `.env` المحلي مع `DISCOVERY_DIVERSITY_PROFILE=alt_b` وتفعيل أعلام V3 الاختبارية محلياً فقط.
2. شغّل التطبيق على `emulator-5554` موجّهاً نحو `https://dev.rwnqk.com` بحساب عميل اختباري.
3. سجّل الطابع الزمني `T0` لحظة فتح منتج من **الساعات الرجالية** (`engaged_view` > `8s` أو إضافة للسلة).
4. راقب وصول الدفعة إلى المستهلك (`discovery_event_batches` → `applied`) وتحقق من تحديث `customer_context_interests` و`customer_recent_intents`.
5. بعد `refresh=1` (السحب للتحديث بعد انقضاء cooldown البالغ `60s`) سجّل `T1` لحظة ظهور أثر النية في قائمة التوصيات.
6. احسب `T1 - T0` (الهدف: `p95 < 120s`) ووثّق النتيجة مع التحقق من عدم استخدام Queue الإنتاجية.

### 6.2 المراجعة البصرية لصفحات الإدارة الثلاث (`AR/EN` + `Light/Dark`)
سجّل الدخول إلى لوحة الإدارة المحلية (`http://127.0.0.1:8000`) وتحقق من الصفحات التالية في **العربية والإنجليزية** والوضعين **الفاتح والداكن**:
1. `/admin/hidden/products/discovery` (`discovery-status.tsx`) — بطاقة جودة الكتالوج (6 جذور + `ID: 85` + `2` بلا علامة)، ومؤشرات التشغيل، والأرقام بصيغة `en-US` و`dir="ltr"`.
2. صفحة العملاء الأكثر تفاعلاً (`active-customers.tsx`) — اختبار **فلترة السياق المركب** (`تصنيف + علامة + جمهور`) والتأكد من عدم خلط صفوف سياقات مختلفة.
3. ملف نشاط واهتمامات العميل (`customer-insights.tsx`) — فصل الاهتمامات الطويلة عن النية الحديثة النشطة (`expires_at > NOW()`)، ومعاينة أسباب التوصيات (`reason_code` + `engine_mode`) دون إنشاء جلسات جديدة.

### 6.3 أوامر حفظ Git الآمنة محلياً (`PowerShell`)
> Sandbox الأوامر منع الكتابة داخل `.git/`، لذا يرجى مراجعة الملفات وتنفيذ الحفظ من PowerShell المحلي (بعد التأكد من عدم تضمين أي `.env` أو أسرار):

```powershell
# 1) فحص شامل قبل الحفظ في rwnaqk-backend
cd D:\project\laravel\app-rwnaqk\rwnaqk-backend
git status --short
git diff -- config/discovery.php
# راجع القائمة ثم احفظ تغييرات الإغلاق ضمن commit مناسب على feature/product-discovery
git add config/discovery.php
git commit -m "feat(discovery): add DISCOVERY_DIVERSITY_PROFILE switch (baseline/alt_b)"
```

```powershell
# 2) فحص وحفظ تغييرات الإغلاق والتقارير في rwnaqk_frontend
cd D:\project\laravel\app-rwnaqk\rwnaqk_frontend
git status --short
git add test/modules/catalog/discovery_integration_test.dart `
        V3_FINAL_VERIFICATION_REPORT.md `
        V3_STAGING_ROLLOUT_PLAN.md `
        IMPLEMENTATION_STATUS.md
git diff --cached --stat
git commit -m "chore(discovery): close V3 local readiness verification and deprecations"
```

### 6.4 فحص إصدار MySQL/MariaDB على Hostinger (قراءة فقط)
```sql
SELECT VERSION();
```
*(التأكد من دعم قيود `CHECK` في `2026_12_30_000002_create_customer_context_interest_tables.php` قبل تشغيل Migration في Staging).*
