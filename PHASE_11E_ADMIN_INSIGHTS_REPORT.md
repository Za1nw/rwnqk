# RWNAQK Product Discovery V3.0 — Phase 11E: Contextual Customer Insights & Admin Explainability Report

**التاريخ:** 30 ديسمبر 2026  
**الحالة:** مكتمل محلياً ومُختبر على PHPUnit وFlutter Test و`npm run build` — بانتظار الاعتماد قبل بدء Phase 11F  
**الفرع:** `feature/product-discovery`  
**المرجع المعماري:** `RWNAQK_Product_Discovery_V3_Implementation_Plan.md` + [PHASE_11D_SESSION_INTENT_REPORT.md](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/PHASE_11D_SESSION_INTENT_REPORT.md)

---

## 1. الملخص التنفيذي

تم تطوير صفحات الإدارة القائمة مباشرة (دون إنشاء نظام عملاء أو لوحة اكتشاف منفصلة) مع الالتزام التام بمكونات `shadcn/ui` والترجمة `AR/EN` ودعم `RTL` والوضع الداكن وصلاحيات الخادم الصارمة، ودون تغيير أي أوزان ترتيب أو تنويع أو معادلة V3 أو `Seeded Shuffle` أو بدء نظام الخصومات:

1. **ملف العميل ([CustomerInsightsAdminController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/CustomerInsightsAdminController.php) + [customer-insights.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/pages/customer-insights.tsx)):**
   - فصل واضح بين **نية التسوق الحديثة النشطة** (`customer_recent_intents` مع شرط `expires_at > NOW()` لاستبعاد الصفوف المنتهية) و**الاهتمامات السياقية طويلة الأمد** (`customer_context_interests`).
   - عرض السياق المركب الكامل: التصنيف الفرعي الفعلي + العلامة التجارية (أو شارة «غير محدد العلامة») + الجمهور المستهدف (`رجالي` / `نسائي` / `للجنسين` / `غير محدد`) + القوة النسبية + ثقة الخوارزمية (مع تنبيه صريح أنها **ليست احتمال شراء**) + إشارات السياق (مع تنبيه أنها **ليست مجموع التفاعلات الفريدة**) + آخر تفاعل ووقت الانتهاء للنية الحديثة.
   - الإبقاء على V2 داخل قسم مطوي مرجعي (`Legacy V2 Summary`) دون خلطه بأرقام V3.
   - ترقية **معاينة التوصيات للقراءة فقط** لتعرض نتيجة V3 الفعلية مع شارة وضع المحرك (`Engine Mode`) وسبب واضح لكل منتج (`مطابق لنية تسوق حديثة` / `مطابق للسياق المركب` / `اهتمامات العميل` / `جمهور مستهدف` / `منتج حديث` / `قليل الظهور` / `شائع في المتجر` / `رجوع عام آمن` / `إيقاف التخصيص`) + شارة الجمهور الفعلي للمنتج، مع **صفر كتابة** في الجلسات أو المؤشرات أو ملفات العملاء.
2. **العملاء الأكثر تفاعلاً ([ActiveCustomersAdminController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/ActiveCustomersAdminController.php) + [active-customers-table.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/components/active-customers-table.tsx)):**
   - إضافة **الفلترة بالسياق المركب** (`تصنيف + علامة تجارية بما في ذلك "غير محدد العلامة" brand_id=0 + جمهور مستهدف`) عبر استعلام `EXISTS` على **صف واحد** داخل `customer_context_interests` — ما يمنع تماماً تركيب نتائج خاطئة من سياقات متفرقة.
   - عرض أعلى سياق مركب (`top_context`: تصنيف + علامة + جمهور) لكل عميل في الصفحة عبر استعلام مجمّع واحد لمعرفات الصفحة الحالية فقط (`0 N+1`).
3. **لوحة صحة الاكتشاف وجودة الكتالوج ([DiscoveryAdminStatusController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/DiscoveryAdminStatusController.php) + [discovery-status.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/pages/discovery-status.tsx)):**
   - إضافة بطاقة **جودة بيانات الكتالوج** الحقيقية (`Audience Coverage %`، `منتجات متعددة الفروع الملتبسة`، `منتجات بلا تصنيف فعال`، `منتجات بلا علامة تجارية`، `التصنيفات ذات جمهور محدد`) مع روابط مباشرة لإدارة المنتجات والتصنيفات والعلامات التجارية لتصحيح البيانات.
   - إضافة بطاقة **صحة محرك V3 والنية الحديثة** بمؤشرات قاعدة البيانات الفعلية فقط (دون أي تقديرات نظرية): `engine_mode` الفعلي، عدد سجلات وعملاء السياقات الطويلة والحديثة النشطة، آخر تفاعل حديث، وتوزيع الجلسات النشطة حسب `ranking_version` (`v1.0-ctx3` / `v1.0-global` / `v1.0`)، وإظهار أعلام V3 الأربعة وعلم `force_global_fallback`.
4. **التحقق من توافق Flutter مع `404` و`410`:**
   - إضافة اختبار صريح في [discovery_integration_test.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/test/modules/catalog/discovery_integration_test.dart) يثبت أن استجابة `404 session_not_found` و`410 session_expired` على cursor قديم تُعيد ضبط الجلسة وتبدأ صفحة جديدة (`cursor: null`) دون أي حلقة إعادة محاولة (`retry loop`).

---

## 2. مصفوفة التحقق من المتطلبات الخمسة عشر

| # | المتطلب | الحالة | الدليل |
|---:|---|---|---|
| 1 | تطوير الصفحات القائمة بـ `shadcn/ui` والترجمة `AR/EN` و`RTL` والوضع الداكن | **PASS** | تعديل الصفحات القائمة فقط + `48` مفتاح ترجمة في [ar/product.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/lang/ar/product.php) و[en/product.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/lang/en/product.php) + `npm run build` نجح (`5,520 modules`). |
| 2 | فصل الاهتمامات طويلة الأمد عن نية التسوق الحديثة في ملف العميل | **PASS** | قسمان منفصلان في `customer-insights.tsx` ومصفوفتان منفصلتان (`contexts` / `recent_intents`). |
| 3 | عرض السياق المركب الكامل (تصنيف فرعي + علامة + جمهور + قوة + ثقة + آخر تفاعل) | **PASS** | مُثبت في `ContextualAdminInsightsTest` + العرض في البطاقات. |
| 4 | عرض النية الحديثة النشطة فقط وعدم تفسير الثقة كاحتمال شراء أو الإشارات كعدد فريد | **PASS** | شرط `expires_at > NOW()` مُثبت باختبار صف منتهي؛ وتنبيه `Contextual Confidence Notice` صريح. |
| 5 | فلترة العملاء الأكثر تفاعلاً بالسياق المركب ومنع التركيب الخاطئ | **PASS** | `EXISTS` على صف واحد في `customer_context_interests`؛ الفلتر المتقاطع `(Men Watches + BrandB + male)` أعاد **`0` نتائج**، والمطابق أعاد العميل الصحيح فقط، و`brand_id=0` أعاد غير الموسوم فقط. |
| 6 | معاينة توصيات V3 مع تفسير مبسط لكل توصية | **PASS** | `reason_code` + `effective_audience` + `engine_mode` في `ProductDiscoveryService::previewForCustomer()`. |
| 7 | المعاينة للقراءة فقط (صفر جلسات / impressions / تعديل ملفات) | **PASS** | `sessionsBefore === sessionsAfter` و`metricsBefore === metricsAfter` مُثبت في الاختبار. |
| 8 | احترام `view_customer_interests` و`view_customer_engagement` و`view_orders` و`opt-out` وعدم كشف بيانات بـ `view_product` | **PASS** | `view_product` وحده يعيد `403` على صفحتي العملاء ولا يرى جدول العملاء في `discovery-status`؛ `opt-out` يفرض `global_only_opt_out`. |
| 9 | مؤشرات جودة الكتالوج + روابط أدوات الإدارة لتصحيح البيانات | **PASS** | محسوبة بـ `ProductContextResolver` المجمّع مع روابط `products_url`, `categories_url`, `brands_url`. |
| 10 | مؤشرات تشغيلية حقيقية فقط (دون عرض تقدير نظري كقياس إنتاجي) | **PASS** | جميع القيم في `V3 Engine & Recent Intent Health` مقروءة مباشرة من MySQL (`COUNT`/`MAX`/`GROUP BY ranking_version`). |
| 11 | مراجعة الأداء والفهارس وPagination ومنع N+1 أو فحص جميع العملاء في PHP | **PASS** | استعلامات ملف العميل عبر `PRIMARY KEY (customer_id)`، والفلتر المركب عبر `EXISTS`، و`top_context` يُحمَّل دفعةً واحدة لمعرفات الصفحة الحالية فقط (`<= 50`). |
| 12 | الاختبارات + `npm run build` + لقطات محلية | **PASS (اختبارات وبناء) / NOT EXECUTED (لقطات متصفح)** | `npm run build` نجح بالكامل (`5,520 modules`, `1m 29s`). لم تُلتقط لقطات شاشة متصفح جديدة لأن خادم التطوير غير مشغّل ضمن بيئة CLI؛ تفاصيل المراجعة البصرية موثقة في القسم **4**. |
| 13 | توافق Flutter مع `404` و`410` دون retry loop | **PASS** | `flutter test discovery_integration_test.dart`: **`10/10 PASS`** (يشمل `404` و`410` على cursor قديم). |
| 14 | عدم تغيير الأوزان أو التنويع أو V3 أو Seeded Shuffle أو بدء الخصومات | **PASS** | صفر تغييرات في محركات الترتيب أو التنويع أو نظام الخصومات. |
| 15 | إنشاء التقرير وتحديث `IMPLEMENTATION_STATUS.md` | **PASS** | تم إنشاؤهما وتحديثهما. |

---

## 3. نتائج الاختبارات والبناء الفعلية

| الفحص | الحالة | النتيجة |
|---|---|---|
| **PHPUnit (`ContextualAdminInsightsTest` + كامل حزم Discovery 1–11D)** | **PASS** | **`51/51 PASS`** (تشمل `3/3` جديدة في [ContextualAdminInsightsTest.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/tests/Feature/ContextualAdminInsightsTest.php) و`CustomerInsightsProfileTest` بعد تحديث `recommendations_mode` إلى `'v2_legacy'`). |
| **Flutter Test ([discovery_integration_test.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/test/modules/catalog/discovery_integration_test.dart))** | **PASS** | **`10/10 PASS`** (معالجة `404` و`410` و`503` و`refresh=1` وDebounce). |
| **بناء الواجهة الإدارية (`npm run build`)** | **PASS** | **`✓ built in 1m 29s` (`5,520 modules transformed`)** — صفر أخطاء TypeScript/JSX/Vite. |

---

## 4. تقرير المراجعة البصرية وحالة اللقطات المحلية

- **لقطات المتصفح المحلية لبيانات اصطناعية:** **`NOT EXECUTED`** (لم يتم تشغيل خادم `php artisan serve` حي ضمن هذه الجلسة؛ كما لم تُخلط لقطات بيانات حقيقية).
- **مراجعة التصميم الهيكلي على الكود (`Code-level UX Check`):**
  - جميع الأرقام تستخدم `Intl.NumberFormat('en-US')` مع `dir="ltr" tabular-nums` لتجنب الأرقام الهندية المختلطة.
  - جميع الأشرطة التقدمية تستخدم المكون الموحد `RtlBar`، وجميع الأيقونات والأسهم تدعم `rtl:rotate-180`.
  - الألوان والبطاقات تعتمد حصرياً على Design Tokens الخاصة بمكونات `shadcn/ui` الموجودة (`bg-card`, `bg-muted`, `border`, `text-primary`, `Badge` variants) لضمان التوافق التام مع الوضع الداكن (`dark mode`).
  - **موصى به قبل الإطلاق (ضمن 11F):** فتح الصفحات الثلاث محلياً في المتصفح (`AR/EN` + `Light/Dark`) مع بيانات اختبار اصطناعية للتحقق البصري النهائي من كثافة بطاقات السياقات المركبة.

---

## 5. حالة Git وأوامر الحفظ المنفصلة (PowerShell)

> **حالة Git:** **`NOT EXECUTED`** داخل Sandbox الأوامر بسبب قيد الكتابة في `.git/`. نفّذ الأوامر التالية في PowerShell المحلية بعد حفظ Commits المراحل السابقة:

```powershell
# 1) Backend — Phase 11E
Set-Location "d:\project\laravel\app-rwnaqk\rwnaqk-backend"
git add `
  Modules/Shop/app/Services/Discovery/ProductDiscoveryService.php `
  Modules/Shop/app/Http/Controllers/CustomerInsightsAdminController.php `
  Modules/Shop/app/Http/Controllers/ActiveCustomersAdminController.php `
  Modules/Shop/app/Http/Controllers/DiscoveryAdminStatusController.php `
  Modules/Shop/resources/assets/admin/pages/customer-insights.tsx `
  Modules/Shop/resources/assets/admin/pages/discovery-status.tsx `
  Modules/Shop/resources/assets/admin/components/active-customers-table.tsx `
  Modules/Shop/lang/ar/product.php `
  Modules/Shop/lang/en/product.php `
  Modules/Shop/tests/Feature/ContextualAdminInsightsTest.php `
  Modules/Shop/tests/Feature/CustomerInsightsProfileTest.php `
  public/build/
git commit -m "feat(discovery-v3): phase 11e contextual admin insights, composite filters and catalog quality"

# 2) Frontend & Reports — Phase 11E
Set-Location "d:\project\laravel\app-rwnaqk\rwnaqk_frontend"
git add `
  test/modules/catalog/discovery_integration_test.dart `
  PHASE_11E_ADMIN_INSIGHTS_REPORT.md `
  IMPLEMENTATION_STATUS.md
git commit -m "test(discovery-v3): verify 404/410 stale cursor handling and add phase 11e report"
```
