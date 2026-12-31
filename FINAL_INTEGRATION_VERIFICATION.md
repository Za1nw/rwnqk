# FINAL INTEGRATION VERIFICATION — RWNAQK Product Discovery Engine v2.0

**التاريخ:** 2026-12-29  
**الحالة:** جميع المهام البرمجية المطلوبة محلياً **منفذة ومختبرة**، مع ملاحظة واحدة مهمة في أداء إنشاء الجلسة الجديدة (`DISCOVER_CREATE_SESSION`) موثقة بصدق أدناه.  
**القيود:** لم يتم بدء Phase 9C، ولم تُنفذ أي Migrations أو نشر أو تفعيل Feature Flags على الإنتاج.

---

## 1. ربط شاشة المنتجات الفعلية (`ProductsListingScreen`)

تم تنفيذ الربط الكامل دون كسر `IProductsRepository` أو أي من اختبارات المتجر الحالية (12 اختباراً تستخدم Stubs):

- **المستودع الجديد المعزول:** [discovery_products_repository.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/data/discovery_products_repository.dart) (`IDiscoveryProductsRepository` + `DiscoveryProductsRepositoryImpl` يستدعي `GET /api/v1/products/discover`).
- **مفاتيح التفعيل المحلية للاختبار (معطلة افتراضياً ولا تتطلب Remote Config):** [discovery_providers.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/providers/discovery_providers.dart)
  - `discoveryEnabledProvider` (default: `false`)
  - `discoveryTelemetryEnabledProvider` (default: `false`)
  - `discoveryProductsRepositoryProvider`
- **ربط المتحكم:** [catalog_providers.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/providers/catalog_providers.dart) (`ProductsListingNotifier`)
  - يستدعي `GET /api/v1/products/discover` عند تفعيل `discoveryEnabledProvider` وعدم وجود ترتيب صريح أو بحث أو فلاش سيل أو فلاتر غير مدعومة (مثل نطاق السعر أو الصفات أو أكثر من علامة/تصنيف).
  - يدير `DiscoverySessionState` و`cursor` Pagination مع منع التكرار (`seen` / `existingIds`).
  - يستمع إلى `authSessionProvider` (`customerId`) و`discoveryPrivacyProvider` (`isOptedOut`) لإعادة تعيين الجلسة وتحديث القائمة فوراً.
  - عند تعطيل المحرك أو استقبال `503 disabled` من الخادم، يعود بسلاسة إلى `getProductsWithFacets` دون خلط صفحات Cursor مع Offset.
  - عند استقبال `410 session_expired`، يعيد تعيين الجلسة ويطلب صفحة جديدة بدلاً من دمج جلستين مختلفتين.
- **ربط الشاشة:** [products_listing_view.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/views/products_listing_view.dart) و[listing_grid.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/widgets/listing_grid.dart).

---

## 2. تسجيل ظهور المنتجات (`product_impression`) دون مكتبات خارجية

- **الحاجة إلى `visibility_detector`:** **لا حاجة لإضافة أي مكتبة جديدة** إلى `pubspec.yaml`.
- **التنفيذ:** [listing_impression_tracker.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/widgets/listing_impression_tracker.dart)
  - يعتمد على `RenderBox.localToGlobal` ومقارنتها مع حدود الـ `Scrollable` viewport الفعلية.
  - لا يُسجّل الحدث إلا إذا كان:
    1. التطبيق في الواجهة (`lifecycleState == null || resumed`).
    2. المسار الحالي نشط (`ModalRoute.isCurrent != false`).
    3. `TickerMode.valuesOf(context).enabled == true`.
    4. **50% فأكثر** من ارتفاع البطاقة ظاهر فعلياً داخل الـ Viewport (لا يُحسب بناء البطاقة داخل `cacheExtent`).
  - يمنع التكرار لكل `trackingKey` (`disc:{sessionId}:{productId}`).

---

## 3. تسجيل المشاهدة المطولة (`product_engaged_view`)

- تم إزالة المؤقت البسيط غير المقيّد من `ProductDetailsNotifier.loadProduct`.
- تم إنشاء المؤقت المعتمد على دورة الحياة: [engaged_view_timer.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/data/engaged_view_timer.dart).
- تم ربطه داخل [product_details_view.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/views/product_details_view.dart) عبر `WidgetsBindingObserver` + `ModalRoute.isCurrent` + `TickerMode.valuesOf(context).enabled`:
  - يتوقف فوراً عند انتقال التطبيق للخلفية أو تغطية الشاشة بمسار آخر.
  - يحسب **الوقت الفعلي الظاهر في الواجهة فقط**، ويُرسل الحدث **مرة واحدة على الأكثر** عند بلوغ 8 ثوانٍ.

---

## 4. نتائج اختبارات Flutter (Unit + Widget + Integration)

الملف: [discovery_integration_test.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/test/modules/catalog/discovery_integration_test.dart)

```text
00:00 +0: ProductsListingNotifier uses Discovery API, cursor pagination, and deduplicates  [PASS]
00:00 +1: Disabled flag and 503 server response fall back cleanly to legacy API            [PASS]
00:00 +2: Account change, filter change, and opt-out reset discovery session               [PASS]
00:00 +3: DiscoveryEventFlusher sends buffered batches and pauses on server 503 disabled   [PASS]
00:00 +4: ListingImpressionTracker records only visible viewport cards once                [PASS]
00:02 +5: EngagedViewTimer pauses in background and fires once after active time           [PASS]
00:03 +6: All tests passed!
```

- `flutter analyze` على الملفات المعدّلة: **`0 errors, 0 warnings`** (ملاحظتان info بسيطتان تم تنظيف `unnecessary_import` في ملف الاختبار).
- اختبارات `discovery_session_state_test.dart` و`discovery_event_batch_queue_test.dart` القائمة سابقاً لم تتأثر وتعمل بنجاح.

---

## 5. اعتماد `BINARY(32)` داخل المشروع

التغييرات الفعلية المطبقة:
- [2026_12_29_000002_create_discovery_tracking_tables.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/database/migrations/2026_12_29_000002_create_discovery_tracking_tables.php): تحويل `event_key` إلى `$table->binary('event_key', 32, fixed: true)->primary();`.
- [DiscoveryPrincipalResolver.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryPrincipalResolver.php): إرجاع `hash('sha256', $principalScope.'|'.$eventId, true)` (32 بايت ثنائية).
- [DiscoveryInteractionTrackingTest.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/tests/Feature/DiscoveryInteractionTrackingTest.php): تحديث Fixture للاختبار الثنائي.

### إثبات التحقق الفعلي:
- **PHPUnit (بعد التعديل):** `DiscoveryInteractionTrackingTest` + `DiscoveryBackgroundProcessingTest` + `ProductDiscoveryIntegrationTest`: **`OK (16 tests, 105 assertions)`**.
- **MySQL/InnoDB الحقيقي (`26.7.0 — MySQL Community Server - GPL`):**
  ```text
  MIGRATE_FRESH_EXIT=0
  DEDUP_COLUMN={"COLUMN_NAME":"event_key","COLUMN_TYPE":"binary(32)","DATA_TYPE":"binary","CHARACTER_MAXIMUM_LENGTH":32}
  KEY_BYTE_LEN=32
  BINARY32_INS1=1 BINARY32_DUP_INS2=0
  BINARY32_PRUNE={"purged_dedup_keys":1,"purged_receipts":0}
  ```

---

## 6. قياس HTTP المحلي عبر Laravel + Docker MySQL (`26.7.0`)

بيئة الاختبار: حاوية Docker معزولة (`rwnaqk-http-bench-mysql` — **تمت إزالتها بعد القياس**)، 1,000 منتج اصطناعي، `limit=20`، 20 عينة لكل مسار:

| المسار | p50 | p95 | p99 | عدد الاستعلامات | حجم الاستجابة | التقييم مقابل الهدف |
|---|---:|---:|---:|---:|---:|---|
| `GET /api/v1/products?limit=20&page=1` *(كاش array دافئ)* | **7.79 ms** | **10.27 ms** | **29.02 ms** | 0 *(cached)* | 19,781 B | خط أساس |
| `GET /api/v1/products/discover?limit=20` *(إنشاء جلسة جديدة)* | **1,060.40 ms** | **1,342.58 ms** | **1,454.60 ms** | 13 | 18,443 B | **أبطأ من هدف 800ms** |
| `GET /api/v1/products/discover?limit=20&discovery_session_id=...&cursor=...` *(20 صفحة)* | **51.28 ms** | **63.60 ms** | **65.50 ms** | 5 | 18,424 B | **`PASS` (أقل من 300ms بـ 4.7×)** |

> **تشخيص السبب الجذري لبطء إنشاء الجلسة (للمعالجة قبل الإطلاق):**
> `ProductDiscoveryService::buildEligiblePoolQuery()` يُحمّل جميع نماذج Eloquent (`Product` + `with('categories')`) في الذاكرة لـ 1,000 منتج عند إنشاء كل جلسة جديدة. يمكن تقليل الزمن بشكل جذري لاحقاً باستخدام استعلام SQL/DB خفيف (`toBase()` أو `DB::table`) بدلاً من Eloquent hydration الكامل، مع الحفاظ على `ProductPublicResource` فقط للـ 20 منتجاً المعروضة.

---

## 7. التحقق من التنظيف الدوري (`discovery:prune`)

- [DiscoveryMaintenanceService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryMaintenanceService.php) يستخدم `config('discovery.processing.prune_chunk_size', 500)` كحد افتراضي للحذف المتدرج (وليس `50,000`).
- [console.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/routes/console.php): تم تحديث الأمر `discovery:prune {--chunk=}` ليقرأ الافتراضي مباشرة من `config('discovery.processing.prune_chunk_size', 500)` عند عدم تمرير `--chunk`.

---

## 8. الخلاصة ومصفوفة القبول

| البند | الحالة |
|---|---|
| 1. ربط `ProductsListingScreen` + `DiscoverySessionState` + Cursor Pagination | **PASS** |
| 2. تسجيل `product_impression` من الـ Viewport الفعلي (دون مكتبة خارجية) | **PASS** |
| 3. مؤقت `product_engaged_view` المعتمد على دورة الحياة والرؤية | **PASS** |
| 4. اختبارات Flutter المتكاملة (6/6 + `flutter analyze` 0 errors/warnings) | **PASS** |
| 5. اعتماد `BINARY(32)` داخل الكود والهجرة وMySQL `26.7.0` + PHPUnit 16/16 | **PASS** |
| 6. قياس HTTP محلياً — Cursor Pages (`p95 = 63.60 ms < 300 ms`) | **PASS** |
| 6b. قياس HTTP محلياً — Create Session (`p95 = 1,342.58 ms` مقابل هدف `800 ms`) | **FAIL (يحتاج تحسين قبل 9C)** |
| 7. التنظيف الدوري يستخدم `prune_chunk_size = 500` من الإعدادات | **PASS** |

**التوصية:** قبل الموافقة على **Phase 9C**، نوصي بتنفيذ تحسين واحد محصور في `ProductDiscoveryService::buildEligiblePoolQuery()` (استبدال Eloquent hydration بـ `DB::table` الخفيف لمرحلة الترتيب) لإعادة `DISCOVER_CREATE_SESSION p95` إلى ما دون `800 ms` (المتوقع `< 200 ms`).
