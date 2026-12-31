# نظام الخصومات والكوبونات في رونقك — تدقيق القراءة فقط (المرحلة 10E.0)

**تاريخ التدقيق:** 30 ديسمبر 2026  
**الحالة:** `مكتمل (للقراءة فقط)` — بانتظار اعتماد التصميم النهائي قبل بدء **المرحلة 10E.1**  
**القيود الملتزم بها:** لم يُنفَّذ نظام الكوبونات، لم تُنشأ أو تُشغّل أي ترحيلات قاعدة بيانات (`Migrations`)، ولم تُعدَّل إعدادات الإنتاج أو بيئة `.env`.

---

## 1. البنية الحالية الفعلية (مدعومة بمسارات الملفات وأرقام الأسطر)

### 1.1 محرك التسعير وعرض السعر (الخلفية - Laravel)
- **المصدر الوحيد للحقيقة:** [CartQuoteEngineService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/CartQuoteEngineService.php)
  - العملة الثابتة: `CURRENCY_CODE = 'YER'` و`CURRENCY_SYMBOL = 'ر.ي'` (`L22–L24`).
  - جميع الحسابات المالية تتم بالوحدات الصغرى (`minor units = * 100`) باستخدام `DeliveryPricingEngineService::decimalToMinor()` (`L546–L581`) و`minorToDecimalString()` (`L582–L588`) و`minorToJsonFloat()` (`L593–L596`).
  - حساب خصم المنتج/العروض الزمنية (`L144–L160`): يدعم `discount_type = 'percent'` أو ثابت، مع فحص `discount_start_at` و`discount_end_at`.
  - **دقة التقريب للنسب المئوية:** يستخدم نقاط الأساس (`Basis Points`، حيث `10000 = 100%`) وتقريباً للأعلى عند النصف (`half-up`) بالأعداد الصحيحة:
    `intdiv(($basePriceMinor * $percentBps) + 5000, 10000)` (`L153–L154`) — نمط ممتاز يجب إعادة استخدامه للكوبونات المئوية.
  - **حالة الكوبونات الحالية:** `$coupons = []` (`L20`) والدالة `evaluateCoupon()` (`L315–L322`) معطّلة وترجع:
    `'نظام الكوبونات وأكواد الخصم غير مفعّل حالياً.'`.
  - **ترتيب حساب التوصيل:** يُحسب التوصيل المجاني/العروض في `DeliveryPricingEngineService::evaluate()` (`L218–L229`) على `$netSubtotalMinor` (بعد خصم المنتجات، **قبل** خصم الكوبون).
  - **الإجمالي النهائي:** `$grandTotalMinor = max(0, $netSubtotalMinor - $couponDiscountMinor + $shippingFeeFinalMinor)` (`L236`).
- **تحديث كاش الخصومات الزمنية (العروض الخاطفة / الخصومات المجدولة):**
  - [RefreshExpiredDiscounts.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Console/Commands/RefreshExpiredDiscounts.php) (`home:refresh-discounts`) يعمل كل 5 دقائق عبر مجدول Laravel (`ShopServiceProvider.php:264–266`) لإبطال كاش الرئيسية والمرشحات عند بدء أو انتهاء `discount_start_at` / `discount_end_at`.
- **أهلية العميل الجديد (الطلب الأول):**
  - [FirstTimeCustomerPolicyService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/FirstTimeCustomerPolicyService.php) (`L49–L63`) يوفّر تعريفاً معتمداً وجاهزاً لوجود طلب واحد مكتمل التسليم وسليم مالياً (`hasQualifyingDeliveredOrder`). **قابل لإعادة الاستخدام مباشرة** لشرط خصم أول طلب!

### 1.2 البنية الموجودة مسبقاً لحصص الكوبونات والطلبات
رغم عدم وجود جدول `coupons` بعد، توجد **أساسات متكاملة جزئياً** قابلة لإعادة الاستخدام:
- جدول وموديل **`customer_coupon_quotas`**:
  - [CustomerCouponQuota.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Models/CustomerCouponQuota.php) (`user_id`, `customer_id`, `coupon_code`, `used_count`).
  - Migration الإنشاء: [2026_09_05_000007_create_customer_coupon_quotas_table.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/database/migrations/2026_09_05_000007_create_customer_coupon_quotas_table.php).
  - تم إضافة `customer_id` لاحقاً ضمن migration `2026_12_07_000002_add_typed_customer_ownership...`.
- **ترتيب الأقفال القياسي (مانع للتعارض المتبادل `Deadlock`):** موثّق ومطبّق في [OrderWorkflowService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/OrderWorkflowService.php) (`L38`):
  `OrderGroup -> Order (تصاعدي) -> CustomerCouponQuota -> CustomerReceiptUpload -> ProductVariation -> ProductVariationStock -> Product`.
- **حقول الطلبات الحالية:**
  - [OrderGroup.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Models/OrderGroup.php): `sub_total_amount`, `total_coupon_discount_amount`, `total_discount_amount`, `additional_discount_value`, `additional_discount_type`, `total_shipping_cost`, `grand_total_amount` (كلها `decimal:2`).
  - [Order.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Models/Order.php): `applied_coupon_code`, `coupon_discount_amount`, `shipping_fee_original`, `shipping_discount_amount`, `shipping_cost` (كلها `decimal:2`).
  - [OrderItem.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Models/OrderItem.php): `unit_price`, `total_price`, `cost_price`, `is_refunded`. **فجوة:** لا يخزن `original_unit_price` ولا `product_discount_amount` ولا `allocated_coupon_discount_amount` (القيمة المخزّنة حالياً في `unit_price` هي `effective_unit_price` بعد خصم المنتج وقبل الكوبون — `CustomerOrderService.php:581,605`).
- **استهلاك الكوبون وتحريره عند الإلغاء:**
  - [CustomerOrderService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/CustomerOrderService.php): يقفل `CustomerCouponQuota` (`L395–L411`) ثم ينفّذ `$lockedQuota->increment('used_count')` (`L622–L624`).
  - [OrderWorkflowService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/OrderWorkflowService.php): `applyCancellationEffectsLocked()` (`L2379–L2386`) ينفذ `decrement('used_count')` تحت القفل.

### 1.3 واجهة Flutter الحالية (Riverpod 3)
- نقاط النهاية جاهزة: [cart_endpoints.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/cart/data/cart_endpoints.dart)
  - `POST /api/v1/customer/cart/quote` (يرسل `coupon_code` اختيارياً).
  - `POST /api/v1/customer/cart/validate-coupon` (يرسل `coupon_code`, `subtotal`).
- النموذج جاهز: [cart_quote_model.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/cart/data/models/cart_quote_model.dart)
  - يحتوي `couponCode`, `couponDiscountTotal`, `productDiscountTotal`, `grossSubtotal`, `netSubtotal`, `shippingFee`, `grandTotal`.
- لا يعتمد الخادم على أي قيمة خصم قادمة من Flutter.

---

## 2. الفجوات والمخاطر المكتشفة (مهمة جداً قبل Phase 10E.1)

| # | الفجوة / الخطر | الموقع الدقيق | الأثر |
|---|---|---|---|
| **1** | **عدم إنشاء صف `customer_coupon_quotas` قبل القفل** | `CustomerOrderService.php:397–405` | إذا لم يوجد صف مسبقاً، يفشل الطلب الأول بـ `409 سجل حصة الكوبون غير متاح.` يجب استخدام `insertOrIgnore` ثم `lockForUpdate()`. |
| **2** | **عدم إعادة التحقق من الكوبون داخل المعاملة** | `CustomerOrderService.php:371` | يُعاد حساب التوصيل داخل الـ transaction، لكن لا يُعاد التحقق من انتهاء صلاحية الكوبون أو بلوغ الحد العام `max_global_uses` أو تغيير السلة. |
| **3** | **غياب الحد العام للاستخدام (`global quota`)** | `customer_coupon_quotas` فقط لكل عميل | يحمي حد العميل الواحد فقط ولا يمنع تجاوز إجمالي الاستخدامات عند التزامن. |
| **4** | **توزيع خصم الكوبون على بنود الطلب غير محفوظ** | `OrderItem.php:16–29` و`CustomerOrderService.php:600–612` | عند **الإرجاع الجزئي** لبند واحد من طلب فيه كوبون، لا يعرف النظام حصة ذلك البند من خصم الكوبون مما يسبب أخطاء محاسبية في الاسترداد. |
| **5** | **غياب سجل استخدام تفصيلي غير قابل للتكرار** | غير موجود | الاعتماد على عداد `used_count` فقط يصعّب التدقيق المالي وإرجاع الحصة بدقة (إذ لا يميز إذا كان قد أُعيد خصمها مسبقاً عند إلغاء متكرر). |
| **6** | **توقيت احتساب حد الشحن المجاني** | `CartQuoteEngineService.php:218–229` | يُحسب التوصيل حالياً على `net_subtotal` (قبل الكوبون). يجب اعتماد قاعدة صريحة: قبل الكوبون أم بعده؟ |
| **7** | **فصل التخصيص عن التسويق** | `customers.marketing_consent` غير موجود | لا يجوز إرسال إشعارات أو رسائل تسويقية تلقائياً عند إنشاء كوبون لعميل، ولا اعتبار موافقة التخصيص موافقة تسويقية. |
| **8** | **صلاحيات الإدارة وسجل العمليات** | `PermissionRoleTableSeeder.php` | لا توجد صلاحيات مستقلة للكوبونات (`view_coupons`, `manage_coupons`, `issue_customer_discount`) ولا سجل Audit خاص بإصدار/تعطيل الخصومات. |

---

## 3. تصميم قاعدة البيانات المقترح (إضافي ويبدأ بالحد الأدنى القابل للتشغيل)

لبدء **النسخة الأولية (MVP) لخصم مخصص لعميل واحد** مع بنية قابلة للتوسع دون إعادة بناء:

### 3.1 جدول `coupons` (تعريف الكوبون/العرض)
- `id` (BIGINT PK)
- `code` (VARCHAR(50) NULLABLE UNIQUE) — `NULL` فقط للعروض التلقائية المرتبطة بالحساب (اختياري لاحقاً)، وحروف كبيرة `UPPERCASE` للكوبونات اليدوية.
- `title` (VARCHAR(120)) — اسم واضح للوحة الإدارة والعميل.
- `distribution_type` (`enum`: `'manual_code'`, `'customer_targeted_auto'`, `'customer_targeted_code'`)
- `discount_type` (`enum`: `'percent'`, `'fixed'`)
- `discount_value` (`DECIMAL(12,2)`) — نسبة مئوية (`0.01..100.00`) أو مبلغ ثابت بعملة `YER`.
- `max_discount_amount` (`DECIMAL(12,2) NULL`) — سقف أقصى للخصم (خصوصاً للنسب المئوية).
- `min_order_subtotal` (`DECIMAL(12,2) DEFAULT 0.00`) — الحد الأدنى من `net_subtotal`.
- `currency_code` (`CHAR(3) DEFAULT 'YER'`)
- `starts_at`, `ends_at` (`TIMESTAMP NULL`, UTC)
- `is_active` (`BOOLEAN DEFAULT false`)
- `stacking_policy` (`enum`: `'no_stack_with_product_discount'`, `'allow_with_product_discount'`, `'best_discount_only'`) — الافتراضي الموصى به في MVP: `'allow_with_product_discount'` (يُطبّق فوق صافي السلة بعد خصم المنتج) أو `'best_discount_only'` حسب قرارك.
- `first_order_only` (`BOOLEAN DEFAULT false`) — يعيد استخدام `FirstTimeCustomerPolicyService::hasQualifyingDeliveredOrder()`.
- `scope_type` (`enum`: `'all'`, `'products'`, `'categories'`, `'brands'`)
- `max_global_uses` (`UNSIGNED INT NULL`)
- `global_used_count` (`UNSIGNED INT DEFAULT 0`) — يُحدَّث ذرياً تحت `SELECT ... FOR UPDATE`.
- `max_uses_per_customer` (`UNSIGNED INT DEFAULT 1`)
- `created_by`, `updated_by` (`FK users.id NULL`)
- `timestamps()`, `softDeletes()`
- **فهارس:** `UNIQUE(code)`, `INDEX(is_active, starts_at, ends_at)`, `INDEX(distribution_type, is_active)`.

### 3.2 جدول `coupon_customers` (استهداف عملاء محددين — أساسي للـ MVP)
- `id` (BIGINT PK)
- `coupon_id` (`FK coupons.id`)
- `customer_id` (`FK customers.id`)
- `max_uses` (`UNSIGNED INT DEFAULT 1`)
- `used_count` (`UNSIGNED INT DEFAULT 0`)
- `assigned_by` (`FK users.id NULL`)
- `assigned_reason` (`VARCHAR(255) NULL`) — سبب تجاري/تفسيري داخلي.
- `expires_at` (`TIMESTAMP NULL`)
- `created_at`, `updated_at`
- **قيد:** `UNIQUE(coupon_id, customer_id)`.

### 3.3 جدول `coupon_scopes` (توسع مستقبلي للمنتجات/التصنيفات/العلامات)
- `coupon_id` (`FK coupons.id`)
- `scope_type` (`'product'`, `'category'`, `'brand'`)
- `scope_id` (`BIGINT UNSIGNED`)
- `PRIMARY KEY (coupon_id, scope_type, scope_id)`.

### 3.4 جدول `coupon_redemptions` (سجل الاستخدام المالي والتدقيق — مانع للتكرار)
- `id` (BIGINT PK)
- `coupon_id` (`FK coupons.id`)
- `customer_id` (`FK customers.id`)
- `order_group_id` (`FK order_groups.id`)
- `order_id` (`FK orders.id NULL`)
- `coupon_code_snapshot` (`VARCHAR(50) NULL`)
- `discount_type_snapshot` (`VARCHAR(20)`)
- `discount_value_snapshot` (`DECIMAL(12,2)`)
- `discount_amount_minor` (`BIGINT UNSIGNED`)
- `status` (`enum`: `'reserved'`, `'applied'`, `'released'`)
- `created_at`, `updated_at`
- **قيد:** `UNIQUE(coupon_id, order_group_id)` — يمنع مضاعفة الخصم أو تكرار الاستهلاك/الإرجاع لنفس الطلب.

### 3.5 تعديلات إضافية خفيفة على `order_items` (دون كسر الحالي)
- `original_unit_price` (`DECIMAL(12,2) NULL`)
- `product_discount_amount` (`DECIMAL(12,2) DEFAULT 0.00`)
- `allocated_coupon_discount_amount` (`DECIMAL(12,2) DEFAULT 0.00`)
- **فائدة محاسبية:** تثبيت السعر الأصلي، خصم المنتج، وحصة البند من الكوبون بالوحدات الصغرى (الفرق المتبقي من التقريب يُوضع على البند الأخير).

---

## 4. مقارنة: الكوبونات اليدوية مقابل العروض المرتبطة بالحساب تلقائياً

| المعيار | الكوبون اليدوي (`manual_code` / `customer_targeted_code`) | العرض المرتبط بالحساب تلقائياً (`customer_targeted_auto`) |
|---|---|---|
| تجربة العميل | يدخل الكود في السلة | يُطبّق تلقائياً دون إدخال كود |
| التحكم في الميزانية | عالٍ (العميل يفعله بوعي) | يحتاج سقف ميزانية صارم لئلا تُخصم كل الطلبات |
| التوافق مع Flutter الحالي | **100% متوافق** مع `validate-coupon` و`cart/quote` | يحتاج عرض شارة توضيحية فقط عند عودة `coupon_code` في `quote` |
| مخاطر التسريب | أقل عند ربطه بـ `coupon_customers` | صفر تسريب (لا يوجد كود يمكن مشاركته) |
| **التوصية لـ MVP** | **البدء بـ `customer_targeted_code`** (أو كود مخصص لعميل واحد) في 10E.1–10E.3 | إضافة `customer_targeted_auto` في 10E.5 بعد ثبات المحرك |

---

## 5. قواعد أولوية الخصومات المتعارضة (سياسة الجمع)

1. **خصم المنتج/Flash Sale** يُطبّق أولاً لتحديد `effective_unit_price` و`net_subtotal`.
2. **كوبون واحد فقط لكل طلب (`order_group`)** في الـ MVP (لا يُسمح بجمع كوبونين معاً).
3. عند وجود تعارض بين خصم منتج وكوبون، تُحكم السياسة بـ `stacking_policy`:
   - `best_discount_only`: يحصل العميل على الخصم الأكبر فقط (الأكثر أماناً لهامش الربح).
   - `allow_with_product_discount`: يُطبّق الكوبون على **المبلغ الصافي المتبقي فقط** (`net_subtotal`) بعد خصم المنتج.
4. **خصم التوصيل** مستقل عن خصم المنتجات، ويُعتمد صراحةً أن عتبة التوصيل المجاني تُقاس على `net_subtotal` (ما لم يُقرَّر غير ذلك).
5. **سقف الخصم النهائي:** لا يتجاوز `discount_amount_minor` أبداً قيمة السلع المؤهلة؛ لا يمكن أن يصبح `grand_total` سالباً.

---

## 6. استراتيجية التزامن ومنع تكرار الاستخدام

يتكامل المحرك مع ترتيب الأقفال القياسي في [OrderWorkflowService.php:38](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/OrderWorkflowService.php):

1. داخل `DB::transaction()` في `CustomerOrderService`:
   - إدراج صف `customer_coupon_quotas` بـ `insertOrIgnore` إذا لم يكن موجوداً (إصلاح الفجوة #1).
   - قفل `coupons` بـ `lockForUpdate()` والتحقق من `is_active`, `starts_at`, `ends_at`, `global_used_count < max_global_uses`.
   - قفل `coupon_customers` (إن كان مستهدفاً) بـ `lockForUpdate()` والتحقق من `used_count < max_uses`.
   - قفل `customer_coupon_quotas` بـ `lockForUpdate()`.
   - **إعادة احتساب الخصم** بالوحدات الصغرى ومقارنته مع `expected_grand_total` (إرجاع `409 Conflict` إذا تغيرت الصلاحية أو القيمة).
   - إنشاء سجل `coupon_redemptions` بقيد `UNIQUE(coupon_id, order_group_id)` مع `status = 'applied'` وزيادة العدادات ذرياً.
2. **معاينة `validate-coupon`:** للقراءة فقط — لا تحجز حصة ولا تزيد عداداً.

---

## 7. سياسة الإلغاء والإرجاع واسترداد المبالغ

- **الإلغاء الكامل قبل التسليم:** داخل `applyCancellationEffectsLocked()`:
  - يُقفل سجل `coupon_redemptions` المرتبط بـ `order_group_id`.
  - **فقط** إذا كانت حالته `'applied'` أو `'reserved'`، يتحوّل إلى `'released'` وتُخفض `global_used_count` و`coupon_customers.used_count` و`customer_coupon_quotas.used_count` ذرياً (يمنع الإنقاص المزدوج عند إعادة محاولة الإلغاء!).
- **الإرجاع الجزئي لبند واحد:**
  - يُحسب المبلغ المسترد للبند بالاعتماد على: `total_price - allocated_coupon_discount_amount` (تناسبياً مع الكمية المرتجعة).
  - لا يُعاد تفعيل الكوبون عند الإرجاع الجزئي.
- **الإرجاع الكامل بعد التسليم:** يبقى سجل `coupon_redemptions` محفوظاً لأغراض المحاسبة، وقرار إعادة منح الحصة يكون يدوياً أو بسياسة صريحة قابلة للضبط (الافتراضي: عدم إعادة الحصة تلقائياً بعد التسليم لمنع الإساءة).

---

## 8. خطة التنفيذ المقترحة (10E.1 → 10E.6)

| المرحلة | النطاق | المخرجات الرئيسية |
|---|---|---|
| **10E.1 — الجداول والنماذج** | جداول `coupons`, `coupon_customers`, `coupon_scopes`, `coupon_redemptions` + أعمدة `order_items` الإضافية + صلاحيات `manage_coupons`, `view_coupons`, `issue_customer_discount` | ترحيلات إضافية + نماذج + اختبارات |
| **10E.2 — محرك التسعير والتزامن على الخادم** | `CouponEvaluationService` + تفعيل `CartQuoteEngineService::evaluateCoupon()` + إصلاح `CustomerOrderService` (`insertOrIgnore`, `lockForUpdate`, إعادة التحقق داخل المعاملة) + توزيع الخصم على `order_items` | اختبارات وحدة وتزامن (MySQL/SQLite) |
| **10E.3 — محاسبة الإلغاء والإرجاع الجزئي** | ربط `coupon_redemptions` داخل `OrderWorkflowService::applyCancellationEffectsLocked()` ومنطق حساب الاسترداد الجزئي | اختبارات إلغاء متكرر وإرجاع جزئي |
| **10E.4 — واجهة لوحة الإدارة (النسخة الأولية)** | شاشة إدارة الكوبونات وإصدار خصم مخصص لعميل واحد بمكونات `shadcn/ui` + ربط زر اختياري داخل `customer-insights.tsx` (دون إرسال إشعارات تسويقية) | واجهة React/Inertia + صلاحيات + سجل عمليات |
| **10E.5 — العروض التلقائية والنطاقات** | دعم `customer_targeted_auto` + نطاقات المنتجات/التصنيفات/العلامات + `first_order_only` | رايات تفعيل + اختبارات تكامل |
| **10E.6 — التحقق من واجهة Flutter والاختبار الشامل** | التحقق من عرض الكوبون ورسائل الرفض/الانتهاء في السلة والدفع وتكامل خطأ `409 Conflict` | اختبارات واجهة وتكامل Flutter |

---

## 9. قرارات تحتاج اعتمادك قبل بدء Phase 10E.1

1. **سياسة الجمع الافتراضية (`stacking_policy`):** هل يُطبّق الكوبون على `net_subtotal` بعد خصم المنتجات، أم `best_discount_only`؟ *(التوصية: `best_discount_only` لحماية الهامش في البداية أو جعلها قابلة للاختيار لكل كوبون).*
2. **عتبة التوصيل المجاني:** هل تُقاس على `net_subtotal` (قبل الكوبون — السلوك الحالي) أم بعد الكوبون؟ *(التوصية: إبقاء السلوك الحالي في MVP وتوثيقه).*
3. **إعادة الحصة عند الإلغاء:** نعم قبل التسليم عبر `coupon_redemptions.status = 'released'`، وعدم الإعادة تلقائياً بعد التسليم.
4. **نوع العرض في MVP:** البدء بكود مخصص لعميل واحد (`customer_targeted_code`) ثم إضافة التلقائي (`customer_targeted_auto`) في 10E.5.
5. **الموافقة على إشعارات التسويق:** تبقى غير مفعلة تماماً حتى وجود `marketing_consent` صريح.

---

## 10. معايير القبول والاختبارات (للتحقق في 10E.1–10E.6)

- [ ] عدم قبول أي قيمة خصم من العميل (Flutter).
- [ ] منع التجاوز المتزامن لكل من `max_global_uses` و`max_uses_per_customer` عبر `lockForUpdate()`.
- [ ] مجموع `order_items.allocated_coupon_discount_amount` يساوي `orders.coupon_discount_amount` بالضبط (صفر فرق هللات/فلسات).
- [ ] إلغاء الطلب مرتين لا ينقص `used_count` إلا مرة واحدة فقط.
- [ ] عميل غير مستهدف لا يستطيع استخدام كوبون `customer_targeted_code`.
- [ ] انتهاء الصلاحية أو نفاد الحصة بين `quote` و`checkout` يُرجع `409 Conflict` دون إنشاء طلب بسعر خاطئ.
- [ ] جميع حسابات النسبة المئوية والحد الأقصى تعمل بالوحدات الصغرى دون `float` drift.

---

## 11. مراجعة سلامة أمر استرداد المشتريات `discovery:reconcile-purchases`

أظهر التدقيق المباشر لـ [ReconcileDiscoveryPurchasesCommand.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Console/Commands/ReconcileDiscoveryPurchasesCommand.php) و[DiscoveryBusinessEventRecorder.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBusinessEventRecorder.php) التالي:

### 11.1 سلامة منع المضاعفة (Idempotency)
- **مؤشرات المبيعات والإرجاع (`product_daily_metrics`):** **آمنة وغير قابلة للمضاعفة.** تستخدم صف `discovery_business_markers` لكل `fulfillment_item` تحت `lockForUpdate()`، وتحسب الفارق التراكمي فقط (`max(0, $deliveredQty - $appliedPurchased)` و`max(0, $returnedQty - $appliedReversed)`). إعادة تشغيل الأمر تنتج `delta = 0`.
- **عدد الطلبات المكتملة للعميل (`customer_daily_engagement.completed_orders_count`):** **آمنة وغير قابلة للمضاعفة.** تعتمد على `insertOrIgnore(['source_type' => 'completed_order', 'source_id' => $orderId])`؛ إذا وُجد الصف مسبقاً يعود `0` ويتوقف دون زيادة العداد، ولا يُحسب لكل بند داخل الطلب.
- **ملاحظة تاريخ الحدث (`metric_date`):** يعتمد الأمر على `fi.updated_at` و`orders.updated_at` وهو أفضل من استخدام `now()`، لكن في حال تعديل الطلب لاحقاً لسبب غير مرتبط بالتسليم قد ينسب الطلب ليوم التعديل. يُستحسن مستقبلاً الاعتماد على تاريخ إتمام التسليم الفعلي إن توفّر عمود مخصص.

### 11.2 سياسة الخصوصية وحذف الحسابات
- **`recordCompletedOrder()` (`L177`):** يتحقق صراحةً من `$this->engagementService->isCustomerEligible($customerId)` قبل إدراج الـ marker أو تحديث العداد؛ وبالتالي **يحترم**:
  - `discovery.flags.customer_engagement_enabled === true`
  - عدم حذف العميل (`SoftDeletes`)
  - عدم تفعيل `personalization_opt_out`
- **ملاحظة Privacy مهمة:** رغم أن `syncFulfillmentItemQuantities()` تزيد **العدادات الإجمالية غير الشخصية** (`product_daily_metrics.purchased_qty`) وهذا متوافق مع سياسة الخصوصية (بيانات مجمعة للمنتج وليست للعميل)، يجب ألا تكتب أي اهتمامات شخصية (`customer_interest_profiles`) إذا كان العميل `opted-out` أو محذوفاً.

### 11.3 خلل برمجي مكتشف أثناء التدقيق (لم يُعدَّل التزاماً بقيود تدقيق القراءة فقط)
- في [DiscoveryBusinessEventRecorder.php:50–56](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBusinessEventRecorder.php#L50-L56):
  - المُعامل `$customerId` **مفقود من جملة `use (...)`** داخل `DB::transaction(function () use ($fulfillmentItemId, $productId, $deliveredQty, $returnedQty, $now): array {`.
  - النتيجة: عند السطر `L106` يكون `$customerId` غير معرّف داخل الـ closure، فلا يُسجَّل اهتمام `product_purchased` للعميل (ويولّد تحذير PHP undefined variable).
  - **الإصلاح المطلوب لاحقاً بموافقتك:** إضافة `$customerId` إلى `use (...)` (سطر واحد فقط) مع اختبار يثبت احترام `personalization_opt_out` وعدم المضاعفة.

---

## 12. تجربة مدير المتجر والعميل المستهدفة (عميل متفاعل ← عرض خاص)

### 12.1 مسار لوحة الإدارة (بأقل احتكاك ممكن)
1. يفتح مدير المتجر ملف العميل المتفاعل (`customer-insights.tsx`) — وبشرط امتلاك صلاحية **`issue_customer_discount`**.
2. ينقر زر **«إنشاء خصم خاص لهذا العميل»** الذي يفتح نافذة منبثقة أو لوحة جانبية بمكونات `shadcn/ui`:
   - نوع الخصم: نسبة مئوية أو مبلغ ثابت (`YER`).
   - سقف الخصم والحد الأدنى للطلب وتاريخ الانتهاء.
   - طريقة التطبيق:
     - **كود خصم خاص (`customer_targeted_code`)** — يُولَّد تلقائياً أو يُكتب يدوياً، ولا يعمل إلا لحساب هذا العميل.
     - **عرض تلقائي داخل الحساب (`customer_targeted_auto`)** — يُطبّق تلقائياً عند السداد دون إدخال كود (Phase 10E.5).
   - نطاق العرض (MVP: جميع المنتجات؛ Phase 10E.5: تصنيف/علامة/منتج محدد).
   - سبب داخلي للتدقيق (لا يظهر للعميل).
3. **لا تُرسَل أي رسالة أو إشعار تسويقي تلقائياً** لأن `marketing_consent` غير مسجل بعد.

### 12.2 ظهور العرض للعميل (قسم «عروضي») في Flutter
- نقطة نهاية مستقبلية للقراءة فقط: `GET /api/v1/customer/offers` (محمية بـ Sanctum).
- يرجع فقط العروض النشطة الصالحة المرتبطة بـ `customer_id` المصادق (مع `remaining_uses`, `ends_at`, `min_order_subtotal`, `distribution_type`).
- عند الدفع: يعرض `CartQuoteEngineService` العرض المطبّق تلقائياً أو يتيح اختيار/إدخال الكود.

---

## 13. مقارنة الخيارات المعمارية (لماذا محرك العروض والكوبونات الموحد؟)

| الخيار | الوصف | المميزات | العيوب | القرار |
|---|---|---|---|---|
| **أ — كود كوبونات بسيط فقط** | جدول `coupons` ثابت دون استهداف أو سجل `coupon_redemptions` | سريع جداً في التنفيذ | لا يدعم العروض التلقائية، ولا يحل مشكلة الإرجاع الجزئي أو التزامن العام | ❌ مرفوض |
| **ب — محرك قواعد عروض ضخم** | شروط ديناميكية معقدة وتجميع متعدد الطبقات | مرونة قصوى | تعقيد مفرط، مخاطر أخطاء تسعير وضغط أداء على Hostinger MySQL | ❌ مرفوض |
| **ج — محرك العروض والكوبونات الموحد (نسخة أولية مركّزة)** | الجداول الأربعة (`coupons`, `coupon_customers`, `coupon_scopes`, `coupon_redemptions`) + أعمدة `order_items` الإضافية + `CouponEvaluationService` موحّد | يدعم الكوبونات العامة والمخصصة للعميل والتلقائية والتصنيفات مستقبلاً دون إعادة بناء، ويحافظ على سرعة Hostinger وترتيب الأقفال الحالي | يتطلب تنفيذاً منظماً عبر `10E.1 → 10E.6` | ✅ **مُعتمد كمقترح معماري** |
