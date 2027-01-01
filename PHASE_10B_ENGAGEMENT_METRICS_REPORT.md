# PHASE 10B — Aggregation-first Customer Engagement Report

**التاريخ:** 30 ديسمبر 2026  
**الحالة:** مكتملة محلياً (معطلة افتراضياً عبر `CUSTOMER_ENGAGEMENT_ENABLED=false`) — بانتظار اعتماد **Phase 10C**.  
**القيود:** لم تُعدَّل أي خوارزميات ترتيب أو أوزان أو نظام كوبونات، ولم تُضف Redis أو Firestore أو Queue جديدة، ولم تُنفذ Migrations على الإنتاج.

---

## 1. جدول قاعدة البيانات الجديد

- **الهجرة:** [2026_12_30_000001_create_customer_daily_engagement_table.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/database/migrations/2026_12_30_000001_create_customer_daily_engagement_table.php)
- **المفتاح الأساسي:** `PRIMARY KEY (customer_id, metric_date)` (صف واحد فقط لكل عميل متفاعل في اليوم — لا أرشفة أحداث خام).
- **الفهرس الثانوي:** `idx_cde_date_customer (metric_date, customer_id)` لتسريع استعلامات الفترات والتنظيف المتدرج.
- **الأعمدة:**
  `customer_id`, `metric_date`, `impressions_count`, `views_count`, `engaged_views_count`, `favorites_added_count`, `favorites_removed_count`, `cart_added_count`, `cart_removed_count`, `completed_orders_count`, `last_interaction_at`, `updated_at`.
- **تقدير حجم InnoDB:** عند 1,000 عميل نشط يومياً × 30 يوماً ≈ `30,000` صف ≈ **`~5.7 MiB`** (سيتم القياس الفعلي لـ `DATA_LENGTH`/`INDEX_LENGTH` في اختبار Staging/MySQL المعزول ضمن 10F).

---

## 2. الخدمات والإعدادات الجديدة والمعدّلة

1. **[config/discovery.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/config/discovery.php):**
   - إضافة `flags.customer_engagement_enabled` (`CUSTOMER_ENGAGEMENT_ENABLED`, الافتراضي `false`).
   - إضافة `retention.customer_engagement_retention_days` (`CUSTOMER_ENGAGEMENT_RETENTION_DAYS`, الافتراضي `30`).
2. **[CustomerEngagementService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/CustomerEngagementService.php):**
   - `isCustomerEligible()` (يفحص Flag ووجود العميل وعدم حذفه وعدم `personalization_opt_out`).
   - `applyBatchDeltas()` و`atomicIncrementDailyRow()` باستخدام `INSERT ... ON DUPLICATE KEY UPDATE` على MySQL/MariaDB و`GREATEST(...)` لـ `last_interaction_at` حتى لا تُرجعه الأحداث المتأخرة للخلف.
   - `deleteForCustomer()` و`pruneExpired()` بحجم دفعات محدود (`prune_chunk_size=500`).
   - دوال الاستعلام الجاهزة للمرحلتين 10C/10D: `getCustomerSummary`, `countDistinctActiveCustomers`, `getPeriodComparison`, `listCustomersByMetric` (دون إضافة خوارزمية درجة نشاط مركّبة غير معتمدة بعد).
3. **[DiscoveryBatchAggregatorService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBatchAggregatorService.php):**
   - تجميع عدادات النشاط اليومي للعميل المصادق **بعد Deduplication** وضمن نفس المعاملة (صفر مضاعفة عند إعادة التسليم أو تكرار `event_id`).
4. **[DiscoveryBusinessEventRecorder.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBusinessEventRecorder.php):**
   - تحديث `favorites_added_count` / `favorites_removed_count` داخل `recordFavoriteTransition`.
   - إضافة `recordCompletedOrder(int $orderId, int $customerId)` محمية بـ `discovery_business_markers` (`source_type='completed_order'`) لضمان احتساب الطلب **مرة واحدة فقط** وليس مرة لكل بند.
5. **الخصوصية وحذف الحساب:**
   - [DiscoveryPrivacyService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryPrivacyService.php): حذف `customer_interest_profiles` + `customer_daily_engagement` + إلغاء `product_discovery_sessions`.
   - [PurgeEphemeralCustomerDataStage.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Customer/app/Pipelines/AccountDeletion/PurgeEphemeralCustomerDataStage.php): سد الفجوة باستدعاء `DiscoveryPrivacyService::purgeCustomerDiscoveryData()` دون حذف المؤشرات العامة (`product_daily_metrics`).
6. **الجدولة والتنظيف:**
   - [DiscoveryMaintenanceService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryMaintenanceService.php) و[routes/console.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/routes/console.php): إدراج `customer_daily_engagement` في التنظيف اليومي المتدرج (`chunk=500`).

---

## 3. فجوة موثقة للمرحلة التالية (شفافية كاملة)

- أظهر البحث أن `syncFulfillmentItemQuantities()` لم يُستدعَ بعد داخل متحكمات إتمام الطلبات الفعلية (مُستدعاة حالياً في الاختبارات فقط)، وكذلك الدالة الجديدة `recordCompletedOrder()` جاهزة للاستدعاء داخل دورة حياة إتمام الطلب فور اعتماد نقطة الربط التجارية (دون تعديل نظام الطلبات حالياً خارج نطاق 10B).

---

## 4. نتائج الاختبارات الفعلية

- **[CustomerDailyEngagementTest.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/tests/Feature/CustomerDailyEngagementTest.php) + `BehavioralPersonalizationRuntimeTest.php`:**
  ```text
  PHPUnit 12.5.33
  OK (6 tests, 48 assertions)
  Time: 00:07.421, Memory: 78.00 MB
  ```
- **السيناريوهات التي اجتازت الاختبار:**
  1. صف واحد لكل `(customer_id, metric_date)` وتقسيم الأيام المختلفة بـ UTC.
  2. عزل كامل بين عميلين مختلفين.
  3. Idempotency عند إعادة تسليم الدفعة وتكرار `event_id` عبر دفعات مختلفة.
  4. الأحداث المتأخرة لا تُرجع `last_interaction_at` للخلف.
  5. المفضلة والطلب المكتمل (`recordCompletedOrder` مرة واحدة فقط لكل `order_id`).
  6. عدم إنشاء أي صفوف للزائر المجهول.
  7. حذف الحساب يمنع إعادة إنشاء النشاط من دفعة معلقة متأخرة، مع بقاء `product_daily_metrics` العامة سليمة.
  8. تنظيف الصفوف الأقدم من 30 يوماً فقط في `pruneExpired()`.
  9. دوال الاستعلام (`getCustomerSummary`, `countDistinctActiveCustomers`, `listCustomersByMetric`).

---

**الحالة:** جاهز لمراجعتك واعتماد البدء في **Phase 10C — Most Engaged Customers**.
