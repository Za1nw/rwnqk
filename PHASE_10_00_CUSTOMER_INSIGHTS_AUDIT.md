# PHASE 10.0 — Read-only System Audit (Customer Engagement & Insights)

**التاريخ:** 30 ديسمبر 2026  
**المرجع:** `RWNAQK_Customer_Engagement_Implementation_Plan.md` (v1.0)  
**الوضع:** تدقيق للقراءة فقط — **لم يُعدَّل أي كود مصدري أو قاعدة بيانات أو إعدادات إنتاج، ولم تبدأ Phase 10A.**

---

## 1. حالة مستودع Git ونقطة الانطلاق

- **فرع Backend (`rwnaqk-backend`):** `feature/product-discovery` (يتابع `origin/feature/product-discovery`).
- **تغييرات غير محفوظة (Uncommitted):** ملفات Phases 2–9 وإصلاحات `DiscoveryEventFlusher` و`CustomerInterestService` ورابط القائمة الجانبية ما زالت غير committed محلياً (يُوصى بتقسيمها إلى Commits واضحة قبل بدء Phase 10A، دون إعادة كتابة تاريخ Git).
- **إصلاحات Product Discovery v2.0 المكتملة:**
  - `DiscoveryPrincipalResolver::resolveFromRequest()` يفحص حارس `sanctum` صراحةً.
  - `DiscoveryBatchAggregatorService` و`DiscoveryBusinessEventRecorder` و`WishlistApiController` مربوطة فعلياً بـ `CustomerInterestService`.
  - `DiscoveryEventFlusher` يبدأ المؤقت (45s) ويرفق `X-Guest-Token` للزوار فقط.

---

## 2. البنية الفعلية الحالية (مدعومة بمسارات الملفات والأسطر)

### 2.1 صفحة اكتشاف المنتجات الحالية والقائمة الجانبية
- **صفحة الإدارة:** `Modules/Shop/resources/assets/admin/pages/discovery-status.tsx` (186 سطراً).
- **Controller:** `Modules/Shop/app/Http/Controllers/DiscoveryAdminStatusController.php` (82 سطراً)، محمي بصلاحية `view_product` (السطر 29)، ويقرأ مباشرةً من الجداول المجمعة دون بيانات وهمية.
- **المسارات (`Modules/Shop/routes/web.php:39-40`):**
  - `GET admin/hidden/products/discovery` ← `product.products.discovery.index`
  - `GET admin/hidden/products/discovery/status` ← `product.products.discovery.status`
- **القائمة الجانبية:** مسجلة في `Modules/Shop/config/config.php:95-103` (`title: 'Product Discovery'`, `icon: 'Sparkles'`, `permission: ['view_product', 'view_shop']`)، ومُزامنة في جدول `menu_items` (`id=48`, `parent_id=28`).
- **فجوة الترجمة:** الصفحة تستخدم `useTranslation('product')` وتحتوي ~20 مفتاحاً إنجليزياً (`Ranking & Coverage`, `Scored Products`, `Queue & Event Backlog`, `Sessions & Personalization`...)؛ **فقط `'Product Discovery'` مترجم في `Modules/Shop/lang/ar/product.php:162`**!

### 2.2 مكتبات الواجهة القابلة لإعادة الاستخدام (`package.json`)
- `@inertiajs/react: ^3.0.0`
- `@tanstack/react-table: ^8.21.3`
- **`recharts: ^3.10.1`** (متاحة بالفعل للرسوم البيانية — **لا حاجة لأي مكتبة جديدة!**)
- `lucide-react: ^0.475.0`
- `react-i18next: ^16.5.3` + `i18next: ^25.8.0`
- مكونات Radix UI (`dialog`, `dropdown-menu`, `select`, `tooltip`, `checkbox`, `collapsible`...).

### 2.3 وحدة العملاء (`Modules/Customer`)
- **النموذج (`Modules/Customer/app/Models/Customer.php`):**
  - يستخدم `SoftDeletes` (السطر 31).
  - يحتوي على `gender` (السطر 43) و`user_setting` كـ `array` (السطران 46 و141 — يخزن `personalization_opt_out`).
  - **لا يوجد حقل صريح لموافقة التسويق (`marketing_consent` / `marketing_opt_in`).**
- **المسارات (`Modules/Customer/routes/web.php:9-44`):**
  - `Route::apiResource('customers', CustomerController::class)` (السطر 43) — **لا توجد صفحة تفاصيل عميل مستقلة (`customers/show`)**.
  - الواجهات الحالية هي جدول `customers.tsx` مع Drawers/Dialogs فقط (`CustomerDrawerForm`, `CustomerAddressesDrawer`, `CustomerPasswordDialog`, `CustomerWalletTopUpDialog`).
- **حذف الحساب (`Modules/Customer/app/Pipelines/AccountDeletion/PurgeEphemeralCustomerDataStage.php:10-30`):**
  - يحذف `WishList`, `Cart`, `PhoneOtpChallenge`, وصورة الملف الشخصي فقط.
  - **فجوة:** لا يستدعي بعد `CustomerInterestService::deleteProfileForCustomer($customer->id)` ولا يلغي `product_discovery_sessions` (ويجب ربطه لاحقاً أيضاً بـ `customer_daily_engagement`).

### 2.4 نظام الكوبونات والخصومات (`Modules/Shop`) — **فجوة جوهرية**
- **`Modules/Shop/app/Services/CartQuoteEngineService.php:315-322`:**
  ```php
  public function evaluateCoupon(Customer $customer, string $code, float $netSubtotal): array
  {
      return [
          'valid' => false,
          'discount_amount' => 0.0,
          'message' => 'نظام الكوبونات وأكواد الخصم غير مفعّل حالياً.',
      ];
  }
  ```
- **الجدول الوحيد الموجود:** `customer_coupon_quotas` (`Modules/Shop/database/migrations/2026_09_05_000007_create_customer_coupon_quotas_table.php:14-23`)، ويحتوي `user_id` (مرتبط بـ `users` وليس `customers`!), `coupon_code`, `used_count`.
- **تضارب مرصود في النموذج:** `Modules/Shop/app/Models/CustomerCouponQuota.php:15-16` يحتوي كلاً من `user_id` و`customer_id` في `$fillable`.
- **الخلاصة:** **لا يوجد حالياً جدول `coupons` ولا واجهة إدارة كوبونات ولا منطق استرداد فعلي**! المرحلة 10E ستحتاج توسعة محدودة (جدول `coupons` + جدول تدقيق أو حقول `customer_id` + تفعيل `evaluateCoupon` + حماية الاسترداد المتزامن) بعد اعتماد المالك.

### 2.5 جداول الاكتشاف الحالية القابلة لإعادة الاستخدام
| الجدول | الغرض | قابل لإعادة الاستخدام في Phase 10؟ |
|---|---|---|
| `product_daily_metrics` | مؤشرات المنتجات اليومية المجمعة | **نعم (10A)** — لكنها على مستوى المنتج فقط |
| `product_ranking_scores` | درجات المنتجات العامة وتغطية الحساب | **نعم (10A)** |
| `customer_interest_profiles` | اهتمامات العميل (حد 20 تصنيفاً + 10 علامات) | **نعم (10C / 10D / 10E)** |
| `product_discovery_sessions` | الجلسات النشطة وحجم الـ Snapshots | **نعم (10A صحة النظام)** |
| `discovery_event_batches` / `discovery_backlog_counters` / `discovery_event_dedup_keys` | حالة الطابور والمعالجة الخلفية | **نعم (10A صحة النظام)** |
| `orders` / `order_items` / `fulfillment_items` | الطلبات المكتملة والمرتجعات الموثوقة | **نعم (10B / 10C / 10D)** |
| `wish_lists` | المفضلة الموثوقة | **نعم (10B / 10D)** |

### 2.6 الصلاحيات (`database/seeders/Auth/PermissionRoleTableSeeder.php`)
- الصلاحيات المؤكدة: `view_orders`, `add_orders`, `add_order_addresses`, `edit_orders`, `confirm_orders` (بالإضافة إلى `view_product`, `view_shop`, `view_customer` في Modules).
- **لا توجد صلاحيات مستقلة** بعد لإصدار خصومات موجهة (`issue_targeted_discounts`) أو عرض تحليلات العملاء الحساسة (`view_customer_insights`).

---

## 3. الفجوات بين النظام الحالي وخطة Phase 10

| المرحلة | الفجوة الرئيسية | الحل المقترح (أقل توسعة آمنة) |
|---|---|---|
| **10A — Dashboard Localization** | ~20 مفتاحاً إنجليزياً غير مترجم في `discovery-status.tsx`، ولا توجد تبويبات (نظرة عامة / صحة النظام) أو فلاتر 1/7/30 يوماً للمؤشرات اليومية | ترجمة كاملة AR/EN في `Modules/Shop/lang/{ar,en}/product.php`، وتنظيم التبويبات باستخدام مكونات Radix/shadcn + `recharts` الموجودة |
| **10B — Customer Daily Engagement** | لا يوجد جدول لتجميع نشاط كل عميل يومياً | إنشاء جدول `customer_daily_engagement` بمفتاح أساسي `(customer_id, metric_date)` وتحديثه ذرياً داخل `DiscoveryBatchAggregatorService` و`DiscoveryBusinessEventRecorder` |
| **10C — Most Engaged Customers** | لا توجد قائمة عملاء مرتبة بدرجة النشاط التجاري | صفحة فرعية وتبويب يقرأ باستعلامات مجمّعة من `customer_daily_engagement` + `customer_interest_profiles` + الطلبات المكتملة دون N+1 |
| **10D — Customer Insights Profile** | لا توجد صفحة تفاصيل عميل مستقلة (Drawers فقط) | إنشاء مسار/صفحة تفاصيل عميل أو Drawer موسع بتبويب «النشاط والاهتمامات» وربطه من قائمة العملاء والأكثر تفاعلاً |
| **10E — Segments & Discounts** | `CartQuoteEngineService::evaluateCoupon()` عبارة عن stub غير مفعّل ولا يوجد جدول `coupons` | **يتطلب قرار المالك أولاً:** تصميم جدول `coupons` خفيف يدعم `customer_id` (أو كوبون مخصص لعميل واحد) + صلاحية منفصلة + سجل تدقيق، وربط `customer_coupon_quotas` |
| **الخصوصية وحذف الحساب** | `PurgeEphemeralCustomerDataStage` لا يحذف `customer_interest_profiles` ولا الجلسات ولا `customer_daily_engagement` | إضافة مرحلة تنظيف فورية داخل Pipeline حذف الحساب |

---

## 4. تقدير استهلاك قاعدة البيانات (InnoDB)

| الجدول الجديد المقترح | الحجم عند 1,000 عميل نشط يومياً × 30 يوماً | الحجم عند 10,000 عميل × 30 يوماً | سياسة الاحتفاظ |
|---|---|---|---|
| `customer_daily_engagement` (~160–200 B/صف مع الفهارس) | ~30,000 صف (**~5.7 MiB**) | ~300,000 صف (**~57 MiB**) | تنظيف دوري متدرج (`prune_chunk_size=500`) بعد **30 يوماً** |
| `coupons` (المرحلة 10E فقط) | صف واحد لكل خصم صادر | صغير جداً (< 1 MiB للآلاف) | حسب سياسة المحاسبة والتدقيق |

*(مقارنة بـ `customer_interest_profiles` الموجود: بحد أقصى 30 صفاً/عميل.)*

---

## 5. مخاطر الأداء والأمان والتوافق

1. **خطر تداخل الصلاحيات:** فصل `view_customer_insights` عن `issue_targeted_discounts` حتى لا يملك كل من يرى المنتجات أو العملاء حق إصدار كوبونات خصم.
2. **خطر الخلط بين الخصوصية والتسويق:** `personalization_opt_out` في `customers.user_setting` لا يساوي موافقة تسويقية؛ يجب عدم إرسال أي رسائل أو خصومات تلقائية ضمن Phase 10.
3. **خطر تضارب `user_id` مقابل `customer_id` في `customer_coupon_quotas`:** يجب معالجة هذا التضارب قبل تفعيل استرداد الكوبونات في Phase 10E.
4. **خطر N+1 في صفحة العملاء الأكثر تفاعلاً:** الاعتماد على `GROUP BY customer_id` في MySQL على نطاق زمني مفهرس (`idx_cde_date_customer`).
5. **خطر غياب `customer_interest_profiles` في حذف الحساب:** يجب سد الفجوة في `PurgeEphemeralCustomerDataStage` بالتوازي مع Phase 10B.

---

## 6. القرارات المطلوبة من المالك قبل بدء Phase 10A

1. **الاسم والموقع في القائمة:** اعتماد «اكتشاف المنتجات الذكي» أم تغييره إلى «تحليلات الاكتشاف»؟
2. **واجهة ملف العميل (10D):** هل ننشئ صفحة تفاصيل عميل جديدة (`/customers/{id}`) أم تبويباً داخل Drawer موسع؟
   - *التوصية:* صفحة تفاصيل عميل خفيفة `/customers/{id}` أو تبويب داخلها تتيح مشاركة الرابط المباشر من قائمة العملاء والأكثر تفاعلاً.
3. **الاحتفاظ بـ `customer_daily_engagement` (10B):** اعتماد **30 يوماً** مبدئياً مع التنظيف المتدرج (`chunk=500`)؟
4. **موافقة التسويق:** هل نكتفي بعرض «غير محدد / غير متاح» حتى يُضاف حقل موافقة تسويقية صريح، أم يُضاف حقل `marketing_consent` اختياري؟
5. **نطاق نظام الكوبونات (10E):** الموافقة على إنشاء جدول `coupons` خفيف (مخصص لعميل واحد كإصدار أول) وتفعيل `CartQuoteEngineService::evaluateCoupon()` عند الوصول إلى 10E، مع إصلاح مرجع `customer_id` في `customer_coupon_quotas`.
6. **تخفيف فجوة `PurgeEphemeralCustomerDataStage`:** الموافقة على إضافة حذف `customer_interest_profiles` والجلسات و`customer_daily_engagement` داخل Pipeline حذف الحساب ضمن Phase 10B.

---

**الحالة:** متوقف بعد إتمام التدقيق للقراءة فقط، بانتظار موافقتك على القرارات أعلاه وتصريح بدء **Phase 10A**.
