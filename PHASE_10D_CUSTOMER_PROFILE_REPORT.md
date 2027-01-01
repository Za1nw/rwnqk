# RWNAQK Customer Engagement & Insights — Phase 10D Report
## Customer Insights Profile

**تاريخ التنفيذ:** 30 ديسمبر 2026  
**الحالة:** `Done locally` (مكتمل محلياً ومُتحقق منه — بانتظار المراجعة البصرية وموافقة المالك قبل Phase 10E)  
**الفرع (`rwnaqk-backend`):** `feature/product-discovery`

---

## 1. نطاق المرحلة وما تم إنجازه

نُفّذت **Phase 10D — Customer Insights Profile** فوق البنية الحالية لـ **Product Discovery Engine V2.0** و**Phase 10B/10C** دون تعديل أوزان أو خوارزميات ترتيب المنتجات، ودون إنشاء نظام عملاء منفصل أو صفحة تفاصيل مكررة، ودون البدء بـ **Phase 10E**.

> **ملاحظة معمارية مهمة:** وحدة `Modules/Customer` لا تحتوي حالياً على صفحة `show` مستقلة للعميل (بل جدول `customers.tsx` مع أدراج جانبية فقط). لذلك أُضيفت صفحة ملف النشاط والاهتمامات تحت مسار الاكتشاف الإداري الحالي `discovery/customers/{customer}` مع ربطها مباشرة من قائمة العملاء ومن جدول العملاء الأكثر تفاعلاً.

---

## 2. الملفات المُضافة والمعدّلة

### Backend (`d:\project\laravel\app-rwnaqk\rwnaqk-backend`)
- [CustomerInsightsAdminController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/CustomerInsightsAdminController.php) *(جديد)*
  - محمي بصلاحية `view_customer_engagement|view_customer_interests|view_product`.
  - يعرض ملخص النشاط للعميل (`1 / 7 / 30` يوماً)، درجة النشاط (`0–100`) ومستوى النشاط، تاريخ بدء توفر البيانات، والمنطقة الزمنية المعتمدة (`UTC` و`Asia/Aden (UTC+3)`).
  - يجلب الاتجاه اليومي الفعلي من `customer_daily_engagement` دون اختراع نقاط زمنية سابقة لتوفر البيانات.
  - يعرض ملف الاهتمامات من `customer_interest_profiles` مع ربط أسماء التصنيفات والعلامات التجارية المترجمة (دون عرض `interest_id` مجرداً ودون تقديم الدرجة الخام كنسبة مئوية).
  - يعرض ملخص الطلبات والتصنيف التجاري المميز بين: عميل نشط لم يشترِ خلال الفترة، عميل لم يشترِ مطلقاً، عميل متكرر الشراء.
  - يعرض حالة الخصوصية وإيقاف التخصيص (`user_setting.personalization_opt_out`) مع توضيح أن `marketing_consent` غير مسجّل بعد في قاعدة البيانات (`Not collected yet`).
- [ProductDiscoveryService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ProductDiscoveryService.php)
  - أُضيفت الدالة للقراءة فقط `previewForCustomer(int $customerId, mixed $rawCustomerGender, bool $optOut = false, int $limit = 8): array`.
  - تعتمد على `->toBase()` و`scoreLightweightCandidates()` ومخرجات محرك الاكتشاف الفعلي بهوية العميل المعروض (وليس هوية المشرف الإداري).
  - **ضمان القراءة فقط (Read-only):** لا تنشئ `product_discovery_sessions`، لا تسجل `impressions` أو `views`، لا تعدل `customer_interest_profiles` أو `product_ranking_scores`.
- [ActiveCustomersAdminController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/ActiveCustomersAdminController.php) *(تحصين Phase 10C)*
  - تحديث Middleware الصلاحية إلى `view_customer_engagement|view_product`.
  - إضافة Tie-breaker حتمي: `ORDER BY MAX(cde.last_interaction_at) DESC, cde.customer_id ASC`.
- [OrderFulfillmentService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/OrderFulfillmentService.php) و[OrderWorkflowService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/OrderWorkflowService.php) *(تحصين Phase 10C)*
  - استبدال `catch (\Throwable)` الصامت بتسجيل `Log::warning('discovery.fulfillment_sync_failed', ...)` و`Log::warning('discovery.hub_delivery_sync_failed', ...)`.
- [PermissionRoleTableSeeder.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/database/seeders/Auth/PermissionRoleTableSeeder.php)
  - إضافة الصلاحيتين الثابتتين `view_customer_engagement` و`view_customer_interests` (`is_fixed => true`).
- [web.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/routes/web.php)
  - إضافة المسار `GET discovery/customers/{customer}` بالاسم `product.products.discovery.customer_insights` مع قيد `whereNumber('customer')`.
- ملفات الترجمة:
  - [Modules/Shop/lang/ar/product.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/lang/ar/product.php)
  - [Modules/Shop/lang/en/product.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/lang/en/product.php)
  - [Modules/Customer/lang/ar/customer.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Customer/lang/ar/customer.php) *(إضافة `'Activity & Interests' => 'النشاط والاهتمامات'`)*
  - [Modules/Customer/lang/en/customer.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Customer/lang/en/customer.php) *(إضافة `'Activity & Interests' => 'Activity & Interests'`)*

### Admin Frontend (`React / Inertia / shadcn/ui`)
- [customer-insights.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/pages/customer-insights.tsx) *(جديد)*
  - مبنية بالكامل بمكونات `shadcn/ui`: `Card`, `Tabs`, `Progress`, `Badge`, `Button`, `Table`, `Alert`, و`ChartContainer` + `AreaChart`.
  - أربعة تبويبات: **ملخص النشاط**، **الاهتمامات**، **معاينة التوصيات**، **الطلبات والخصوصية**.
  - فلتر فترة `1 / 7 / 30` يوماً مع عرض صريح للمنطقة الزمنية (`UTC` و`Asia/Aden (UTC+3)`).
- [active-customers.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/pages/active-customers.tsx)
  - تحديث زر الإجراء للانتقال إلى `/{basePath}/{customer_id}` («النشاط والاهتمامات»).
- [customerActionsCell.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Customer/resources/assets/admin/cells/customerActionsCell.tsx)
  - إضافة خيار **«النشاط والاهتمامات»** في قائمة إجراءات جدول العملاء الحالي للانتقال إلى `{base}/products/discovery/customers/{customer.id}`.

### الاختبارات
- [CustomerInsightsProfileTest.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/tests/Feature/CustomerInsightsProfileTest.php) *(جديد)*
  - التحقق من عزل بيانات عميلين مختلفين، وصلاحية `view_customer_engagement`، ورفض غير المصرح لهم بـ `403`، واحترام إيقاف التخصيص (`personalization_opt_out`)، والتأكد من أن معاينة التوصيات لا تكتب أي جلسات أو مقاييس.

---

## 3. نتائج التحقق الفعلي

### PHP Syntax Lint (`php -l`)
- `ProductDiscoveryService.php` — `No syntax errors detected`
- `CustomerInsightsAdminController.php` — `No syntax errors detected`
- `ActiveCustomersAdminController.php` — `No syntax errors detected`
- `OrderFulfillmentService.php` — `No syntax errors detected`
- `OrderWorkflowService.php` — `No syntax errors detected`

### PHPUnit (مُنفّذة محلياً)
| ملف الاختبار | النتيجة |
|---|---|
| `Modules/Shop/tests/Feature/CustomerInsightsProfileTest.php` | **PASS** — `1 test, 18 assertions` (`2.82s`) |
| `Modules/Shop/tests/Feature/ActiveCustomersAnalyticsTest.php` | **PASS** — `2 tests, 20 assertions` (`3.12s`) |
| `Modules/Shop/tests/Feature/CustomerDailyEngagementTest.php` | **PASS** — `3 tests, 27 assertions` (`5.11s`) |
| **الإجمالي** | **PASS — `6/6 tests, 65 assertions`** |

### بناء واجهة الإدارة (`npm run build`)
- **PASS** — `vite v8.3.7` + `@laravel/vite-plugin-wayfinder`
- `5519 modules transformed`
- زمن البناء: `1m 11s`

---

## 4. ملاحظات متبقية وقيود محفوظة

1. **موافقة التسويق (`marketing_consent`):** لا يوجد حقل `marketing_consent` في جدول `customers` حالياً؛ لذلك تُعرض الحالة صراحةً كـ **«غير مسجلة بعد» / `Not collected yet`**.
2. **الكوبونات والخصومات المستهدفة:** `CartQuoteEngineService::evaluateCoupon()` ما زال معطلاً ولا يوجد جدول `coupons`؛ لم يبدأ تنفيذ **Phase 10E**.
3. **الصلاحيات في قاعدة البيانات:** أُضيفت `view_customer_engagement` و`view_customer_interests` إلى `PermissionRoleTableSeeder.php` — يلزم تشغيل الـ seeder عند التجهيز البيئي لتوزيعها على الأدوار المطلوبة (مع بقاء `view_product` مدعوماً كبديل متوافق).
4. **المراجعة البصرية:** يُنصح بفتح الصفحة محلياً في المتصفح ومراجعة اتجاه RTL والرسوم البيانية على بيانات حقيقية قبل الموافقة النهائية والانتقال إلى **Phase 10E**.
5. **الإنتاج وGit:** لم تُنفّذ أي Migrations على الإنتاج، ولم يُعدّل `.env`، ولم يُنفّذ أي نشر أو تفعيل للـ Feature Flags.

---

## 5. التصحيحات الأمنية والوظيفية الإضافية (30 ديسمبر 2026)

1. **إزالة `view_product` كبديل:** حُذفت من Middleware في `CustomerInsightsAdminController` و`ActiveCustomersAdminController` (يُرفض حامله فقط بـ `403`).
2. **فصل الصلاحيات على بيانات الخادم:**
   - `view_customer_engagement` يتحكم في `engagement` و`daily_trend` و`data_available_since`.
   - `view_customer_interests` يتحكم في `interests` و`recommendations_preview` (وفلاتر/`top_category` في `ActiveCustomersAdminController`).
   - `view_orders` يتحكم في `orders` و`has_ever_purchased` وفلتر `never_purchased` / `active_no_purchase_period`.
3. **إضافة الصلاحيات بشكل تراكمي آمن:** أُنشئ الأمر `php artisan discovery:sync-permissions --role=admin` ([SyncCustomerInsightsPermissionsCommand.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Console/Commands/SyncCustomerInsightsPermissionsCommand.php)) الذي يستخدم `firstOrCreate` + `givePermissionTo` دون `syncPermissions()`.
4. **خطة استرداد مؤشرات الشراء:** أُنشئ الأمر Idempotent `php artisan discovery:reconcile-purchases --days=7` ([ReconcileDiscoveryPurchasesCommand.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Console/Commands/ReconcileDiscoveryPurchasesCommand.php)) لإعادة تمرير الكميات الموثوقة عبر `DiscoveryBusinessEventRecorder`.
5. **ضمان Opt-out في معاينة التوصيات:** عند `personalization_opt_out = true` يُمرَّر `gender = null` و`optOut = true` وتعيد الاستجابة `recommendations_mode = 'global_only_opt_out'` و`tier = 'anonymous'`.
6. **تحسين tie-breaker عند تساوي الدرجات:** الترتيب الحتمي الآن `score DESC, completed_orders DESC, last_interaction_at DESC, customer_id ASC`.
7. **نتائج الاختبارات بعد التصحيحات:**
   - `CustomerInsightsProfileTest`: **PASS** — `2/2 tests, 40 assertions`
   - `ActiveCustomersAnalyticsTest`: **PASS** — `2/2 tests, 21 assertions`
