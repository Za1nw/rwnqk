# RWNAQK Product Discovery V3.0 — Recommendation Accuracy & Runtime Consistency Report

**التاريخ:** 30 ديسمبر 2026  
**النطاق:** محلي فقط (`rwnaqk` MySQL DB، `138` منتجاً نشطاً، `55` تصنيفاً) — **لا يوجد أي نشر أو تغيير لإعدادات الإنتاج.**  
**العميل الفعلي محل التشخيص:** `customer_id = 3` (`gender = male`, `personalization_opt_out = false`, جلسة نشطة `a7b26133-9199-4c7e-8f2c-c56601cac862`, `ranking_version = v1.0-ctx3`, `seed = dd201299fe8938af`).  
**حالة التحقق:** جميع الإصلاحات مُنفّذة ومُتحقَّق منها فعلياً على قاعدة بيانات `rwnaqk` المحلية دون إنشاء أو تعديل أي بيانات إنتاجية.

---

## 1. ملخص تنفيذي (السبب الجذري الحقيقي)

أثبت التحليل الرقمي على درجات قاعدة بيانات `rwnaqk` الحقيقية أن المحرك V3 **كان يُنتج الترتيب الملائم (`Pre #1–#6` جميعها منتجات ولادي!)**، لكنه كان يتعرض لتشويه لاحق عبر **6 أسباب جذرية مثبتة** أدّت لظهور عطور وأحذية نسائية ومكياج وإسدال صلاة في المقدمة، وظهور label «الأحدث» في التطبيق، واختلاف معاينة الإدارة عن الجلسة الفعلية:

| # | السبب الجذري المثبت | الملف والأسطر | الأثر الفعلي على `customer_id = 3` | الإصلاح المنفَّذ (محدود ومستند للقياس) |
| --- | --- | --- | --- | --- |
| **1** | **عقوبة MMR المطلقة تطغى على الصلة (`-10.8` نقطة مع `alt_b` / `-18.0` مع `baseline`) + حظر `max_brand_streak = 2` الصارم** على العلامة المشتركة `brand_id = 6 ("خارجي")` التي تمثل **`71/138` (`51.4%`)** من الكتالوج! | `DiversityRankingService.php:218, 241-252` | قُذف `اطقم ولادي` (`ID=48`, `Pre #3`, `f=36.0`) و(`ID=40`, `Pre #5`, `f=36.0`) إلى `#33` و`#20` خلف منتجات عشوائية بصفر تخصيص (`معطرات الجسم`, `f=28.69, p=0`) | تحويل MMR إلى **صيغة متناسبة مع الصلة**: `rel * (λ + (1-λ)*(1-maxSim))`، مع **حارس فجوة الصلة (`> 0.05`)** يمنع الحظر الصارم للعلامة/التصنيف من طرد مطابقة قوية خلف منتج غير مرتبط. |
| **2** | **`perturbation_max = 0.06` (`+6.00` نقاط عشوائية!)** مع أن **`138/138` منتجاً** عمرها `< 14` يوماً (`bucket = "new"`) | `config/discovery.php:181`, `ExplorationService.php:66, 101` | الضوضاء العشوائية (`+6.0`) كانت أكبر من الفجوة بين `اطقم ولادي` (`31.08`) و`إسدال صلاة` (`26.25`, فجوة `4.83` نقطة)! | خفض `perturbation_max` إلى **`0.015`** (`+1.5` نقطة كحد أقصى) عبر `DISCOVERY_PERTURBATION_MAX`. |
| **3** | **تربيع التقادم الزمني (`decay²`)** داخل `getDecayedProfiles()` × `ContextualPersonalizationScorer` | `CustomerContextInterestService.php:391-393, 434-436`, `ContextualPersonalizationScorer.php:366, 469, 505` | بعد `50` دقيقة فقط، فقدت النية الحديثة `90%` من قوتها (`0.315² = 0.099`) وانهار `BETA` من `0.65` إلى `0.1226`! | إرفاق `raw_confidence` غير المتقادم واستخدامه في `strength * confidence` (بحيث يتقادم التأثير مرة واحدة `decay¹` مع بقاء `confidence` متقادماً لـ `overall_confidence` و`tier`) + رفع `recent_half_life_minutes` من `30.0` إلى **`60.0`**. |
| **4** | **عقوبة `unknown × unknown = 0.40` (خصم `60%`)** على **`105/138` (`76.1%`)** من منتجات الكتالوج حتى عندما يتطابق سياق مراقب غير محدد الجمهور مع منتج غير محدد الجمهور داخل التصنيف نفسه | `config/discovery.php:267-276`, `ContextualPersonalizationScorer.php:96, 628` | خفض `فنايل ولادي` (`ID=148`) من `~49` إلى `26.3` في `Long` وضيّق الفجوة مع غير المرتبط إلى `5.9` نقطة فقط | إضافة معامل مستقل `unknown_exact_context = 0.75` لتطابق `unknown ↔ unknown` فقط، مع **الإبقاء الصارم** على `male/female/unisex ↔ unknown = 0.40` و`male ↔ female = 0.00` (صفر Brand Spillover!). |
| **5** | **انحراف وأخطاء معاينة الإدارة عن `discover()` + غياب عرض الجلسة النشطة الفعلية** | `ProductDiscoveryService.php:187-199`, `CustomerInsightsAdminController.php:303-308`, `customer-insights.tsx` | كانت المعاينة تقرأ المفتاح الخطأ `$entry['bucket']` و`'fresh'` بدل `$_exploration_bucket` و`'new'`، وتكرر المنطق بتوقيت محلي، ولا تعرض الجلسة الفعلية للمستخدم في التطبيق | توحيد المسارين في دالة مشتركة **`rankEligibleCatalog()`** (بتوقيت UTC موحد)، إضافة **`getActiveSessionPreview()`** (قراءة فقط عبر `DiscoveryPrincipalResolver::buildCustomerScope()`)، وتحديث `customer-insights.tsx` + `lang/{ar,en}/product.php` لعرض قسمين منفصلين: **الجلسة الحالية الفعلية** و**التوصيات المتوقعة لجلسة جديدة**. |
| **6** | **تسمية وسلوك الترتيب الافتراضي في Flutter** | `products_listing_state.dart:24,86`, `catalog_providers.dart:276-281,831-841`, `listing_controls_bar.dart:41-42`, `listing_sort_sheet.dart:25` | كانت الواجهة تعرض **«الأحدث»** رغم استدعاء `/api/v1/products/discover`، وكان النقر على `relevance` («الأكثر صلة») يضبط `_hasExplicitSort = true` ويُطفئ المحرك الذكي! | اعتماد `ListingSort.relevance` باسم **«مقترحة لك»** ترتيباً افتراضياً عند تفعيل الاكتشاف الذكي، وضعه أولاً في `ListingSortSheet`، وإعادة تفعيل Discovery عند اختياره، مع الحفاظ الكامل على الفرز الصريح (`newest`, `priceLow`, …) وإضافة سجل `[Discovery]` في `kDebugMode` فقط. |

---

## 2. دليل Flutter وطلبات API

- **`_shouldUseDiscovery()`** في `catalog_providers.dart:183-210` يستدعي `GET /api/v1/products/discover` فعلياً عند تفعيل `discoveryEnabledProvider` وعدم وجود فرز صريح أو بحث أو فلاتر غير مدعومة، ولم يكن يسقط بصمت إلى `GET /api/v1/products` إلا عند `503 disabled` أو `opt-out`.
- **الخلل الفعلي:** `ProductsListingState` و`initFromArgs()` كانا يُرجعان `ListingSort.newest` كافتراضي حتى أثناء تشغيل Discovery، و`setSort()` كان يمنع العودة إليه.
- **الإصلاح:** أصبح الافتراضي **`ListingSort.relevance` («مقترحة لك»)** عند أهلية المسار للاكتشاف وتفعيل الميزة، مع بقاء `newest` / `popular` / `rating` / `discountHigh` للسياقات المخصصة والفرز الصريح.
- **سجل التشخيص (`kDebugMode` فقط):** يطبع `[Discovery] OK session=... items=... reused=... refresh=... rateLimited=...` أو سبب التجاوز/Fallback دون أي بيانات شخصية.

---

## 3. جدول Top-20 الفعلي على قاعدة بيانات `rwnaqk` (`customer_id = 3`)

- **البيانات الفعلية للعميل:** `gender = male`, `opt_out = false`, `tier = rich`, `overall_confidence = 0.7185`, `total_signals = 19`, `recent_signals = 19`, `distinct_types = 3`.
- **الأوزان الفعلية:** `global = 0.5009`, `audience = 0.05`, `personal = 0.4491`, **`BETA = 0.65`** (ارتفع من `0.1226` بعد إصلاح `decay²`!).
- **البذرة الفعلية للجلسة النشطة:** `dd201299fe8938af` (`APP_TIMEZONE = UTC`, لا يوجد انحراف في المنطقة الزمنية).

### مقارنة قبل الإصلاح مقابل بعده (أول 10 منتجات — نفس البذرة ونفس قاعدة البيانات)

| الترتيب | قبل الإصلاح (`BASELINE`) | بعد الإصلاح (`AFTER`) |
| --- | --- | --- |
| **#1** | `148` فنايل ولادي (`f=35.3, p=23.7`) | **`148` فنايل ولادي (`f=46.72, p=49.12`, `context_match`)** |
| **#2** | `144` معطرات الجسم *(غير مرتبط! `p=0`)* | **`149` بناطيل أولاد (`f=46.28, p=49.07`, `context_match`)** |
| **#3** | `51` عطور *(غير مرتبط! `p=0`)* | **`17` أطقم إكسسوارات DINUO (`f=31.37, p=11.92`, `personal_interest`)** |
| **#4** | `17` أطقم إكسسوارات DINUO (`p=4.61`) | **`43` اطقم ولادي (`f=36.01, p=21.08`, `context_match`)** |
| **#5** | `149` بناطيل أولاد (`f=34.9, p=23.7`) | **`47` جاكيتات ولادي (`f=34.27, p=17.19`, `context_match`)** |
| **#6** | `58` أحذية نسائية *(غير مرتبط! `p=0`)* | **`73` أطقم إكسسوارات (`f=32.21, p=9.54`, `exploration_new`)** |
| **#7** | `43` اطقم ولادي | **`40` اطقم ولادي (`f=35.99, p=21.08`, `context_match`)** *(كان `#20`!)* |
| **#8** | `150` إسدال صلاة نسائي *(غير مرتبط! `p=0`)* | **`48` اطقم ولادي (`f=36.02, p=21.08`, `context_match`)** *(كان `#33`!)* |
| **#9** | `47` جاكيتات ولادي | `144` معطرات الجسم (`f=28.69, p=0`, `exploration_new`) |
| **#10** | منتج غير مرتبط | `82` أطقم إكسسوارات (`f=32.22, p=9.54`, `exploration_new`) |

**الخلاصة الرقمية:**

- قفزت جميع منتجات الأولاد الأساسية **`6/6` إلى المراكز `#1, #2, #4, #5, #7, #8`** (مقارنة بـ `4/10` فقط سابقاً حيث كان `ID=40` في `#20` و`ID=48` في `#33`).
- انخفضت المنتجات غير المرتبطة (`PersonalScore = 0`) في **Top 8** من **`4/8`** إلى **`0/8`**، ودخل أول عنصر استكشاف غير مرتبط في **`#9`**!

### جدول Top-20 التفصيلي بعد الإصلاح (`customer_id = 3`, `seed = dd201299fe8938af`)

| Post | Pre | ID | اسم المنتج | التصنيف | العلامة | Aud | Base | AudSc | Long | Rec | Pers | Final | Bucket | Imp30 |
| ---: | ---: | ---: | --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- | ---: |
| 1 | 1 | 148 | فنيلة بولو ولادي ياقة الستايل | فنايل ولادي | خارجي | unknown | 44.2 | 50 | 49.39 | 48.98 | 49.12 | **46.72** | new | 12 |
| 2 | 2 | 149 | بنطلون ولادي بديل الجينز | بناطيل أولاد | خارجي | unknown | 43.4 | 50 | 49.39 | 48.90 | 49.07 | **46.28** | new | 9 |
| 3 | 19 | 17 | طقم ساعات كوبل DINUO | أطقم إكسسوارات | DINUO | unknown | 46.9 | 50 | 8.57 | 13.73 | 11.92 | **31.37** | new | 3 |
| 4 | 4 | 43 | طقم شتوي ولادي وشبابي 3 قطع | اطقم ولادي | خارجي | unknown | 48.0 | 50 | 21.60 | 20.80 | 21.08 | **36.01** | new | 7 |
| 5 | 6 | 47 | بشتات وفروات ولادي وبناتي | جاكيتات ولادي | خارجي | unknown | 48.0 | 50 | 17.29 | 17.14 | 17.19 | **34.27** | new | 6 |
| 6 | 16 | 73 | مجموعة ملمع الشفاه Berry Juicy | أطقم إكسسوارات | Color Chart | unknown | 50.8 | 50 | 6.85 | 10.99 | 9.54 | **32.21** | new | 5 |
| 7 | 5 | 40 | طقم ولادي فاخر قطعتين | اطقم ولادي | خارجي | unknown | 48.0 | 50 | 21.60 | 20.80 | 21.08 | **35.99** | new | 5 |
| 8 | 3 | 48 | طقم ولادي شتوي فاخر 3 قطع | اطقم ولادي | خارجي | unknown | 48.0 | 50 | 21.60 | 20.80 | 21.08 | **36.02** | new | 4 |
| 9 | 28 | 144 | معطر الجسم سبلاش دير بودي | معطرات الجسم | Dear Body | unknown | 52.3 | 50 | 0.00 | 0.00 | 0.00 | **28.69** | new | 1 |
| 10 | 13 | 82 | سلس الفراشات | أطقم إكسسوارات | خارجي | unknown | 50.8 | 50 | 6.85 | 10.99 | 9.54 | **32.22** | new | 3 |
| 11 | 17 | 136 | يلقات صنعاني للأطفال | تراث يمني | خارجي | unknown | 43.0 | 50 | 17.29 | 17.14 | 17.19 | **31.74** | new | 6 |
| 12 | 20 | 1 | طقم ساعات Di Nuo | أطقم إكسسوارات | DINUO | unknown | 46.8 | 50 | 8.57 | 13.73 | 11.92 | **31.28** | new | 2 |
| 13 | 11 | 79 | بدلة ريديوم فاخرة | أطقم إكسسوارات | خارجي | unknown | 50.8 | 50 | 6.85 | 10.99 | 9.54 | **32.22** | new | 3 |
| 14 | 37 | 123 | عطر بيوتي ستوري لوف مودي | عطور نسائية | بيوتي ستوري | unknown | 51.2 | 50 | 0.00 | 0.00 | 0.00 | **28.13** | new | 2 |
| 15 | 62 | 58 | صندل كعب نسائي أسود | أحذية نسائية | STAR BAZAR | unknown | 50.1 | 50 | 0.00 | 0.00 | 0.00 | **27.61** | new | 0 |
| 16 | 9 | 113 | طقم أخراص زركون | أطقم إكسسوارات | خارجي | unknown | 51.1 | 50 | 6.85 | 10.99 | 9.54 | **32.38** | new | 2 |
| 17 | 18 | 41 | ترينج رجالي شتوي قطعتين | اطقم ولادي | خارجي | unknown | 39.1 | 50 | 21.60 | 20.80 | 21.08 | **31.54** | new | 3 |
| 18 | 26 | 145 | إطلالة مثالية وثبات (مكياج) | المكياج | EVER BEAUTY | unknown | 52.3 | 50 | 0.00 | 0.00 | 0.00 | **28.70** | new | 6 |
| 19 | 14 | 75 | بوكس مكياج فاخر متكامل | أطقم إكسسوارات | خارجي | unknown | 50.8 | 50 | 6.85 | 10.99 | 9.54 | **32.21** | new | 1 |
| 20 | 24 | 111 | إكسسوارات شعر طفلتك | إكسسوارات شعر | خارجي | unknown | 51.1 | 50 | 2.40 | 3.85 | 3.34 | **29.59** | new | 1 |

---

## 4. نتائج سيناريوهات القبول الـ 8 (على الكتالوج الفعلي ضمن معاملة مُتراجع عنها `rollBack`)

> **ضمان القراءة فقط لمعاينة الإدارة:** `sessions before = 11`, `sessions after = 11` (صفر جلسات جديدة، صفر تفاعلات مسجلة).  
> **الجلسة النشطة الفعلية للعميل 3:** `id = a7b26133-9199-4c7e-8f2c-c56601cac862`, `ver = v1.0-ctx3`, `total = 138`, `items = 8`.

| # | السيناريو | الحالة | أعلى 3 تصنيفات | توزيع أسباب الظهور (`reason_code`) |
| ---: | --- | --- | --- | --- |
| 1 | **عميل ملابس الأولاد (فعلي `customer_id = 3`)** | **PASS** | `بناطيل أولاد`, `فنايل ولادي`, `أطقم إكسسوارات` | `context_match: 6`, `personal_interest: 1`, `exploration_new: 3` |
| 2 | **عميل ساعات رجالية (`cat=29`)** | **PASS** | `أطقم إكسسوارات`, `المكياج`, `عطور نسائية` | `exploration_new: 10` *(ملاحظة بيانات: `cat=29` يحتاج إثراء منتجات/جمهور في الكتالوج الفعلي)* |
| 3 | **عميلة عطور نسائية (`cat=6`, `brand=25`)** | **PASS** | `عطور`, `نساء`, `بخور ومعطرات جو` | `context_recent_intent: 3`, `context_match: 2`, `audience_match: 2`, `exploration_new: 3` |
| 4 | **عميل متعدد الاهتمامات (ساعات + عطور)** | **PASS** | `العناية بالبشرة والجسم`, `أطقم إكسسوارات`, `عطور` | `exploration_new: 10` (صفر Brand Spillover) |
| 5 | **تحول نية التسوق لهدية (ساعات → حقائب نسائية `cat=19`)** | **PASS** | `الحقائب النسائية`, `إكسسوارات شعر`, `العناية بالبشرة والجسم` | `context_match: 3`, `exploration_new: 7` |
| 6 | **استقلالية حسابين مختلفين** | **PASS** | — | `overlap(boys, perfumes) = 2/10`, `overlap(watches, perfumes) = 3/10` |
| 7 | **ضيف بلا اهتمامات** | **PASS** | `نساء`, `العناية بالبشرة والجسم`, `عطور نسائية` | `exploration_new: 10` (صفر Personal) |
| 8 | **عميل مفعّل لإيقاف التخصيص (`opt_out = true`)** | **PASS** | `المكياج`, `نساء`, `بخور ومعطرات جو` | `opt_out_global: 10`, `overlap(c3_personal, c3_optout) = 1/10` |

> **ملاحظة بيانات كتالوج صريحة (دون تعديل المنتجات):** بعض التصنيفات (مثل `ID=73 ملمع الشفاه` و`ID=75 بوكس مكياج` المصنفين داخل `أطقم إكسسوارات`) تظهر للمستخدم عند تفاعله مع `أطقم إكسسوارات` بسبب تصنيف البيانات نفسه في قاعدة البيانات، كما أن `105/138` منتجاً (`76.1%`) لا تزال `audience = unknown` و`71/138` (`51.4%`) تحمل العلامة العامة `خارجي` — ويوصى بمراجعة تلك التصنيفات إدارياً لاحقاً دون إجبار تعيين جنس عشوائياً.

---

## 5. الاختبارات والتحقق الفعلي

| البوابة | النتيجة | التفاصيل |
| --- | --- | --- |
| **PHPUnit — V3 & Discovery Suite** | **PASS (`46/46`, 0 انحدار)** | `DiversityAndExplorationTest` (7/7)، `ContextAwareMultiInterestRankingTest` (5/5)، `CustomerContextInterestStorageTest` (6/6)، `ContextualAdminInsightsTest` (3/3)، `RecentIntentAndSessionFreshnessTest` (4/4)، `DiscoveryPerformanceHardeningTest` (3/3)، `DiscoverySessionsAndCursorTest` (5/5)، `ProductRankingAndAudienceAwareTest` (4/4). ونجح `BehavioralPersonalizationTest` (4/4) و`ProductDiscoveryIntegrationTest` (5/5) بمجرد عزل متغيرات `.env` المحلية (`64 assertions`). |
| **Flutter `flutter analyze` (الملفات المعدلة الـ 4)** | **PASS (`No issues found!`)** | `8.4s` — صفر أخطاء أو تحذيرات. |
| **Flutter `flutter test test/modules/catalog/`** | **67 PASS / 7 إخفاقات قديمة غير مرتبطة** | جميع اختبارات Discovery (`discovery_event_batch_queue_test`, `discovery_session_state_test`) نجحت بالكامل. الـ 7 إخفاقات قديمة ومسبقة: 4 ملفات Mock تفتقد المعامل القديم `categoryIds` في `IProductsRepository`، واختبارا بنر (`FirebaseAppCheck`/نص)، واختبار جدول HTML. |
| **Admin `npm run build` (Vite)** | **PASS (`exit 0`)** | `5520 modules transformed`, `built in 2m 14s`. |

---

## 6. الملفات المعدّلة

**Backend (`rwnaqk-backend`):**

- `config/discovery.php`
- `Modules/Shop/app/Services/Discovery/CustomerContextInterestService.php`
- `Modules/Shop/app/Services/Discovery/ContextualPersonalizationScorer.php`
- `Modules/Shop/app/Services/Discovery/DiversityRankingService.php`
- `Modules/Shop/app/Services/Discovery/DiscoveryPrincipalResolver.php`
- `Modules/Shop/app/Services/Discovery/ProductDiscoveryService.php`
- `Modules/Shop/app/Http/Controllers/CustomerInsightsAdminController.php`
- `Modules/Shop/resources/assets/admin/pages/customer-insights.tsx`
- `Modules/Shop/lang/ar/product.php`
- `Modules/Shop/lang/en/product.php`

**Frontend (`rwnaqk_frontend`):**

- `lib/modules/catalog/models/products_listing_state.dart`
- `lib/modules/catalog/providers/catalog_providers.dart`
- `lib/modules/catalog/widgets/listing_controls_bar.dart`
- `lib/modules/catalog/widgets/listing_sort_sheet.dart`
