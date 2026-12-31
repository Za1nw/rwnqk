# PHASE 10C — Most Engaged Customers Report

**التاريخ:** 30 ديسمبر 2026  
**الحالة:** مكتملة محلياً (مع إغلاق فجوة ربط دورة حياة الطلب التجارية) — بانتظار اعتماد **Phase 10D**.  
**القيود:** لم يُنشأ نظام كوبونات (10E)، ولم تُعدَّل خوارزميات أو أوزان Product Discovery v2.0، ولم تُنفذ Migrations أو نشر على الإنتاج.

---

## 1. إغلاق فجوة التكامل التجاري للطلبات (Order Lifecycle Integration)

تم ربط `DiscoveryBusinessEventRecorder` مباشرةً بنقاط الإكمال والإرجاع الفعلية الموثوقة (محمية بـ `try/catch` حتى لا تؤثر إطلاقاً على المعاملات التجارية):

1. **[OrderFulfillmentService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/OrderFulfillmentService.php):**
   - استدعاء `syncDiscoveryFulfillmentSafe()` داخل `recordDeliveryOutcome()` و`recordReturn()`.
   - تمرير `$order->customer_id` الموثوق، واستدعاء `syncFulfillmentItemQuantities()` للكميات المسلمة/المرتجعة، و`recordCompletedOrder()` **مرة واحدة فقط** عندما يصل الطلب إلى `delivery_status === 'delivered'`.
2. **[OrderWorkflowService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/OrderWorkflowService.php):**
   - داخل `completeHubOrderDelivery()` يتم تمرير الكميات المسلمة لـ `syncFulfillmentItemQuantities()` وتسجيل `recordCompletedOrder()` **مرة واحدة فقط** للطلب.

---

## 2. محرك درجة النشاط التجاري المستقل

- **[CustomerEngagementScoreCalculator.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/CustomerEngagementScoreCalculator.php)** (`version = 'engagement_v1.0'`)
- **الأوزان المعتمدة (منفصلة تماماً عن Product Discovery V2.0):**
  - `impression`: `0`
  - `viewed`: `1` (سقف `50`)
  - `engaged_view`: `+2` إضافية (سقف `30`)
  - `favorited`: `5` (سقف `20`)
  - `added_to_cart`: `8 × 0.5 = 4` (تخفيض ثقة Flutter، سقف `20`)
  - `completed_order`: `15` (مصدر تجاري موثوق)
- **التطبيع إلى `0–100`:**
  \[
  \text{score} = 100 \times \left(1 - e^{-\text{raw}/40}\right)
  \]
  *(تشبّع ناعم يمنع التضخم اللانهائي بالمشاهدات المتكررة ولا يُقدَّم كاحتمال شراء مؤكد.)*

---

## 3. الخادم وواجهة الإدارة (shadcn/ui)

- **Controller:** [ActiveCustomersAdminController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/ActiveCustomersAdminController.php)
  - محمي بصلاحية `view_product` (`403` لغير المخولين).
  - بحث وفلاتر وترتيب وPagination بالكامل على الخادم (`period=1|7|30`, `search`, `sort`, `segment=all|active_no_purchase_period|never_purchased`, `category_id`, `brand_id`).
  - يستخدم `CASE WHEN` القياسي (ANSI SQL) المتوافق مع MySQL/MariaDB وSQLite معاً.
  - استعلامات مجمعة دون N+1، ويقرأ `top_category` من `customer_interest_profiles` دون جمع `signal_count`، ويتحقق من `never_purchased` مباشرةً من جدول `orders`.
  - يعرض `data_available_since` والمنطقة الزمنية **`UTC`** مقابل توقيت المتجر **`Asia/Aden (UTC+3)`**.
- **الواجهة:** [active-customers.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/pages/active-customers.tsx)
  - مبنية بمكونات **shadcn/ui** (`Card`, `Table`, `Badge`, `Input`, `Select`, `Button`, `Progress`, `Alert`).
  - مرتبطة بتبويب «العملاء الأكثر تفاعلاً» داخل [discovery-status.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/pages/discovery-status.tsx) والمسار `GET admin/hidden/products/discovery/customers` (`product.products.discovery.customers`).
- **الترجمات:** إضافة ~37 مفتاحاً جديداً في `Modules/Shop/lang/{ar,en}/product.php` مع دعم RTL/LTR والوضع الداكن.

---

## 4. نتائج الاختبارات الفعلية

- **PHPUnit ([ActiveCustomersAnalyticsTest.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/tests/Feature/ActiveCustomersAnalyticsTest.php) + `CustomerDailyEngagementTest.php`):**
  ```text
  PHPUnit 12.5.33
  OK (5 tests, 47 assertions)
  Time: 00:08.331, Memory: 80.00 MB
  ```
- **بناء واجهة الإدارة (`npm run build`):**
  - **`exit code 0`** — `5518 modules transformed`، اكتمل في **`1m 26s`**.

---

## 5. الخطوة التالية (بانتظار اعتمادك)

**Phase 10D — Customer Insights Profile:** تبويب «النشاط والاهتمامات» داخل ملف العميل مع ملخص النشاط واتجاه الأيام وأقوى التصنيفات والعلامات التجارية وحالة التخصيص والطلبات السابقة.
