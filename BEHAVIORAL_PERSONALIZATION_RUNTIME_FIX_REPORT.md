# BEHAVIORAL PERSONALIZATION RUNTIME FIX REPORT

**التاريخ:** 2026-12-30  
**النطاق:** إصلاح السبب الجذري لعدم امتلاء `customer_interest_profiles` أثناء الاختبار المحلي الحي.  
**القيود:** دون Migrations جديدة، دون تغيير أوزان الخوارزمية، دون حذف بيانات، ودون المساس بالإنتاج أو بدء Phase 9C.

---

## 1. السبب الجذري المؤكد (Root Cause)

أظهر التدقيق الشامل أن خدمة **`CustomerInterestService::recordInteraction()` لم تكن مُستدعاة فعلياً في أي موضع داخل كود الإنتاج** (كانت مُستدعاة فقط داخل اختبارات الوحدة):

1. `ProductEventsApiController::store()` لم يكن يمرر `$principal['customer_id']` إلى `DiscoveryBatchIngestService::ingest()`.
2. `DiscoveryBatchAggregatorService::processBatch()` كان يحدّث `product_daily_metrics` فقط، ولا يستدعي `CustomerInterestService`.
3. `DiscoveryBusinessEventRecorder` (`recordFavoriteTransition` و`syncFulfillmentItemQuantities`) لم يكن يستقبل `customerId` ولا يستدعي `CustomerInterestService`.
4. `WishlistApiController` لم يكن يمرر `$customerId` عند استدعاء `recordFavoriteTransition`.

---

## 2. الإصلاح المحدود النطاق المنفّذ (Zero Migrations)

1. **[ProductEventsApiController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/Api/ProductEventsApiController.php):** تمرير `$principal['customer_id']` (يكون `null` دائماً للزوار).
2. **[DiscoveryBatchIngestService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBatchIngestService.php):** إضافة معامل اختياري `?int $customerId = null` وحفظه **داخل الـ `payload` المؤقت فقط** (يُفرَّغ تلقائياً إلى `null` فور نجاح المعالجة لأن `purge_payload_on_apply = true` — صفر PII دائم في الإيصالات).
3. **[DiscoveryBatchAggregatorService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBatchAggregatorService.php):**
   - حقن `CustomerInterestService`.
   - بعد Deduplication لكل دفعة (لضمان عدم مضاعفة الاهتمامات عند إعادة التسليم)، تحميل `(primary_category_id, brand_id)` باستعلام مجمع واحد (مع fallback إلى أول تصنيف نشط فقط إذا كان `primary_category_id` فارغاً — دون مضاعفة الأب والفرع).
   - استدعاء `recordInteraction()` فقط للعميل المصادق غير المنسحب (`!opt_out`) وتجاهل `product_impression` والزوار المجهولين.
4. **[DiscoveryBusinessEventRecorder.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBusinessEventRecorder.php):** حقن `CustomerInterestService` وإضافة `?int $customerId = null` اختياري إلى `syncFulfillmentItemQuantities` و`recordFavoriteTransition`.
5. **[WishlistApiController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/Api/WishlistApiController.php):** تمرير `$customerId` عند تسجيل أحداث المفضلة الموثوقة.

---

## 3. نتائج اختبارات التكامل الفعلية

ملف الاختبار: [BehavioralPersonalizationRuntimeTest.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/tests/Feature/BehavioralPersonalizationRuntimeTest.php) + `BehavioralPersonalizationTest.php`:

```text
PHPUnit 12.5.33
OK (7 tests, 40 assertions)
Time: 00:07.918, Memory: 78.00 MB
```

### ما تم إثباته فعلياً:
- **العميل المسجل (`product_viewed` + `product_engaged_view` + `product_added_to_cart` + `product_impression`):**
  - إنشاء صفوف فعلية في `customer_interest_profiles` للتصنيف الرجالي والعلامة التجارية (`signal_count=3`, `interest_score=6.5` = `1 + 2 + 7*0.5`، مع تجاهل `product_impression`).
  - تفريغ `discovery_event_batches.payload` إلى `null` مباشرةً بعد المعالجة.
- **منع التكرار (Idempotency):** إعادة تسليم نفس الدفعة أعادت `already_applied` وبقي `signal_count=3` و`interest_score=6.5`.
- **المفضلة الموثوقة (`recordFavoriteTransition`):** ارتفع `signal_count` إلى `4` و`interest_score` إلى `11.5` (`+5`).
- **الزائر المجهول:** `0` صفوف في `customer_interest_profiles`.
- **العميل الذي أوقف التخصيص (`personalization_opt_out=true`):** استجابة `202 opted_out` و`0` صفوف في `customer_interest_profiles`.
- **تأثير التخصيص على الترتيب (دون تأثير الجنس وبنفس `base_score=60.0`):**
  - قبل جمع الاهتمامات: تعادل تام بين المنتج الرجالي والنسائي.
  - بعد جمع الاهتمامات للتصنيف الرجالي: ارتفعت درجة المنتج الرجالي بشكل واضح أعلى من المنتج النسائي ذي العلامة المختلفة.

---

## 4. ملاحظة فنية جانبية للمراجعة لاحقاً (خارج نطاق هذا الإصلاح)

أثناء الاختبار لوحظ أن `BehavioralPersonalizationService::computeProductPersonalScore()` تستخدم `max($catNorm, $brandNorm)` عند تطابق العلامة التجارية فقط دون التصنيف. هذا يعني أنه إذا اشترك منتج رجالي ومنتج نسائي في نفس العلامة التجارية التي تفاعل معها العميل، فستحصل العلامة على وزن كامل (`100%`) حتى في التصنيف الآخر. لم نغيّر المعادلة هنا التزاماً بنطاق الإصلاح المحدود، لكن يُوصى بمراجعتها مستقبلاً إذا رغبتم بتخفيض وزن العلامة المنفردة.

---

## 5. ملاحظة تشغيلية

الأحداث الـ 14 القديمة التي عُولجت قبل هذا الإصلاح وفُرِّغ `payload` الخاص بها لا يمكن (ولا ينبغي) إعادة إنشائها. أي تفاعل جديد يُرسل من Flutter الآن بعد الإصلاح ويُعالَج عبر `AggregateDiscoveryBatchesJob` / `DiscoveryBatchAggregatorService` سيملأ `customer_interest_profiles` تلقائياً.
