# Phase 10D.1 — تقرير إعادة تصميم واجهات اكتشاف المنتجات وتحليل العملاء

**تاريخ التنفيذ:** 30 ديسمبر 2026  
**الحالة:** `مكتمل محلياً — بانتظار المراجعة البصرية في المتصفح`  
**القيود الملتزم بها:**
- تم إيقاف **Phase 10E** (نظام الكوبونات والخصومات المستهدفة) بالكامل دون أي تعديل عليها.
- لم تتغيّر أي ألوان أو CSS Variables أو Design Tokens أو القائمة الجانبية أو الوضع الفاتح/الداكن.
- لم تتغيّر أوزان خوارزميات Product Discovery أو التخصيص.
- لم تُنفّذ أي Migrations أو نشر أو تعديل على الإنتاج.

---

## 1. الأسباب الجذرية التي تم اكتشافها وإصلاحها

| المشكلة الظاهرة في الصور | السبب الجذري الدقيق في الكود | الإصلاح المنفّذ |
|---|---|---|
| **قسم «أكثر التصنيفات تفاعلاً» فارغ رغم وجود مشاهدات** | `DiscoveryAdminStatusController` كان ينفذ `INNER JOIN` على `products.primary_category_id` فقط، فيستبعد كل منتج مرتبط بتصنيف عبر `product_category_mappings` دون تعيين `primary_category_id` صريح. | حساب التصنيف الفعّال باستخدام `primary_category_id` مع fallback إلى أول تصنيف نشط في `product_category_mappings`. |
| **عمود التصنيف في معاينة التوصيات يعرض شرطة (`-`)** | `ProductDiscoveryService::previewForCustomer()` كان ينفذ `leftJoin` على `p.primary_category_id` فقط. | تمرير `primaryCategory` مع fallback إلى أول تصنيف نشط من `$categoriesByProduct`. |
| **تكرار علامة تجارية واحدة في 7 من 8 توصيات** | `previewForCustomer()` كان يرتّب حسب `relevance_score` فقط (`uasort`) ويتجاهل `ExplorationService::mix()` و`DiversityRankingService::rerank()`. | تمرير المعاينة عبر **خط الاكتشاف والتنويع الفعلي الكامل** (`Exploration + Two-Stage MMR`) بـ `seed` ثابت للقراءة فقط — دون أي كتابة في قاعدة البيانات. |
| **ظهور نصوص إنجليزية ومفاتيح غير مترجمة** | المتحكمات الثلاثة كانت تفتقد خصائص مشاركة الترجمة عبر Inertia (`$inertiaModuleConfigKey`, `$inertiaModuleFallbackName`, `$inertiaTranslationNamespaces`, `$inertiaTranslationGroups` مع `parent::__construct()`). | إضافتها للمتحكمات الثلاثة + ترجمة `customer_engagement_enabled` وجميع المفاتيح الجديدة بالعربية والإنجليزية. |
| **أرقام هندية (`٠، ١، ٨، ١٢٨`) واتجاه RTL غير منضبط** | استخدام `'ar-YE'` داخل `Intl.NumberFormat`. | التوحيد على `'en-US'` مع `dir="ltr" tabular-nums` لكل الأرقام والتواريخ والنسب. |
| **نصوص مراحل قديمة وأسماء جداول** | نصوص مثل `Phase 10B/10C` و`product_daily_metrics` كانت معروضة مباشرة. | حذف إشارات المراحل القديمة ونقل التفاصيل التقنية إلى `<details>` قابلة للتوسيع في تبويب «صحة النظام» فقط. |

---

## 2. الشاشات المعاد تصميمها

### 2.1 شاشة اكتشاف المنتجات الذكي — [discovery-status.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/pages/discovery-status.tsx)
أُعيد تنظيمها إلى **4 تبويبات نظيفة**:
1. **نظرة عامة:** 8 بطاقات مؤشرات مستقلة (الظهور، فتح التفاصيل، المشاهدات المطولة، المفضلة، السلة، المشتريات، المرتجعات، والعملاء النشطين وفق الصلاحيات) — كل بطاقة قابلة للضغط لتصفية أداء المنتجات + تاريخ بدء البيانات + رسم ذكي (`BarChart` ليوم واحد / `AreaChart` لعدة أيام) + أشرطة أكثر التصنيفات تفاعلاً.
2. **أداء المنتجات:** قائمة مجمّعة على الخادم (بحث + فرز + ترقيم صفحات، دون N+1) تعرض **صور المنتجات الحقيقية** والاسم والتصنيف والعلامة التجارية والسعر والمؤشرات الكاملة.
3. **تحليل العملاء:** ملخص العدد النشط وذوي ملفات الاهتمامات مع زر فتح جدول العملاء الأكثر تفاعلاً.
4. **صحة النظام:** جميع مفاتيح التفعيل المترجمة، تغطية حساب الدرجات وأوزانها، الطابور والدفعات المعلقة/الفاشلة، الجلسات النشطة، وكتلة `<details>` اختيارية للمعرفات التقنية.

### 2.2 قائمة العملاء الأكثر تفاعلاً — [active-customers.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/pages/active-customers.tsx)
- 3 بطاقات ملخص في الأعلى (العملاء النشطون، نشطون دون شراء، لديهم ملفات اهتمامات — محكومة بالصلاحيات).
- شريط بحث وفلاتر وترتيب مبسّط، وجدول واضح بدرجة النشاط والمستوى النصي والتصنيف المفضل وآخر نشاط وزر **«عرض الملف»** (دون أي أزرار خصومات أو كوبونات).

### 2.3 ملف نشاط العميل — [customer-insights.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/pages/customer-insights.tsx)
- **صفحة تحليلية موحدة** (دون الحاجة للتنقل بين 4 تبويبات لفهم العميل):
  - رأس صفحة يعرض الاسم، الجنس، تاريخ التسجيل، آخر نشاط، مستوى النشاط، حالة الشراء، وحالة التخصيص + فلتر `1 / 7 / 30` يوماً.
  - شريط المؤشرات المستقلة + رسم بياني ذكي (`BarChart` عند وجود يوم واحد فقط بدلاً من رسم خطي فارغ).
  - ملخص الاهتمامات بأشرطة مقارنة للتصنيفات والعلامات التجارية مع توضيح أن الملف تراكمي متقادم زمنياً، وإخفاء الدرجة الخام/الثقة/الإشارات داخل `<details>`.
  - بطاقة الطلبات والخصوصية (وفق `view_orders`).
  - **شبكة بطاقات المنتجات المقترحة (4 أعمدة)** بصور المنتجات الحقيقية والأسعار والتصنيف والعلامة التجارية و**سبب التوصية الموثّق** من المحرك، مع تنبيه واضح أنها معاينة حية وليست سجل تصفح أو جلسة مجمدة.

---

## 3. الملفات المعدّلة

- [ProductDiscoveryService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ProductDiscoveryService.php)
- [DiscoveryAdminStatusController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/DiscoveryAdminStatusController.php)
- [ActiveCustomersAdminController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/ActiveCustomersAdminController.php)
- [CustomerInsightsAdminController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/CustomerInsightsAdminController.php)
- [discovery-status.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/pages/discovery-status.tsx)
- [active-customers.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/pages/active-customers.tsx)
- [customer-insights.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/pages/customer-insights.tsx)
- [Modules/Shop/lang/ar/product.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/lang/ar/product.php)
- [Modules/Shop/lang/en/product.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/lang/en/product.php)

---

## 4. نتائج التحقق الفعلي

- **PHP Syntax Lint (`php -l`):** نجح دون أخطاء على جميع ملفات PHP الأربعة المعدّلة.
- **PHPUnit (انحدار):**
  - `CustomerInsightsProfileTest` — **PASS** (`2/2 tests, 40 assertions`)
  - `ActiveCustomersAnalyticsTest` — **PASS** (`2/2 tests, 21 assertions`)
  - `CustomerDailyEngagementTest` — **PASS** (`3/3 tests, 27 assertions`)
  - **الإجمالي: `7/7 tests, 88 assertions`**
- **بناء واجهة الإدارة (`npm run build`):** **PASS** (`vite v8.3.7`, `5519 modules transformed` في `1m 6s`).

---

## 5. الخطوة المتبقية للمراجعة البصرية
لم تُلتقط لقطات متصفح آلية في هذه الجلسة؛ يُرجى تنفيذ تحديث قوي (`Ctrl+F5`) ومراجعة الصفحات الثلاث محلياً باللغتين العربية والإنجليزية وفي الوضعين الفاتح والداكن مع حالات:
- عميل لديه سجل تفاعلات غني.
- عميل جديد بلا نشاط.
- عميل أوقف التخصيص.
- مشرف محدود الصلاحيات.
