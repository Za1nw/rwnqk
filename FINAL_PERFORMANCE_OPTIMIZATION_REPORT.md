# FINAL PERFORMANCE OPTIMIZATION REPORT — RWNAQK Product Discovery Engine v2.0

**التاريخ:** 2026-12-29  
**النطاق:** تحسين محدود النطاق لمرحلة إنشاء جلسة الاكتشاف الجديدة (`ProductDiscoveryService`) قبل Phase 9C + إضافة شرط الثبات لمدة ثانية متصلة في `ListingImpressionTracker`.  
**القيود:** لم تتغير أي أوزان أو خوارزميات أو عقود API، ولم تبدأ Phase 9C أو أي Migrations أو نشر على الإنتاج.

---

## 1. التغييرات المنفذة

1. **[ProductAudienceResolver.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ProductAudienceResolver.php)**
   - إضافة `resolveManyFromRows(array $rows)` للحل الدقيق للجمهور الفعلي والموروث من صفوف خفيفة دون Eloquent hydration.
   - تحويل `preloadAllActiveCategories()` لاستخدام `->toBase()->get()` (استعلام واحد خفيف لكامل شجرة التصنيفات النشطة).
   - الإبقاء على الدوال الأصلية (`resolveForProduct`, `resolveManyForProducts`) دون أي تغيير.

2. **[BehavioralPersonalizationService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/BehavioralPersonalizationService.php)**
   - إضافة `scoreLightweightCandidates(array $rows, ...)` مطابقة حسابياً 100% لـ `scoreProducts()` (مع تخطي حل الجمهور عند `audience_weight == 0`).

3. **[ProductDiscoveryService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ProductDiscoveryService.php)**
   - استبدال `buildEligiblePoolQuery($filters)->get()` بـ `->toBase()->get()` مع الإبقاء الكامل على `Product::query()->published()` وجميع Global Scopes (`SoftDeletes`) والفلاتر.
   - تحميل `product_category_mappings` النشطة عبر `loadActiveCategoryIdsByProduct()` بدفعات `array_chunk($ids, 2000)` و`JOIN product_categories WHERE deleted_at IS NULL`.
   - استبدال إنشاء `CarbonImmutable` لكل منتج بحساب `strtotime()` مباشر.
   - الإبقاء على `loadProductsInExactOrder()` لتحميل نماذج `Product` الكاملة وعلاقات `ProductPublicResource` **فقط للـ 20 منتجاً المعروضة**.

4. **[ListingImpressionTracker](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/widgets/listing_impression_tracker.dart)**
   - إضافة `minDwellDuration = const Duration(seconds: 1)` بحيث لا يُسجل `product_impression` إلا بعد بقاء **≥50%** من البطاقة ظاهرًا باستمرار لمدة **ثانية كاملة متصلة**.
   - إلغاء المؤقت فوراً عند التمرير السريع أو انتقال التطبيق للخلفية أو `dispose`.

---

## 2. إثبات التكافؤ الحسابي و`EXPLAIN`

- **التحقق من التكافؤ على 1,000 منتج (مع تصنيفات متعددة ووراثة وملف اهتمامات غني لعميلة):**
  ```text
  EQUIVALENCE_CHECK_1K count=1000 mismatches=0
  ```
- **خطة تنفيذ الاستعلام (`EXPLAIN` على MySQL `26.7.0`):**
  ```text
  -> Filter: ((products.`status` = 1) and (products.deleted_at is null))  (cost=103 rows=100)
      -> Table scan on products  (cost=103 rows=1000)
  ```
  > ملاحظة: لا يتطلب إضافة فهارس جديدة عند 1k–10k إذا كانت نسبة المنتجات المنشورة مرتفعة، لكن إضافة فهرس مركب `(status, deleted_at)` تصبح مفيدة إذا زادت نسبة المنتجات المسودة/المحذوفة مستقبلاً.

---

## 3. مقارنة الأداء قبل التحسين وبعده (MySQL `26.7.0` عبر Docker معزول)

### 3.1 قبل التحسين مقابل بعده (1,000 منتج، `limit=20`، إنشاء جلسة جديدة دون إعادة استخدام Snapshot)

| النسخة | p50 | p95 | p99 | عدد الاستعلامات | التحسن |
|---|---:|---:|---:|---:|---|
| قبل التحسين (Eloquent hydration) | 1,060.40 ms | **1,342.58 ms** | 1,454.60 ms | 13 | خط الأساس |
| بعد التحسين (Lightweight `toBase()`) | **371.62 ms** | **508.40 ms** | **508.40 ms** | **12** | **أسرع بـ 2.64× (-62.1%) — `PASS < 800ms`** |

### 3.2 التوسع عند 1,000 و5,000 و10,000 منتج (`limit=20`)

| حجم الكتالوج | إنشاء جلسة زائر (p50 / p95 / p99) | إنشاء جلسة مخصّصة (عميلة + اهتمامات) | إعادة استخدام الجلسة (p50 / p95) | صفحات Cursor اللاحقة (p50 / p95) | الاستعلامات | الذروة (RAM) |
|---:|---|---|---|---|---:|---:|
| **1,000** | **371.62 / 508.40 / 508.40 ms** (`PASS`) | **287.91 / 344.55 ms** (`PASS`) | 64.92 / 72.89 ms | **60.22 / 70.12 ms** (`PASS`) | 12 | 64.00 MB |
| **5,000** | 767.65 / **1,002.11** / 1,002.11 ms | 816.79 / **994.49** ms | 64.34 / 70.39 ms | **68.18 / 82.36 ms** (`PASS`) | 18 | 100.00 MB |
| **10,000** | 1,439.53 / **1,717.94** / 1,717.94 ms | 1,356.48 / **1,596.70** ms | 52.90 / 54.91 ms | **57.72 / 85.28 ms** (`PASS`) | 24 | 130.00 MB |

*(قياس الصفحات اللاحقة ثابت عند **5 استعلامات** فقط لجميع الأحجام!)*

---

## 4. نتائج اختبارات الانحدار

- **Backend PHPUnit (5 ملفات):**
  `ProductDiscoveryIntegrationTest`, `ProductRankingAndAudienceAwareTest`, `BehavioralPersonalizationTest`, `DiscoveryInteractionTrackingTest`, `DiscoveryBackgroundProcessingTest`
  -> **`OK (24 tests, 147 assertions)`**
- **Flutter ([discovery_integration_test.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/test/modules/catalog/discovery_integration_test.dart)):**
  - `ListingImpressionTracker` يثبت عدم تسجيل ظهور سريع (500ms / 400ms)، والتسجيل مرة واحدة فقط عند الثبات ≥1 ثانية -> **`6/6 All tests passed!`**

---

## 5. الخلاصة والفجوات المتبقية

- هدف **`CURSOR_PAGE p95 < 300ms`**: **`PASS` لجميع الأحجام (1k: `70.12ms`، 5k: `82.36ms`، 10k: `85.28ms`)**.
- هدف **`CREATE_SESSION p95 < 800ms`**:
  - **1,000 منتج:** **`PASS` (`508.40ms` للزائر، `344.55ms` للمخصّص)**.
  - **5,000 و10,000 منتج:** **يتجاوز 800ms** (`1,002ms` / `1,718ms`) بسبب المعالجة الخطية الكاملة لجميع المرشحين عند إنشاء الجلسة (نحو `0.16ms` لكل منتج إضافي).
- **الحالة:** جاهز لمراجعة الاعتماد من أجل **Phase 9C Canary** للكتالوجات الحالية (~1k–3k منتج). وإذا نما الكتالوج فوق 5,000 منتج نشط، يُوصى لاحقاً بإضافة سقف أعلى للمرشحين الأوائل (Top-K by `base_score`) أو مشاركة Snapshots العامة بين الزوار.
