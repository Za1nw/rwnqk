# RWNAQK — Generic Brand Support Report (`brands.brand_type`)

**التاريخ:** 30 ديسمبر 2026  
**النطاق:** محلي فقط (`rwnaqk` MySQL DB) — **لم تُغيَّر أوزان الخوارزمية، لم يُضَف `neutral_brand_ids` في `.env`، ولم يُنفَّذ أي نشر أو تعديل على الإنتاج.**  
**الحالة:** مكتمل ومُتحقَّق منه بالكامل (`36/36 PHPUnit PASS`, `npm run build OK`, `EXACT LIVE MATCH: PASS`).

---

## 1. ملخص التنفيذ مقابل المتطلبات الـ 9

| # | المتطلب | الحالة | الدليل الفعلي |
|---:|---|---|---|
| 1 | إضافة `brand_type` إلى جدول `brands` (`commercial` افتراضي / `generic`) | **PASS** | Migration `2026_12_30_000003_add_brand_type_to_brands_table.php` نُفّذ محلياً (`234.39ms`) مع فهرس `idx_brands_brand_type` وقيد `CHECK (brand_type IN ('commercial', 'generic'))` على MySQL + Enum [BrandType.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Enums/BrandType.php). |
| 2 | إضافة الحقل في نماذج إضافة وتعديل العلامات التجارية باللوحة مع ترجمة AR/EN | **PASS** | حقل Select واضح مع وصف في [BrandDrawerForm.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/components/brands/BrandDrawerForm.tsx)، عمود وشارة في [useBrandColumns.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/hooks/brands/useBrandColumns.tsx) و[BrandCard.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/components/brands/views/BrandCard.tsx)، وترجمات في [ar/brand.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/lang/ar/brand.php) و[en/brand.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/lang/en/brand.php). |
| 3 | الحفاظ على العلامة «خارجي» وعدم حذفها أو تغيير ارتباط أي منتج بها | **PASS** | `Brand #6` (`name = "خارجي"`, `slug = "khargy"`, `status = 1`, `brand_type = "generic"`) محفوظ بالكامل مع **جميع منتجاته المرتبطة (`71` منتجاً نشطاً)**. التوزيع الحالي: `33` `commercial` + `1` `generic`. |
| 4 | التعامل المحايد مع `generic` في التوصيات والتنويع والتجميع دون مكافأة أو عقوبة تكرار | **PASS** | في [ProductDiscoveryService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ProductDiscoveryService.php) و[BehavioralPersonalizationService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/BehavioralPersonalizationService.php): تمرير `brand_id = null` لمحركي المطابقة والتنويع فقط، مما يمنح `brandMatch = 0` ويُلغي عقوبة streak/similarity، مع استمرار تسجيل الاهتمامات بالتصنيف والجمهور (`brand_id=null, brand_key=0`). |
| 5 | ضمان استفادة العلامات `commercial` من مطابقة العلامة المرتبطة بالتصنيف والجمهور | **PASS** | مُثبت في `GenericBrandSupportTest::test_generic_brand_is_neutral_in_scoring_diversity_and_collection_while_commercial_brands_match` (العلامة التجارية الحقيقية تحافظ على مكافأة `+20%` داخل نفس التصنيف والجمهور). |
| 6 | معالجة ملفات الاهتمامات السياقية السابقة دون حذف اهتمام العميل بالتصنيف | **PASS** | في [CustomerContextInterestService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/CustomerContextInterestService.php) و[CustomerInterestService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/CustomerInterestService.php): تحييد السجلات التي تحتوي علامة `generic` في الذاكرة إلى `(category_id, brand_key=0, audience)` مع دمج `max()` الآمن لمنع مضاعفة النقاط أو `signal_count`. تبقى السجلات الأصلية قابلة للعكس إن أُعيدت العلامة إلى `commercial`. |
| 7 | تدوير `Ranking Revision` عند تغير `brand_type` مع استمرار الترقيم للجلسات القائمة | **PASS** | [ProductContextResolver.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ProductContextResolver.php) يحسب لاحقة حتمية `-gb<hash>` (حالياً **`v1.0-ctx3-r2-gbe7f6c0`**)؛ يتغير الإصدار فوراً عبر جميع الخوادم (Cloud Run وHostinger) عند تغيير أي علامة، وتستمر الـ Cursors القديمة بالترقيم دون كسر. |
| 8 | تحميل `brand_type` باستعلام مجمّع واحد دون N+1 | **PASS** | تم القياس الفعلي عبر `DB::getQueryLog()`: **`brand_type queries per fresh discover(): 1`** (مُعاد استخدام مثيل `ProductContextResolver` الواحد طوال الطلب). |
| 9 | اختبارات التكامل والأداء والتأكد من سلامة الفلاتر والكتالوج والاهتمامات | **PASS** | فلتر `?brand_id=6` يعيد `HTTP 200` بمنتجات «خارجي» كالمعتاد؛ انظر القسم 3 و4 أدناه. |

---

## 2. أثر التغيير على النتائج الحية الفعلية (`customer_id = 3`)

- **البيانات الفعلية للعميل:** `generic brand=6 leakage in decayed profile: 0` (جميع السياقات الـ `8` الطويلة والـ `8` الحديثة محفوظة بالتصنيف والجمهور: `cat=34 brand_key=0`، `cat=45 brand_key=0`، `cat=64 brand_key=0`، بينما بقيت العلامات الحقيقية `brand_key=23` و`brand_key=4` سليمة!).
- **الإصدار النشط:** **`v1.0-ctx3-r2-gbe7f6c0`** (جلسة جديدة `2dc6e60e-56ce-4dbb-8e25-ddebcf312a3c` تجاوزت `v1.0-ctx3-r2` تلقائياً).
- **مقارنة Top 8:**
  - **قبل (`خارجي` كعلامة عادية):** `[91, 72, 88, 74, 58, 68, 57, 69]` (انحياز مصطنع لصالح «خارجي»).
  - **بعد (`خارجي` كعلامة `generic`):** **`[72, 58, 68, 80, 57, 91, 74, 88]`** (منافسة عادلة للعلامات التجارية الحقيقية `58`, `80`, `57` إلى جانب منتجات «خارجي»).
- **مطابقة API ↔ Admin Active Session:** **`EXACT MATCH: PASS`**.
- **فلتر العلامة التجارية `?brand_id=6`:** **`HTTP 200` — يعيد `5` منتجات (`limit=5`)** دون أي انقطاع.

---

## 3. نتائج الاختبارات والبناء

| الفحص | النتيجة | التفاصيل |
|---|---|---|
| **PHPUnit — `GenericBrandSupportTest`** | **`4/4 PASS`** | تحقق من CRUD، التحقق من القيم (`422` لقيمة خاطئة)، التحييد في التقييم/التنويع/التجميع، العلامات الحقيقية `+20%`، دمج الاهتمامات السابقة دون حذف أو مضاعفة، تدوير `ranking_version`، واستعلام `brand_type` واحد فقط. |
| **PHPUnit — Discovery Suite الكامل** | **`36/36 PASS` (`340 assertions`)** | شمل `DiscoveryPerformanceHardeningTest` (`3/3` بعد إزالة `$attributes` الزائد من `Brand.php`)، `V3AccuracyFollowUpTest` (`4/4`)، `ContextAwareMultiInterestRankingTest` (`5/5`)، `CustomerContextInterestStorageTest` (`6/6`)، `RecentIntentAndSessionFreshnessTest` (`4/4`)، `ContextualAdminInsightsTest` (`3/3`)، `DiversityAndExplorationTest` (`7/7`). |
| **Admin `npm run build` (Vite)** | **`exit 0` (`58.51s`)** | `5520 modules transformed` — صفر أخطاء TypeScript/JSX. |

---

## 4. قياس الأداء المنفرد (`SOLO`, كتالوج `138` فعلي، `20` جلسة)

| القياس | `p50` | `p95` | `p99` | استعلامات `brand_type` |
|---|---:|---:|---:|---:|
| **`discover()` إنشاء جلسة (`138`)** | `136.64 ms` | **`204.40 ms`** | `204.40 ms` | **`1`** |
| **`discover()` Cursor (`138`)** | `33.59 ms` | **`49.04 ms`** | `49.04 ms` | `0` (إعادة استخدام اللقطة) |

> **ملاحظة:** تم الحفاظ على `ProductDiscoveryService` دون تحميل أي بيانات علامة إضافية عند ترقيم الـ Cursor، واستعلام وحيد مفهرس على `brands.brand_type` (`~34` صفاً) عند إنشاء جلسة جديدة فقط.

---

## 5. الملفات المعدّلة / المضافة

**Backend (`rwnaqk-backend`):**
- `Modules/Shop/app/Enums/BrandType.php` *(جديد)*
- `Modules/Shop/database/migrations/2026_12_30_000003_add_brand_type_to_brands_table.php` *(جديد)*
- `Modules/Shop/app/Models/Brand.php`
- `Modules/Shop/app/Http/Requests/Brand/StoreBrandRequest.php`
- `Modules/Shop/app/Http/Requests/Brand/UpdateBrandRequest.php`
- `Modules/Shop/app/Transformers/Brand/BrandResource.php`
- `Modules/Shop/app/Observers/BrandObserver.php`
- `Modules/Shop/app/Services/Discovery/ProductContextResolver.php`
- `Modules/Shop/app/Services/Discovery/CustomerContextInterestService.php`
- `Modules/Shop/app/Services/Discovery/CustomerInterestService.php`
- `Modules/Shop/app/Services/Discovery/DiscoveryBatchAggregatorService.php`
- `Modules/Shop/app/Services/Discovery/DiscoveryBusinessEventRecorder.php`
- `Modules/Shop/app/Services/Discovery/BehavioralPersonalizationService.php`
- `Modules/Shop/app/Services/Discovery/ProductDiscoveryService.php`
- `Modules/Shop/lang/ar/brand.php`
- `Modules/Shop/lang/en/brand.php`
- `Modules/Shop/resources/assets/admin/types/brand.ts`
- `Modules/Shop/resources/assets/admin/components/brands/BrandDrawerForm.tsx`
- `Modules/Shop/resources/assets/admin/hooks/brands/useBrandColumns.tsx`
- `Modules/Shop/resources/assets/admin/lables/brandColumnLabels.tsx`
- `Modules/Shop/resources/assets/admin/components/brands/views/BrandCard.tsx`
- `Modules/Shop/tests/Feature/GenericBrandSupportTest.php` *(جديد)*
